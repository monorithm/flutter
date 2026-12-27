import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/text_field/save_state.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../../common/common_tests.dart';
import 'fields.dart';

/// Rebuilds a page with a new value of the app.
class _App extends StatefulWidget {
  const _App(this.builder);

  final Widget Function(BuildContext context, StateSetter change) builder;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  @override
  Widget build(BuildContext context) => widget.builder(context, setState);
}

String? _three(String value) => value.length < 3 ? 'Type three letters' : null;

void main() {
  const field = MonoMoment.error;
  final input = find.byType(MonoTextField);

  Future<void> blur(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(input, text);
    await tester.pumpAndSettle();
  }

  group('text-field: the time of a message', () {
    testWidgets('text-field/error-timing text-field/no-key-moment: only after the user leaves the field', (
      tester,
    ) async {
      final moments = await tester.pumpMono(const MonoTextField(label: 'Code', validator: _three));
      for (final text in ['a', 'ab', 'a', '']) {
        await type(tester, text);
        expect(find.text('Type three letters'), findsNothing);
      }
      expect(moments, isEmpty);
      await blur(tester);
      expect(find.text('Type three letters'), findsOneWidget);
      expect(moments, [moment(field, 'text-field')]);
      await type(tester, 'ab');
      expect(find.text('Type three letters'), findsOneWidget, reason: 'The value is not correct yet');
      await type(tester, 'abc');
      expect(find.text('Type three letters'), findsNothing, reason: 'It goes away at once');
      await type(tester, 'ab');
      expect(find.text('Type three letters'), findsNothing, reason: 'No new error at a key');
      expect(moments, hasLength(1));
    });

    testWidgets('text-field/error-timing: the form shows it, and a press on the label keeps the focus', (tester) async {
      final form = TestForm();
      await tester.pumpMono(form.around(const MonoTextField(label: 'Code', validator: _three)));
      await tester.click(input);
      await tester.pump();
      await tester.click(find.text('Code'));
      await tester.pumpAndSettle();
      expect(find.text('Type three letters'), findsNothing);
      expect(form.fields.single.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Type three letters'), findsOneWidget);
      expect(form.fields.single.shownError, 'Type three letters');
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('text-field/error-timing: an error of the app waits while the user types', (tester) async {
      String? error;
      late StateSetter change;
      await tester.pumpMono(
        _App((context, set) {
          change = set;
          return MonoTextField(label: 'Name', error: error);
        }),
      );
      change(() => error = 'The name is taken');
      await tester.pumpAndSettle();
      expect(find.text('The name is taken'), findsOneWidget, reason: 'The user does not type');
      change(() => error = null);
      await tester.pumpAndSettle();
      await type(tester, 'Sam');
      change(() => error = 'The name is taken');
      await tester.pumpAndSettle();
      expect(find.text('The name is taken'), findsNothing);
      await blur(tester);
      expect(find.text('The name is taken'), findsOneWidget);
      await type(tester, 'Sam R');
      change(() => error = null);
      await tester.pumpAndSettle();
      expect(find.text('The name is taken'), findsNothing);
    });

    testWidgets('text-field/error-timing: a value of the app that is correct removes the error', (tester) async {
      var value = 'a';
      late StateSetter change;
      await tester.pumpMono(
        _App((context, set) {
          change = set;
          return MonoTextField(
            label: 'Code',
            value: value,
            validator: _three,
            onChanged: (next) => set(() => value = next),
          );
        }),
      );
      await tester.tap(input);
      await tester.pump();
      await blur(tester);
      expect(find.text('Type three letters'), findsOneWidget);
      change(() => value = 'abcd');
      await tester.pumpAndSettle();
      expect(find.text('Type three letters'), findsNothing);
      expect(find.text('abcd'), findsOneWidget);
    });

    testWidgets('text-field/press: a message waits for the end of a press, thus one press operates', (tester) async {
      var presses = 0;
      final moments = await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MonoTextField(label: 'Code', validator: _three),
            Pressable(
              source: 'button',
              onPressed: () => presses++,
              builder: (context, state) => const SizedBox(width: 100, height: 20, child: Text('Send')),
            ),
          ],
        ),
      );
      await type(tester, 'ab');
      final place = tester.getCenter(find.text('Send'));
      final mouse = await tester.startGesture(place, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Type three letters'), findsNothing);
      expect(tester.getCenter(find.text('Send')), place, reason: 'The button did not move');
      await mouse.up();
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(find.text('Type three letters'), findsOneWidget);
      expect(moments.where((event) => event.moment == field), hasLength(1));
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('text-field/press: a message of the app also waits', (tester) async {
      String? error = 'Wrong';
      await tester.pumpMono(
        _App(
          (context, change) => MonoTextField(
            label: 'Code',
            error: error,
            onFocusChange: (focused) {
              if (!focused) change(() => error = null);
            },
          ),
        ),
      );
      await tester.click(input);
      await tester.pumpAndSettle();
      final mouse = await tester.startGesture(const Offset(20, 20), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('Wrong'), findsOneWidget);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text('Wrong'), findsNothing);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('text-field/moment-error: one moment, and none for a new text of the same error', (tester) async {
      final moments = await tester.pumpMono(const MonoTextField(label: 'Name'));
      await tester.pumpMono(
        const MonoTextField(label: 'Name', error: 'One'),
        moments: moments,
      );
      await tester.pumpMono(
        const MonoTextField(label: 'Name', error: 'Two'),
        moments: moments,
      );
      expect(moments, [moment(field, 'text-field')]);
    });

    testWidgets('text-field/moment-warning: at the check of the field, and the value is valid', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(
        form.around(
          MonoTextField(label: 'Name', warningValidator: (value) => value == 'sam' ? 'A similar name exists' : null),
        ),
      );
      await type(tester, 'sam');
      expect(moments, isEmpty);
      await blur(tester);
      expect(find.text('A similar name exists'), findsOneWidget);
      expect(moments, [moment(MonoMoment.warning, 'text-field')]);
      expect(form.fields.single.check(), isTrue);
      await type(tester, 'sama');
      expect(find.text('A similar name exists'), findsNothing);
    });

    testWidgets('text-field/moment-disabled: a disabled or a read-only field emits nothing', (tester) async {
      for (final page in [
        const MonoTextField(key: ValueKey(1), label: 'Name', enabled: false, error: 'Wrong', warning: 'Look'),
        const MonoTextField(key: ValueKey(2), label: 'Name', readOnly: true, error: 'Wrong'),
        const MonoTextField(key: ValueKey(3), label: 'Name', readOnly: true, warning: 'Look'),
      ]) {
        expect(await tester.pumpMono(page), isEmpty);
      }
    });

    testWidgets('text-field/no-direct-feedback: the platform gets no haptic and no sound', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(const MonoTextField(label: 'Code', validator: _three));
      await tester.tap(input);
      await type(tester, 'a');
      await blur(tester);
      expect(calls.where((name) => name.startsWith('HapticFeedback') || name.startsWith('SystemSound')), isEmpty);
    });
  });

  group('text-field: the value', () {
    testWidgets('one change gives one call, and the app can refuse or change it', (tester) async {
      var value = '';
      final calls = <String>[];
      await tester.pumpMono(
        _App(
          (context, change) => MonoTextField(
            label: 'Name',
            value: value,
            onChanged: (next) {
              calls.add(next);
              change(() => value = next.toUpperCase());
            },
          ),
        ),
      );
      await type(tester, 'sam');
      expect(calls, ['sam']);
      expect(find.text('SAM'), findsOneWidget);
      await tester.pumpMono(MonoTextField(key: const ValueKey(1), label: 'Name', value: 'fixed', onChanged: calls.add));
      await type(tester, 'other');
      expect(calls.last, 'other');
      expect(find.text('fixed'), findsOneWidget);
    });

    testWidgets('a controller of the app gives and gets the text', (tester) async {
      final text = TextEditingController(text: 'first');
      addTearDown(text.dispose);
      final calls = <String>[];
      final form = TestForm();
      Widget page(TextEditingController? controller) =>
          form.around(MonoTextField(label: 'Name', name: 'name', controller: controller, onChanged: calls.add));
      await tester.pumpMono(page(text));
      expect(form.values, {'name': 'first'});
      text.text = 'second';
      await tester.pump();
      expect(form.values, {'name': 'second'});
      expect(calls, isEmpty, reason: 'The app knows its own change');
      await type(tester, 'third');
      expect(text.text, 'third');
      expect(calls, ['third']);
      form.fields.single.reset();
      await tester.pump();
      expect(text.text, 'first');
      final other = TextEditingController(text: 'other');
      addTearDown(other.dispose);
      await tester.pumpMono(page(other));
      expect(form.values, {'name': 'other'});
      await tester.pumpMono(page(null));
      expect(form.values, {'name': 'other'});
      await tester.pumpMono(const SizedBox());
      expect(form.fields, isEmpty);
      text.text = 'the controller is not disposed';
    });

    testWidgets('text-field/reset: the first value comes back with no message and no moment', (tester) async {
      final form = TestForm();
      final calls = <String>[];
      final moments = await tester.pumpMono(
        form.around(
          MonoTextField(label: 'Code', name: 'code', initialValue: 'abc', validator: _three, onChanged: calls.add),
        ),
      );
      await type(tester, 'a');
      await blur(tester);
      expect(find.text('Type three letters'), findsOneWidget);
      moments.clear();
      form.fields.single.reset();
      await tester.pumpAndSettle();
      expect(find.text('abc'), findsOneWidget);
      expect(find.text('Type three letters'), findsNothing);
      expect(calls.last, 'abc');
      expect(moments, isEmpty);
    });

    testWidgets('text-field/reset: a value that the app gives in its reset stays', (tester) async {
      final form = TestForm();
      var value = 'first';
      late StateSetter change;
      await tester.pumpMono(
        form.around(
          _App((context, set) {
            change = set;
            return MonoTextField(label: 'Name', value: value, onChanged: (next) => set(() => value = next));
          }),
        ),
      );
      await type(tester, 'typed');
      form.fields.single.reset();
      change(() => value = 'from the app');
      await tester.pumpAndSettle();
      expect(find.text('from the app'), findsOneWidget);
    });

    testWidgets('an error of the server shows, and goes away when the user corrects the value', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(form.around(const MonoTextField(label: 'Name', name: 'name')));
      await type(tester, 'Sam');
      expect(form.fields.single.check(), isTrue);
      form.serverErrors = {'name': 'The name is taken'};
      await tester.pumpAndSettle();
      expect(find.text('The name is taken'), findsOneWidget);
      expect(moments, [moment(field, 'text-field')]);
      await type(tester, 'Sam R');
      expect(find.text('The name is taken'), findsNothing);
    });

    testWidgets('text-field/disabled-focus: the focus stays, and nothing changes or goes out', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final form = TestForm();
      final calls = <String>[];
      Widget page({required bool enabled}) => form.around(
        MonoTextField(label: 'Name', name: 'name', focusNode: node, enabled: enabled, onChanged: calls.add),
      );
      await tester.pumpMono(page(enabled: true));
      await type(tester, 'Sam');
      await tester.pumpMono(page(enabled: false));
      expect(node.hasFocus, isTrue);
      expect(form.values, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(form.submits, 0);
      expect(calls, ['Sam']);
      await tester.pumpMono(page(enabled: true));
      expect(node.hasFocus, isTrue);
      await type(tester, 'Sam R');
      expect(calls.last, 'Sam R');
      await tester.pumpMono(page(enabled: false));
      node.unfocus();
      await tester.pumpAndSettle();
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(node.hasFocus, isFalse, reason: 'A disabled field does not get the focus');
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
  });

  group('text-field: the keyboard', () {
    testWidgets('text-field/keyboard: Tab goes through the fields in the visual order', (tester) async {
      final nodes = List.generate(3, (index) => FocusNode());
      for (final node in nodes) {
        addTearDown(node.dispose);
      }
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MonoTextField(label: 'One', focusNode: nodes[0]),
            MonoTextField.multiline(label: 'Two', focusNode: nodes[1]),
            MonoTextField(label: 'Three', focusNode: nodes[2]),
          ],
        ),
      );
      for (final node in nodes) {
        await tester.tab();
        expect(node.hasFocus, isTrue);
      }
      await tester.tab(back: true);
      expect(nodes[1].hasFocus, isTrue);
    });

    testWidgets('Next goes to the next text, and not to a button between the two', (tester) async {
      final next = FocusNode();
      addTearDown(next.dispose);
      final form = TestForm();
      await tester.pumpMono(
        form.around(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MonoTextField(label: 'Email', type: MonoTextFieldType.email),
              Pressable(source: 'button', onPressed: () {}, builder: (context, _) => const Text('Help')),
              const MonoTextField(label: 'Account', readOnly: true),
              MonoTextField(label: 'Phone', focusNode: next),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(EditableText).first);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(next.hasFocus, isTrue);
      expect(form.submits, 0);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(next.hasFocus, isFalse, reason: 'Done closes the keyboard');
      expect(form.submits, 0);
    });

    testWidgets('the number keyboard of an iPhone gets a bar with Next or Done', (tester) async {
      final next = FocusNode();
      addTearDown(next.dispose);
      Widget page() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MonoTextField(label: 'Phone', type: MonoTextFieldType.phone),
          MonoTextField(label: 'Price', type: MonoTextFieldType.amount, focusNode: next),
        ],
      );
      await tester.pumpMono(page());
      await tester.tap(find.byType(EditableText).first);
      await tester.pumpAndSettle();
      await tester.pumpMono(page(), around: const Around(keyboard: 300));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(next.hasFocus, isTrue);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(next.hasFocus, isFalse);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('text-field/keyboards: a number with no action of the app gets the bar with Done', (tester) async {
      for (final field in [
        const MonoTextField(label: 'Count', keyboardType: TextInputType.number),
        const MonoTextField(label: 'Price', type: MonoTextFieldType.amount),
        const MonoMoneyField(label: 'Price', currency: 'EUR'),
        const MonoTextField(label: 'Code', type: MonoTextFieldType.code),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field,
              const MonoTextField(label: 'Note'),
            ],
          ),
          around: const Around(keyboard: 300),
        );
        final entry = find.byType(EditableText).first;
        await tester.showKeyboard(entry);
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsNothing);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(entry).focusNode.hasFocus, isFalse);
        expect(find.text('Done'), findsNothing);
      }
      // A keyboard with an action key gets no bar.
      for (final type in [TextInputType.text, const TextInputType.numberWithOptions(signed: true)]) {
        await tester.pumpMono(
          MonoTextField(key: ValueKey(type), label: 'Text', keyboardType: type),
          around: const Around(keyboard: 300),
        );
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        expect([find.text('Next'), find.text('Done')], [findsNothing, findsNothing], reason: '$type');
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('Go and Search send the form, and Enter on a computer always does', (tester) async {
      final form = TestForm();
      final submitted = <String>[];
      for (final type in [MonoTextFieldType.password, MonoTextFieldType.search]) {
        await tester.pumpMono(
          form.around(MonoTextField(key: ValueKey(type), label: 'Text', type: type, onSubmitted: submitted.add)),
        );
        await tester.enterText(input, type.name);
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();
      }
      expect(submitted, ['password', 'search']);
      expect(form.submits, 2);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.macOS}));

    testWidgets(
      'text-field/composition: Escape is for the input method, and it does not close the sheet around the field',
      (tester) async {
        await tester.pumpMono(
          Builder(
            builder: (context) => MonoButton(
              onPressed: () => showMonoSheet<void>(
                context: context,
                title: 'Address',
                builder: (_) => const MonoTextField(label: 'Name'),
              ),
              child: const Text('Open'),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(input);
        await tester.pump();
        compose(tester, '\u306b\u307b', const TextRange(start: 0, end: 2));
        await tester.pump();
        // On Android, a keyboard composes each word, also a Latin one.
        final isForMethod = defaultTargetPlatform != TargetPlatform.android;
        expect(await KeyEventSimulator.simulateKeyDownEvent(LogicalKeyboardKey.escape), !isForMethod);
        await KeyEventSimulator.simulateKeyUpEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(input, isForMethod ? findsOneWidget : findsNothing);
        if (!isForMethod) return;
        compose(tester, '\u65e5\u672c', TextRange.empty);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(input, findsNothing);
      },
      variant: TargetPlatformVariant.all(),
    );

    testWidgets('text-field/composition: no check and no send, and Enter confirms the text', (tester) async {
      final checked = <String>[];
      final form = TestForm();
      await tester.pumpMono(
        form.around(
          MonoTextField(
            label: 'Name',
            validator: (value) {
              checked.add(value);
              return value.length < 2 ? 'Too short' : null;
            },
          ),
        ),
      );
      await tester.tap(input);
      await tester.pump();
      await blur(tester);
      expect(find.text('Too short'), findsOneWidget);
      checked.clear();
      await tester.tap(input);
      await tester.pump();
      compose(tester, '\u306b\u307b', const TextRange(start: 0, end: 2));
      await tester.pumpAndSettle();
      expect(checked, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(form.submits, 0);
      expect(checked, isEmpty);
      compose(tester, '\u65e5\u672c', TextRange.empty);
      await tester.pumpAndSettle();
      expect(find.text('Too short'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(form.submits, 1);
    }, variant: TargetPlatformVariant.desktop());
  });

  group('text-field: a field that saves its value', () {
    testWidgets('text-field/save text-field/moment-success: one save for a change, with the moment', (tester) async {
      final saves = <String>[];
      final moments = await tester.pumpMono(
        MonoTextField(label: 'Name', initialValue: 'Sam', onSave: (value) async => saves.add(value)),
      );
      await tester.tap(input);
      await tester.pump();
      await blur(tester);
      expect(saves, isEmpty, reason: 'The user changed nothing');
      await type(tester, 'Alex');
      expect(saves, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await blur(tester);
      expect(saves, ['Alex']);
      expect(moments, [moment(MonoMoment.success, 'text-field')]);
    });

    testWidgets('text-field/moment-success: a field of a form emits no success', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(form.around(const MonoTextField(label: 'Name')));
      await type(tester, 'Sam');
      form.fields.single.check();
      await blur(tester);
      expect(moments, isEmpty);
    });

    testWidgets('text-field/save: a failed save goes out again, and only an error of the check stops it', (
      tester,
    ) async {
      final saves = <String>[];
      String? error;
      await tester.pumpMono(
        _App(
          (context, change) => MonoTextField(
            label: 'Name',
            error: error,
            validator: _three,
            onSave: (value) async {
              saves.add(value);
              if (saves.length < 3) {
                change(() => error = 'Not saved');
                throw const FormatException('offline');
              }
              change(() => error = null);
            },
          ),
        ),
      );
      await type(tester, 'ab');
      await blur(tester);
      expect(saves, isEmpty, reason: 'An error of the check stops the save');
      await type(tester, 'abc');
      await blur(tester);
      expect(saves, ['abc']);
      expect(find.text('Not saved'), findsOneWidget);
      await tester.tap(input);
      await tester.pump();
      await blur(tester);
      expect(saves, ['abc', 'abc'], reason: 'The same text is a change that nobody saved');
      await type(tester, 'abcd');
      await blur(tester);
      expect(saves, ['abc', 'abc', 'abcd']);
      expect(find.text('Not saved'), findsNothing);
    });

    testWidgets('text-field/save: a value of the app is not a change of the user', (tester) async {
      final saves = <String>[];
      var value = 'one';
      late StateSetter change;
      await tester.pumpMono(
        _App((context, set) {
          change = set;
          return MonoTextField(
            label: 'Name',
            value: value,
            onChanged: (next) => set(() => value = next),
            onSave: saves.add,
          );
        }),
      );
      await tester.tap(input);
      await tester.pump();
      change(() => value = 'two');
      await tester.pumpAndSettle();
      await blur(tester);
      expect(saves, isEmpty);
      await type(tester, 'three');
      change(() => value = 'from the app');
      await tester.pumpAndSettle();
      await blur(tester);
      expect(saves, ['from the app'], reason: 'It saves the text on the screen');
    });

    test('the state of the saves', () {
      final state = SaveState('a');
      expect(state.start('b'), isNull, reason: 'No change of the user');
      state.change();
      expect(state.start('a'), isNull, reason: 'The user wrote the first value again');
      state.change();
      final first = state.start('b')!;
      state.change();
      final second = state.start('c')!;
      state.end(second, isSaved: true);
      state.end(first, isSaved: false);
      state.change();
      expect(state.start('c'), isNull, reason: 'The app has the later value');
      state
        ..change()
        ..reset('a');
      expect(state.start('a'), isNull);
    });

    testWidgets('the field goes away during a save and during a press', (tester) async {
      final save = Completer<void>();
      await tester.pumpMono(MonoTextField(label: 'Name', onSave: (_) => save.future, validator: (_) => null));
      await type(tester, 'Sam');
      final mouse = await tester.startGesture(const Offset(5, 5), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pumpMono(const SizedBox());
      await mouse.up();
      save.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.desktop());
  });
}
