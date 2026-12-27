import 'dart:async';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/directed_text.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/finger_menu.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/text_selection.dart';
import 'package:monorithm_ui/src/components/card/card_grid.dart';
import 'package:monorithm_ui/src/components/code_entry/code_entry.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'keys.dart';

// n/a code-entry/forced-colors: Flutter has no forced colors.
// n/a code-entry/change-number: the app puts its action near the code entry.
// n/a code-entry/second-device: the package has no layout for a TV or a car.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _wrong = 'Type the code again, or get a new code';

void main() {
  final samples = <String, WidgetBuilder>{
    'empty': (_) => const MonoCodeEntry(label: _long, help: _long, timer: _long),
    'digits': (_) => const MonoCodeEntry(initialValue: '123', help: 'We sent the code to your email address'),
    'error': (_) => const MonoCodeEntry(initialValue: '123450', error: _long),
    'disabled': (_) => const MonoCodeEntry(initialValue: '12', enabled: false, disabledReason: _long),
    'four boxes': (_) => const MonoCodeEntry(length: 4, initialValue: '1234'),
  };
  sizeTests('code-entry', samples);
  targetTests('code-entry', samples);
  contrastTests('code-entry', {...samples}..remove('disabled'));

  Finder box(int index) => boxIn(find.byType(MonoCodeEntry), index);
  // The look at the end of its motion, and the look now.
  BoxDecoration look(WidgetTester tester, int index) => tester.widget<SmoothBox>(box(index)).decoration;
  BoxDecoration painted(WidgetTester tester, int index) {
    final boxes = find.descendant(of: box(index), matching: find.byType(DecoratedBox));
    return tester.widget<DecoratedBox>(boxes.first).decoration as BoxDecoration;
  }

  Color line(WidgetTester tester, int index) => (look(tester, index).border! as Border).top.color;
  String digits(WidgetTester tester) => [
    for (var i = 0; i < tester.widget<MonoCodeEntry>(find.byType(MonoCodeEntry)).length; i++)
      tester.widget<Text>(find.descendant(of: box(i), matching: find.byType(Text))).data,
  ].join().replaceAll(' ', '_');
  // The box with the soft ring.
  int? current(WidgetTester tester) {
    for (var i = 0; i < 6; i++) {
      if (look(tester, i).boxShadow?.isNotEmpty ?? false) return i;
    }
    return null;
  }

  List<SemanticsData> fields(WidgetTester tester) => [
    for (final node in find.semantics.byPredicate((node) => node.flagsCollection.isTextField).evaluate())
      node.getSemanticsData(),
  ];
  Future<void> focus(WidgetTester tester, [int index = 0]) async {
    await tester.tap(box(index));
    await tester.pump();
  }

  group('code-entry: the digits', () {
    testWidgets('code-entry/boxes code-entry/next-box: a digit goes into its box, and the next box gets the focus', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpMono(MonoCodeEntry(onChanged: changes.add));
      expect(find.byType(MonoCodeEntry), findsOneWidget);
      expect(digits(tester), '______');
      await focus(tester);
      expect(current(tester), 0);
      await tester.type('12');
      expect((digits(tester), current(tester)), ('12____', 2));
      await focus(tester, 0);
      await tester.type('9');
      expect((digits(tester), current(tester)), ('92____', 1));
      // The same digit also moves the focus.
      await tester.type('2');
      expect((digits(tester), current(tester)), ('92____', 2));
      await tester.type('3456');
      expect((digits(tester), current(tester)), ('923456', 5));
      await tester.type('7');
      expect((digits(tester), current(tester)), ('923457', 5));
      expect(changes, ['1', '12', '92', '923', '9234', '92345', '923456', '923457']);
    });

    testWidgets('code-entry/next-box: quick digits go into the next boxes before the system has the new text', (
      tester,
    ) async {
      final codes = <String>[];
      await tester.pumpMono(
        MonoCodeEntry(
          initialValue: '123456',
          onComplete: (code) {
            codes.add(code);
            return null;
          },
        ),
      );
      Future<void> send(List<(String, int)> texts) async {
        for (final (text, caret) in texts) {
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: '\u200b$text',
              selection: TextSelection.collapsed(offset: caret),
            ),
          );
        }
        await tester.pump();
      }

      await focus(tester);
      await send([('923456', 2), ('9823456', 3)]);
      expect((digits(tester), current(tester)), ('983456', 2));
      // The last box, with a press on the same key two times.
      await focus(tester, 5);
      await send([('983457', 7), ('9834577', 8)]);
      expect((digits(tester), current(tester)), ('983457', 5));
      expect(codes.last, '983457');
    });

    testWidgets('code-entry/digits: digits of the locale become Latin digits, and letters change nothing', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpMono(
        MonoCodeEntry(onChanged: changes.add),
        around: const Around(locale: Locale('ar')),
      );
      await focus(tester);
      await tester.type('\u0664a-. \uff15');
      expect(digits(tester), '45____');
      expect(changes, ['4', '45']);
      expect(current(tester), 2);
    });

    testWidgets('code-entry/backspace: Backspace removes the digit, then the digit of the previous box', (
      tester,
    ) async {
      await tester.pumpMono(const MonoCodeEntry(initialValue: '1234'));
      await focus(tester, 3);
      await tester.backspace();
      expect((digits(tester), current(tester)), ('123___', 3));
      await tester.backspace();
      expect((digits(tester), current(tester)), ('12____', 2));
      // A key of a computer.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect((digits(tester), current(tester)), ('1_____', 1));
      await focus(tester, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect((digits(tester), current(tester)), ('______', 0));
      await tester.backspace();
      await tester.type('5');
      expect((digits(tester), current(tester)), ('5_____', 1));
    });

    testWidgets('code-entry/backspace: the digits after an empty box keep their boxes', (tester) async {
      final changes = <String>[];
      await tester.pumpMono(MonoCodeEntry(initialValue: '123456', onChanged: changes.add));
      await focus(tester, 2);
      await tester.backspace();
      await tester.backspace();
      expect((digits(tester), current(tester)), ('1__456', 1));
      expect(changes, ['12 456', '1  456']);
      await tester.type('9');
      expect((digits(tester), current(tester)), ('19_456', 2));
    });

    testWidgets('code-entry/arrows code-entry/direction: the arrows move the focus, also in right-to-left', (
      tester,
    ) async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        final changes = <String>[];
        await tester.pumpMono(
          MonoCodeEntry(key: ValueKey(locale), initialValue: '123', onChanged: changes.add),
          around: Around(
            locale: locale,
            direction: locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          ),
        );
        await focus(tester, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(current(tester), 2);
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        for (var i = 0; i < 4; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pump();
        }
        expect(current(tester), 0);
        expect(digits(tester), '123___');
        expect(changes, isEmpty);
        expect(tester.getCenter(box(0)).dx, lessThan(tester.getCenter(box(1)).dx));
      }
      // The timer and the label start at the right.
      expect(tester.getRect(box(5)).right, closeTo(tester.getRect(find.byType(MonoCodeEntry)).right, 0.1));
    });

    testWidgets('code-entry/tab: Tab goes to the first empty box, and the next Tab goes out', (tester) async {
      final before = FocusNode(), after = FocusNode();
      addTearDown(before.dispose);
      addTearDown(after.dispose);
      Widget page(String value) => Column(
        children: [
          Focus(focusNode: before, child: const SizedBox(width: 10, height: 10)),
          MonoCodeEntry(key: ValueKey(value), initialValue: value),
          Focus(focusNode: after, child: const SizedBox(width: 10, height: 10)),
        ],
      );
      for (final (value, index) in [('', 0), ('12', 2), ('1 3', 1), ('123456', 5)]) {
        await tester.pumpMono(page(value));
        before.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(current(tester), index, reason: value);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(after.hasFocus, isTrue);
        expect(current(tester), isNull);
      }
    });
  });

  group('code-entry: the system', () {
    testWidgets('code-entry/input-mode code-entry/autofill: the number keyboard and the code from a message', (
      tester,
    ) async {
      await tester.pumpMono(const MonoCodeEntry());
      await focus(tester);
      final setup = tester.testTextInput.setClientArgs!;
      expect((setup['inputType'] as Map)['name'], 'TextInputType.number');
      expect((setup['autofill'] as Map)['hints'], [AutofillHints.oneTimeCode]);
      expect((setup['autocorrect'], setup['enableIMEPersonalizedLearning']), (false, false));
      expect(tester.testTextInput.isVisible, isTrue);
      // Android writes the full text, and iOS puts the code at the caret.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(text: '123456', selection: TextSelection.collapsed(offset: 6)),
      );
      await tester.pump();
      expect((digits(tester), current(tester)), ('123456', 5));
      await focus(tester, 2);
      tester.insert('654321');
      await tester.pump();
      expect((digits(tester), current(tester)), ('654321', 5));
    });

    testWidgets(
      'code-entry/paste in a browser, a long press opens the menu, and a right click leaves it to the browser',
      (tester) async {
        browserOwnsMenu = true;
        addTearDown(() => browserOwnsMenu = false);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => switch (call.method) {
            'Clipboard.getData' => {'text': '123456'},
            'Clipboard.hasStrings' => {'value': true},
            _ => null,
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.pumpMono(const MonoCodeEntry());
        await tester.tap(box(0), buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(find.byType(TextMenu), findsNothing);
        await tester.longPress(box(3));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();
        expect(digits(tester), '123456');
        expect(find.byType(TextMenu), findsNothing);
      },
    );

    testWidgets('code-entry/paste code-entry/no-paste-block: a paste fills the boxes from the first box', (
      tester,
    ) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        return switch (call.method) {
          'Clipboard.getData' => {'text': 'Code: 123-456'},
          'Clipboard.hasStrings' => {'value': true},
          _ => null,
        };
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final codes = <String>[];
      await tester.pumpMono(
        MonoCodeEntry(
          onComplete: (code) {
            codes.add(code);
            return null;
          },
        ),
      );
      await tester.longPress(box(3));
      await tester.pumpAndSettle();
      expect(find.byType(TextMenu), findsOneWidget);
      expect(tester.getCenter(find.byType(TextMenu)).dx, closeTo(tester.getCenter(box(3)).dx, 40));
      expect(find.descendant(of: find.byType(TextMenu), matching: find.byType(Text)), findsOneWidget);
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(digits(tester), '123456');
      expect(codes, ['123456']);
      expect(find.byType(TextMenu), findsNothing);
      // The right button of a mouse, and the keys of a computer. The same code goes to the app again.
      await tester.tap(box(0), buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(codes, ['123456', '123456']);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
      expect(codes, hasLength(3));
    });

    testWidgets('the selection of the system always is at the box', (tester) async {
      await tester.pumpMono(const MonoCodeEntry(initialValue: '123'));
      await focus(tester, 1);
      final before = tester.systemText;
      tester.testTextInput.updateEditingValue(
        before.copyWith(selection: const TextSelection(baseOffset: 0, extentOffset: 4)),
      );
      await tester.pump();
      expect(tester.systemText, before);
      expect(tester.testTextInput.editingState!['selectionBase'], before.selection.start);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
      expect(tester.systemText, before);
    });

    testWidgets('Done closes the keyboard of a phone, and Enter of a computer sends the form', (tester) async {
      final form = TestForm();
      await tester.pumpMono(FormScope(registry: form, child: const MonoCodeEntry()));
      await focus(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      final isComputer = defaultTargetPlatform == TargetPlatform.macOS;
      expect((current(tester), form.submits), isComputer ? (0, 1) : (null, 0));
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}));
  });

  group('code-entry: the result', () {
    testWidgets('code-entry/auto-send code-entry/result: the last digit gives the code to the app', (tester) async {
      final codes = <String>[];
      final moments = await tester.pumpMono(
        MonoCodeEntry(
          onComplete: (code) {
            codes.add(code);
            return code == '123456';
          },
        ),
      );
      await focus(tester);
      await tester.type('12345');
      expect(codes, isEmpty);
      await tester.type('6');
      expect(codes, ['123456']);
      await tester.pump();
      expect(moments, [moment(MonoMoment.success, 'code-entry')]);
      await focus(tester, 5);
      await tester.type('7');
      await tester.pump();
      expect(codes, ['123456', '123457']);
      expect(moments.last, moment(MonoMoment.error, 'code-entry'));
      expect(moments, hasLength(2));
    });

    testWidgets('code-entry/send-once: a code that the user corrected during the check goes to the app after it', (
      tester,
    ) async {
      final checks = <String, Completer<bool?>>{};
      String? error;
      late StateSetter update;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MonoCodeEntry(error: error, onComplete: (code) => (checks[code] = Completer()).future);
          },
        ),
      );
      await focus(tester);
      await tester.type('123455');
      await tester.type('7');
      expect(checks.keys, ['123455']);
      // The app gives its text in the frame of the result.
      update(() => error = _wrong);
      checks['123455']!.complete(false);
      await tester.pumpAndSettle();
      expect(checks.keys, ['123455', '123457']);
      expect(find.text(_wrong), findsNothing);
      expect(moments, isEmpty);
      checks['123457']!.complete(false);
      await tester.pumpAndSettle();
      expect(find.text(_wrong), findsOneWidget);
      expect(moments, [moment(MonoMoment.error, 'code-entry')]);
    });

    testWidgets('code-entry/send-once: no error of an old code shows at a code that is not complete', (tester) async {
      final check = Completer<bool?>();
      String? error;
      late StateSetter update;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MonoCodeEntry(error: error, onComplete: (_) => check.future);
          },
        ),
      );
      await focus(tester);
      await tester.type('123455');
      await tester.backspace();
      update(() => error = _wrong);
      check.complete(false);
      await tester.pumpAndSettle();
      expect(find.text(_wrong), findsNothing);
      expect(line(tester, 0), isNot(tester.element(box(0)).mono.color.danger));
      expect(moments, isEmpty);
    });

    testWidgets('code-entry/send-once: after a correct code, no second code goes to the app', (tester) async {
      final codes = <String>[];
      final check = Completer<bool?>();
      final moments = await tester.pumpMono(
        MonoCodeEntry(
          onComplete: (code) {
            codes.add(code);
            return check.future;
          },
        ),
      );
      await focus(tester);
      tester.insert('123456');
      await tester.pump();
      tester.insert('654321');
      check.complete(true);
      await tester.pumpAndSettle();
      expect(codes, ['123456']);
      expect(moments, [moment(MonoMoment.success, 'code-entry')]);
    });

    testWidgets('code-entry/result: no result and an exception give no moment, and the next code goes to the app', (
      tester,
    ) async {
      final codes = <String>[];
      final moments = await tester.pumpMono(
        MonoCodeEntry(
          onComplete: (code) async {
            codes.add(code);
            return code == '123457' ? throw StateError('No connection') : null;
          },
        ),
      );
      await focus(tester);
      await tester.type('1234567');
      await tester.pump();
      expect(tester.takeException(), isStateError);
      await tester.type('8');
      await tester.pump();
      expect(codes, ['123456', '123457', '123458']);
      expect(moments, isEmpty);
    });

    testWidgets('code-entry/result code-entry/error-text: with no result, the error of the app shows each time', (
      tester,
    ) async {
      const offline = 'No connection. Type the code again';
      String? error;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoCodeEntry(
            error: error,
            onComplete: (code) async {
              setState(() => error = offline);
              return null;
            },
          ),
        ),
      );
      await focus(tester);
      await tester.type('12345');
      for (final digit in ['6', '7', '8']) {
        expect(find.text(offline), findsNothing);
        moments.clear();
        await tester.type(digit);
        await tester.pumpAndSettle();
        expect(find.text(offline), findsOneWidget);
        expect(moments, [moment(MonoMoment.error, 'code-entry')]);
        await tester.backspace();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('code-entry/disabled-focus: the box keeps the focus and the keyboard during the check', (tester) async {
      final check = Completer<bool?>();
      var enabled = true;
      String? error;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoCodeEntry(
            enabled: enabled,
            error: error,
            onComplete: (code) async {
              setState(() => enabled = false);
              final isCorrect = await check.future;
              setState(() {
                enabled = true;
                error = _wrong;
              });
              return isCorrect;
            },
          ),
        ),
      );
      await focus(tester);
      await tester.type('123456');
      expect(tester.testTextInput.isVisible, isTrue);
      final node = tester.widget<EditableText>(find.byType(EditableText)).focusNode;
      expect(node.hasFocus, isTrue);
      await tester.type('9');
      await tester.backspace();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(digits(tester), '123456');
      check.complete(false);
      await tester.pumpAndSettle();
      expect((current(tester), node.hasFocus, tester.testTextInput.isVisible), (5, true, true));
      expect(find.text(_wrong), findsOneWidget);
      expect(moments, [moment(MonoMoment.error, 'code-entry')]);
    });

    testWidgets('the code entry goes away during the check', (tester) async {
      final check = Completer<bool?>();
      final moments = await tester.pumpMono(MonoCodeEntry(onComplete: (_) => check.future));
      await focus(tester);
      tester.insert('123456');
      await tester.pumpMono(const SizedBox(), moments: moments);
      check.complete(true);
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('code-entry/moment code-entry/no-direct-feedback: a digit, a paste, and a move give no moment', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final moments = await tester.pumpMono(MonoCodeEntry(onComplete: (_) => null));
      await focus(tester);
      await tester.type('1');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      tester.insert('123456');
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    });
  });

  group('code-entry: the error', () {
    testWidgets('code-entry/error-time: the error goes away at the first change and comes back with the next result', (
      tester,
    ) async {
      final moments = await tester.pumpMono(MonoCodeEntry(error: _wrong, onComplete: (_) => false));
      expect(find.text(_wrong), findsOneWidget);
      moments.clear();
      await focus(tester);
      expect(find.text(_wrong), findsOneWidget);
      await tester.type('12345');
      expect(find.text(_wrong), findsNothing);
      expect(moments, isEmpty);
      await tester.type('6');
      await tester.pumpAndSettle();
      expect(find.text(_wrong), findsOneWidget);
      expect(moments, [moment(MonoMoment.error, 'code-entry')]);
    });

    testWidgets('the app empties the boxes with its error', (tester) async {
      var value = '';
      String? error;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoCodeEntry(
            value: value,
            error: error,
            onChanged: (next) => setState(() => value = next),
            onComplete: (_) {
              setState(() {
                value = '';
                error = _wrong;
              });
              return false;
            },
          ),
        ),
      );
      await focus(tester);
      await tester.type('123456');
      await tester.pumpAndSettle();
      expect((digits(tester), current(tester)), ('______', 0));
      expect(find.text(_wrong), findsOneWidget);
      expect(moments, [moment(MonoMoment.error, 'code-entry')]);
      await tester.type('9');
      expect((digits(tester), value), ('9_____', '9'));
      expect(find.text(_wrong), findsNothing);
    });

    testWidgets('code-entry/error-sign code-entry/error-text: each box has the danger border, and the text shows', (
      tester,
    ) async {
      await tester.pumpMono(const MonoCodeEntry(initialValue: '123450', error: _wrong));
      final color = tester.element(box(0)).mono.color;
      for (var i = 0; i < 6; i++) {
        expect(line(tester, i), color.danger);
      }
      await focus(tester, 2);
      await tester.pumpAndSettle();
      expect(line(tester, 2), color.danger);
      expect(look(tester, 2).boxShadow!.single.color, color.dangerSoft);
      final text = tester.widget<Text>(find.text(_wrong));
      expect(text.style!.color, color.dangerText);
      expect(tester.getTopLeft(find.text(_wrong)).dy - tester.getBottomLeft(box(0)).dy, 6);
    });

    testWidgets('code-entry/motion code-entry/no-shake: the error fades in, and nothing moves', (tester) async {
      Widget page(String? error) => MonoCodeEntry(error: error, timer: 'Send a new code in 0:42');
      await tester.pumpMono(page(null));
      List<Offset> places() => [
        for (var i = 0; i < 6; i++) tester.getTopLeft(box(i)),
        tester.getTopLeft(find.text('Send a new code in 0:42')),
      ];
      final before = places();
      final color = tester.element(box(0)).mono.color;
      await tester.pumpMono(page(_wrong), settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(places(), before);
      expect((painted(tester, 0).border! as Border).top.color, isNot(anyOf(color.danger, color.fieldLine)));
      double opacity() =>
          tester.widget<Opacity>(find.ancestor(of: find.text(_wrong), matching: find.byType(Opacity)).first).opacity;
      expect(opacity(), allOf(greaterThan(0), lessThan(1)));
      await tester.pump(const Duration(milliseconds: 76));
      await tester.pump();
      expect(places(), before);
      expect(((painted(tester, 0).border! as Border).top.color, opacity()), (color.danger, 1));
      // With reduced motion, each change is there in the first frame.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page(null), around: const Around(reducedMotion: true));
      await tester.pumpMono(page(_wrong), around: const Around(reducedMotion: true), settle: false);
      expect(((painted(tester, 0).border! as Border).top.color, opacity()), (color.danger, 1));
    });

    testWidgets('code-entry/motion: an error of more than one line moves nothing below the boxes', (tester) async {
      Widget page(String? error) => Padding(
        padding: const EdgeInsets.all(16),
        child: MonoCodeEntry(error: error, help: 'See your email', timer: 'Send a new code in 0:42'),
      );
      for (final (width, textSize) in [
        ...[(320.0, 1.0), (360.0, 1.0), (390.0, 1.3), (390.0, 2.0), (320.0, 2.0)],
        // The three largest text sizes of iOS.
        for (final width in [320.0, 360.0, 390.0, 430.0]) ...[(width, 2.35), (width, 2.75), (width, 3.1)],
      ]) {
        final around = Around(size: Size(width, 1600), textSize: textSize);
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(page(null), around: around, alignment: Alignment.topLeft);
        double timer() => tester.getTopLeft(find.textContaining('0:42')).dy;
        final before = timer();
        await tester.pumpMono(page(_wrong), around: around, alignment: Alignment.topLeft);
        expect(find.text(_wrong), findsOneWidget);
        expect(timer(), before, reason: '$width px, $textSize');
        // A longer error needs more space one time. Then the space stays.
        await tester.pumpMono(page('$_long. $_long.'), around: around, alignment: Alignment.topLeft);
        final after = timer();
        for (final error in [null, _wrong, null]) {
          await tester.pumpMono(page(error), around: around, alignment: Alignment.topLeft);
          expect(timer(), after, reason: '$width px, $textSize');
        }
      }
    });

    testWidgets('code-entry/motion: with higher lines of the user, an error moves nothing below the boxes', (
      tester,
    ) async {
      tester.platformDispatcher.lineHeightScaleFactorOverrideTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      double timer() => tester.getTopLeft(find.text('0:42')).dy;
      await tester.pumpMono(const MonoCodeEntry(timer: '0:42'));
      final before = timer();
      await tester.pumpMono(const MonoCodeEntry(timer: '0:42', error: _wrong));
      expect(find.text(_wrong), findsOneWidget);
      expect(timer(), before);
    });

    testWidgets('code-entry/error-name code-entry/error-read: each box tells the error, and the text is live', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(const MonoCodeEntry(initialValue: '12', error: _wrong));
      expect(fields(tester), hasLength(6));
      for (final data in fields(tester)) {
        expect(data.validationResult, SemanticsValidationResult.invalid);
        expect(data.hint, contains(_wrong));
      }
      final live = find.semantics.byLabel(_wrong).evaluate().single;
      expect(live.flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
    });
  });

  group('code-entry: assistive technology', () {
    testWidgets('code-entry/role code-entry/name code-entry/help: a group with six text fields', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(const MonoCodeEntry(initialValue: '12', help: 'We sent the code'));
      final group = find.semantics.byLabel('One-time code').evaluate().single;
      expect(group.hint, 'We sent the code');
      expect([for (final data in fields(tester)) data.label], [for (var i = 1; i <= 6; i++) 'Digit $i of 6']);
      expect([for (final data in fields(tester)) data.value], ['1', '2', '', '', '', '']);
      expect(fields(tester).every((data) => data.hasAction(SemanticsAction.tap)), isTrue);
      tester.semantics.tap(find.semantics.byLabel('Digit 4 of 6'));
      await tester.pump();
      expect(current(tester), 3);
      expect(
        [for (final data in fields(tester)) data.flagsCollection.isFocused == Tristate.isTrue],
        [for (var i = 0; i < 6; i++) i == 3],
      );
      // Voice Control writes a text.
      tester.semantics.performAction(find.semantics.byLabel('Digit 3 of 6'), SemanticsAction.setText, args: '7');
      await tester.pump();
      expect((digits(tester), current(tester)), ('127___', 3));
      semantics.dispose();
    });

    testWidgets('code-entry/necessary: a screen reader tells that the code is necessary, and no form stops', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: const MonoCodeEntry(isRequired: true, name: 'code'),
        ),
      );
      expect(fields(tester).first.flagsCollection.isRequired, Tristate.isTrue);
      expect(find.semantics.byLabel('One-time code, Required'), findsOne);
      expect(form.check(), isTrue);
      semantics.dispose();
    });

    testWidgets('code-entry/disabled: no digit, no paste, and no autofill, and the group tells why', (tester) async {
      final semantics = tester.ensureSemantics();
      final changes = <String>[];
      final moments = await tester.pumpMono(
        MonoCodeEntry(
          initialValue: '12',
          enabled: false,
          help: 'We sent the code',
          disabledReason: 'Wait 30 seconds',
          error: _wrong,
          onChanged: changes.add,
          onComplete: (_) => true,
        ),
      );
      final opacity = tester.widget<Opacity>(find.ancestor(of: box(0), matching: find.byType(Opacity)).first).opacity;
      expect(opacity, tester.element(box(0)).mono.opacity.disabled);
      await tester.tap(box(0));
      await tester.longPress(box(1));
      await tester.pumpAndSettle();
      expect((current(tester), tester.testTextInput.isVisible), (null, false));
      await tester.enterText(find.byType(EditableText), '123456');
      await tester.pumpAndSettle();
      expect(digits(tester), '12____');
      expect([...changes, ...moments], isEmpty);
      expect(find.semantics.byLabel('One-time code').evaluate().single.hint, 'Wait 30 seconds');
      expect(find.text('Wait 30 seconds'), findsOneWidget);
      expect(fields(tester).every((data) => data.flagsCollection.isEnabled == Tristate.isFalse), isTrue);
      semantics.dispose();
    });
  });

  group('code-entry: the form', () {
    testWidgets('code-entry/form code-entry/error-text: the same error from the form shows after each send', (
      tester,
    ) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: const MonoCodeEntry(name: 'code'),
        ),
      );
      await focus(tester);
      await tester.type('12345');
      for (final digit in ['6', '7']) {
        await tester.type(digit);
        await tester.pump();
        expect(find.text(_wrong), findsNothing);
        form.serverErrors = {'code': _wrong};
        await tester.pump();
        expect(find.text(_wrong), findsOneWidget);
      }
    });

    testWidgets('code-entry/form code-entry/reset: the form gets the full code, and a reset brings the first digits', (
      tester,
    ) async {
      final form = TestForm();
      final codes = <String>[], changes = <String>[];
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: MonoCodeEntry(
            name: 'code',
            initialValue: '65432',
            error: _wrong,
            onChanged: changes.add,
            onComplete: (code) {
              codes.add(code);
              return false;
            },
          ),
        ),
      );
      expect(form.values, {'code': ''});
      await focus(tester, 5);
      await tester.type('1');
      await tester.pumpAndSettle();
      expect(form.values, {'code': '654321'});
      expect(find.text(_wrong), findsOneWidget);
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect((digits(tester), form.values['code']), ('65432_', ''));
      expect(find.text(_wrong), findsNothing);
      expect(codes, ['654321']);
      expect(changes, ['654321', '65432']);
      expect(moments, isEmpty);
      await tester.type('1');
      expect(digits(tester), '654321');
    });

    testWidgets('code-entry/reset: a reset during the check removes its result', (tester) async {
      final form = TestForm();
      final check = Completer<bool?>();
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: MonoCodeEntry(initialValue: '111111', error: _wrong, onComplete: (_) => check.future),
        ),
      );
      moments.clear();
      await focus(tester, 5);
      await tester.type('2');
      form.reset();
      check.complete(false);
      await tester.pumpAndSettle();
      expect(digits(tester), '111111');
      expect(moments, isEmpty);
      expect(find.text(_wrong), findsNothing);
    });

    testWidgets('the app can keep the digits from before', (tester) async {
      await tester.pumpMono(const MonoCodeEntry(value: '12'));
      await focus(tester, 2);
      await tester.type('3');
      await tester.pumpAndSettle();
      expect((digits(tester), current(tester)), ('12____', 2));
      expect(tester.systemText.text, '\u200b12');
    });
  });

  group('code-entry: the look', () {
    testWidgets('code-entry/density code-entry/shape code-entry/digit code-entry/target: the sizes of each density', (
      tester,
    ) async {
      for (final (density, size, radius, font) in [
        (MonoDensity.pointer, const Size(40, 48), 8.0, 20.0),
        (MonoDensity.touch, const Size(48, 56), 10.0, 22.0),
      ]) {
        await tester.pumpMono(
          const MonoCodeEntry(initialValue: '123'),
          around: Around(density: density),
        );
        final tokens = tester.element(box(0)).mono;
        for (var i = 0; i < 6; i++) {
          expect(tester.getSize(box(i)), size);
          if (i > 0) expect(tester.getTopLeft(box(i)).dx - tester.getTopRight(box(i - 1)).dx, 8);
        }
        final decoration = look(tester, 0);
        expect(decoration.color, tokens.color.surface);
        expect(decoration.borderRadius, BorderRadius.circular(radius));
        expect((decoration.border! as Border).top, BorderSide(color: tokens.color.fieldLine));
        final digit = find.text('2');
        final style = tester.widget<Text>(digit).style!;
        expect((style.fontSize, style.fontWeight), (font, tokens.fontWeight.strong));
        expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
        expect(tester.getCenter(digit), within(distance: 0.6, from: tester.getCenter(box(1))));
        expect(tester.getTopLeft(box(0)).dy - tester.getBottomLeft(find.byType(DirectedText).first).dy, 6);
      }
    });

    testWidgets('code-entry/fit: on a narrow screen the boxes get narrower, and each one stays a target', (
      tester,
    ) async {
      for (final (width, box0, gap) in [(328.0, 48.0, 8.0), (304.0, 44.0, 8.0), (288.0, 44.0, 4.8)]) {
        await tester.pumpMono(
          SizedBox(width: width, child: const MonoCodeEntry()),
          around: const Around(density: MonoDensity.touch),
        );
        expect(tester.getSize(box(0)).width, closeTo(box0, 0.01));
        expect(tester.getTopLeft(box(1)).dx - tester.getTopRight(box(0)).dx, closeTo(gap, 0.01));
        expect(tester.getTopRight(box(5)).dx, lessThanOrEqualTo(tester.getTopLeft(box(0)).dx + width + 0.01));
      }
      await tester.pumpMono(const SizedBox(width: 288, child: MonoCodeEntry(length: 8)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the code entry has a natural size, and all its boxes have the same size', (tester) async {
      await tester.pumpMono(const IntrinsicWidth(child: MonoCodeEntry(initialValue: '12')));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MonoCodeEntry)).width, 6 * 48 + 5 * 8);
      await tester.pumpMono(
        const SingleChildScrollView(child: MonoCardGrid(children: [MonoCodeEntry(), Text('Help')])),
        around: const Around(size: Windows.desktop),
      );
      expect(tester.takeException(), isNull);
      // Boxes that are narrower than a digit make the digit smaller, and not the box lower.
      await tester.pumpMono(
        const SizedBox(width: 200, child: MonoCodeEntry(length: 8, initialValue: '1234')),
        around: const Around(textSize: 3),
      );
      final sizes = {for (var i = 0; i < 8; i++) tester.getSize(box(i))};
      expect(sizes, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('code-entry/hover code-entry/focus: the border of a box', (tester) async {
      await tester.pumpMono(const MonoCodeEntry());
      final tokens = tester.element(box(0)).mono;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(box(2)));
      await tester.pumpAndSettle();
      expect(
        [for (var i = 0; i < 6; i++) line(tester, i) == tokens.color.fgMuted],
        [for (var i = 0; i < 6; i++) i == 2],
      );
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(line(tester, 2), tokens.color.fieldLine);
      await focus(tester, 2);
      await tester.pumpAndSettle();
      expect(line(tester, 2), tokens.color.ring);
      final ring = look(tester, 2).boxShadow!.single;
      expect((ring.color, ring.spreadRadius), (tokens.color.accentSoft, 3));
    });

    testWidgets('code-entry/timer: the timer has tabular figures', (tester) async {
      await tester.pumpMono(const MonoCodeEntry(timer: 'Send a new code in 0:42'));
      final style = tester.widget<Text>(find.text('Send a new code in 0:42')).style!;
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(style.color, tester.element(box(0)).mono.color.fgMuted);
    });
  });
}
