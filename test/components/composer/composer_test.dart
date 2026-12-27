import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsValidationResult, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/composer/composer.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'field_case.dart';

// n/a composer/forced-colors: Flutter has no forced colors. The option for more contrast gives the edge, see
// composer/contrast.
// n/a composer/early-text: there is no page that shows before the program runs.

const _label = 'Add a comment';
const _failed = 'Not sent. Try again.';
const _computer = Around(size: Size(1024, 800), density: MonoDensity.pointer);
const _android = TargetPlatformVariant({TargetPlatform.android});
const _hour = Duration(hours: 1);

class _Refused implements Exception {}

void main() {
  final entry = find.byType(EditableText);
  final send = find.byType(PressScale);
  String text(WidgetTester tester) => tester.widget<EditableText>(entry).controller.text;
  bool isActive(WidgetTester tester) => tester.semanticsOf(send).flagsCollection.isEnabled == Tristate.isTrue;
  bool hasFocus(WidgetTester tester) => tester.widget<EditableText>(entry).focusNode.hasPrimaryFocus;

  /// The boxes of the field, from the outer one: the fill and the ring, then the edge.
  List<BoxDecoration> looks(WidgetTester tester) => [
    for (final box in tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(MonoComposer),
        matching: find.ancestor(of: entry, matching: find.byType(DecoratedBox)),
      ),
    ))
      box.decoration as BoxDecoration,
  ];
  Color? edge(WidgetTester tester) => looks(tester).map((it) => it.border?.top.color).nonNulls.firstOrNull;

  /// Writes a text with an input method editor, or with the keyboard of an Android phone.
  Future<void> compose(WidgetTester tester, String text, TextRange composing) async {
    await tester.showKeyboard(entry);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: composing,
      ),
    );
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {required LogicalKeyboardKey withKey}) async {
    await tester.sendKeyDownEvent(withKey);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(withKey);
  }

  Rect box(WidgetTester tester) => tester.getRect(
    find
        .descendant(
          of: find.byType(MonoComposer),
          matching: find.ancestor(of: entry, matching: find.byType(DecoratedBox)),
        )
        .first,
  );

  /// The messages of the live region of the app, each one time.
  Future<List<String>> told(WidgetTester tester, [int seconds = 4]) async {
    final log = <String>[];
    for (var i = 0; i < seconds * 4; i++) {
      final region = tester.widget<Semantics>(
        find.descendant(
          of: find.byType(AnnouncerHost),
          matching: find.byWidgetPredicate(
            (it) => it is Semantics && it.child is SizedBox && it.properties.liveRegion == true,
          ),
        ),
      );
      final now = region.properties.label ?? '';
      if (now.isNotEmpty && (log.isEmpty || log.last != now)) log.add(now);
      await tester.pump(const Duration(milliseconds: 250));
    }
    return log;
  }

  MonoComposer composer({
    String label = _label,
    String? placeholder,
    TextEditingController? controller,
    String? initialValue,
    ValueChanged<String>? onChanged,
    FutureOr<void> Function(String text)? onSend,
    String? error,
    int maxLines = 5,
    int? limit,
    Locale? locale,
    bool enabled = true,
    String? disabledReason,
    MonoComposerMessages messages = const MonoComposerMessages(),
    FocusOnKeyEventCallback? onKeyEvent,
    String? name,
  }) => MonoComposer(
    label: label,
    placeholder: placeholder,
    controller: controller,
    initialValue: initialValue,
    onChanged: onChanged,
    onSend: onSend ?? (_) {},
    error: error,
    maxLines: maxLines,
    limit: limit,
    locale: locale,
    enabled: enabled,
    disabledReason: disabledReason,
    messages: messages,
    onKeyEvent: onKeyEvent,
    name: name,
  );

  group('the text', () {
    testWidgets('composer/role: a text field with more lines, and a button with the name of its action', (
      tester,
    ) async {
      await tester.pumpMono(composer(messages: const MonoComposerMessages(send: 'Send the comment')));
      final node = tester.semanticsOf(entry);
      expect(node.label, _label);
      expect(node.flagsCollection.isTextField, isTrue);
      expect(node.flagsCollection.isMultiline, isTrue);
      final button = tester.semanticsOf(send);
      expect(button.label, 'Send the comment');
      expect(button.flagsCollection.isButton, isTrue);
    });

    testWidgets('composer/hint: the label or the hint of the app is in the empty field, on more lines', (tester) async {
      await tester.pumpMono(composer());
      expect(find.text(_label), findsOneWidget);
      expect(box(tester).contains(tester.getCenter(find.text(_label))), isTrue);
      expect(tester.widget<Text>(find.text(_label)).style!.color, tester.monoAt(entry).color.fg2);
      final low = box(tester).height;
      const long =
          'Write to the shop about the bag, the time of the delivery, the color, or a different size of the bag';
      await tester.pumpMono(composer(placeholder: long));
      expect(find.text(_label), findsNothing);
      expect(box(tester).height, greaterThan(low));
      expect(tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines, isFalse);
      expect(box(tester).bottom, greaterThan(tester.getRect(find.text(long)).bottom));
      expect(tester.semanticsOf(entry).label, _label);
      await tester.enterText(entry, 'A');
      await tester.pump();
      expect(find.text(long), findsNothing);
      expect(box(tester).height, low);
    });

    testWidgets('composer/grow: from one line to 5 lines or the number of the app, then the text scrolls', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      double height(int lines) {
        controller.text = List.filled(lines, 'x').join('\n');
        return 0;
      }

      Future<double> show(int lines, {int maxLines = 5}) async {
        height(lines);
        await tester.pumpMono(composer(controller: controller, maxLines: maxLines));
        return box(tester).height;
      }

      final one = await show(1);
      expect(one, 44);
      final line = await show(2) - one;
      expect(line, closeTo(tester.monoAt(entry).lineHeight.body, 1));
      final five = await show(5);
      expect(five, closeTo(one + 4 * line, 0.5));
      expect(five, closeTo(ComposerGeometry(tester.monoAt(entry)).textMaxHeight + one - line, 1));
      expect(await show(9), five);
      expect(
        tester
            .state<ScrollableState>(find.descendant(of: entry, matching: find.byType(Scrollable)))
            .position
            .maxScrollExtent,
        greaterThan(0),
      );
      expect(await show(9, maxLines: 2), closeTo(one + line, 0.5));
    });

    testWidgets('composer/grow: in a low window, the field takes 40 % of the height in view', (tester) async {
      await tester.pumpMono(
        composer(initialValue: List.filled(9, 'x').join('\n')),
        around: const Around(size: Windows.landscape, keyboard: 180),
      );
      final view = Windows.landscape.height - 180;
      expect(box(tester).height, lessThanOrEqualTo(view * 0.4 + 0.1));
      expect(box(tester).height, greaterThanOrEqualTo(44));
      // A window with no space still shows one line.
      await tester.pumpMono(
        composer(initialValue: 'x\nx\nx'),
        around: const Around(size: Size(600, 220), keyboard: 150),
      );
      expect(box(tester).height, 44);
    });

    testWidgets('composer/text: the app gets the text with no spaces at its ends', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(composer(onSend: texts.add, initialValue: ' \n  One  two\n\nthree \n '));
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(texts, ['One  two\n\nthree']);
      expect(text(tester), '');
      await tester.pump(_hour);
    });

    testWidgets('composer/empty: with no text or only spaces, Send is not active, and its cause is told', (
      tester,
    ) async {
      final texts = <String>[];
      await tester.pumpMono(composer(onSend: texts.add), around: _computer);
      for (final empty in ['', '  \n ']) {
        await tester.enterText(entry, empty);
        await tester.pump();
        expect(isActive(tester), isFalse);
        expect(tester.semanticsOf(send).hint, 'Write a text first');
        await tester.tap(send);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
      }
      expect(texts, isEmpty);
      await tester.enterText(entry, 'A');
      await tester.pump();
      expect(isActive(tester), isTrue);
      expect(tester.semanticsOf(send).hint, isEmpty);
    });

    testWidgets('composer/direction: Send is at the left, and the text has its own direction', (tester) async {
      await tester.pumpMono(composer(), around: const Around(direction: TextDirection.rtl));
      expect(tester.getRect(send).right, lessThan(box(tester).left));
      expect(MonoIcons.send.mirror, isTrue);
      expect(Directionality.of(tester.element(find.byType(MonoIcon))), TextDirection.rtl);
      // The hint has the direction of the layout, also when it has Latin letters.
      expect(tester.renderObject<RenderParagraph>(find.text(_label)).textDirection, TextDirection.rtl);
      await tester.enterText(entry, 'Is it blue?');
      await tester.pump();
      expect(tester.widget<EditableText>(entry).textDirection, TextDirection.ltr);
      await tester.enterText(entry, '\u0645\u0631\u062d\u0628\u0627');
      await tester.pump();
      expect(tester.widget<EditableText>(entry).textDirection, TextDirection.rtl);
    });
  });

  group('the keys', () {
    testWidgets('composer/enter: with a mouse, Enter sends one time, and Shift and Enter do not', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(composer(onSend: texts.add), around: _computer);
      await tester.click(entry);
      await tester.enterText(entry, 'One');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final isTaken = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(isTaken, isFalse, reason: 'The text gets the new line');
      expect(texts, isEmpty);
      // A key that the user holds sends one time, and it makes no new line in the empty field.
      expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.enter), isTrue);
      expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
      expect(await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter), isTrue);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump(_hour);
      expect(texts, ['One']);
      expect(text(tester), '');
      await tester.enterText(entry, 'Two');
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      expect(texts, ['One', 'Two']);
      await tester.pump(_hour);
    });

    testWidgets('composer/enter: on a touch screen, Enter makes a new line, and with the control key it sends', (
      tester,
    ) async {
      final texts = <String>[];
      await tester.pumpMono(composer(onSend: texts.add));
      expect(tester.widget<EditableText>(entry).textInputAction, TextInputAction.newline);
      await tester.tap(entry);
      await tester.enterText(entry, 'One');
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
      expect(texts, isEmpty);
      for (final key in [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.metaLeft]) {
        await tester.enterText(entry, 'With ${key.keyLabel}');
        await tester.sendKeyDownEvent(key);
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
        await tester.sendKeyUpEvent(key);
      }
      expect(texts, ['With Control Left', 'With Meta Left']);
      await tester.pump(_hour);
    });

    testWidgets('composer/composition: Enter confirms the candidate and does not send', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(composer(onSend: texts.add, limit: 3), around: _computer);
      await tester.click(entry);
      await compose(tester, 'nih', const TextRange(start: 0, end: 3));
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
      await press(tester, LogicalKeyboardKey.enter, withKey: LogicalKeyboardKey.controlLeft);
      expect(texts, isEmpty);
      // The counter has the count of the text before the composition.
      expect(find.text('3 / 3'), findsNothing);
      await compose(tester, '\u4f60\u597d', TextRange.empty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(texts, ['\u4f60\u597d']);
      await tester.pump(_hour);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.macOS}));

    testWidgets(
      'composer/composition composer/enter: on Android, each word is a composition: only the control key sends it',
      (tester) async {
        final texts = <String>[];
        await tester.pumpMono(composer(onSend: texts.add), around: _computer);
        await tester.click(entry);
        await compose(tester, 'Hello', const TextRange(start: 0, end: 5));
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
        expect(texts, isEmpty);
        await press(tester, LogicalKeyboardKey.enter, withKey: LogicalKeyboardKey.controlLeft);
        expect(texts, ['Hello']);
        await tester.pump(_hour);
      },
      variant: _android,
    );

    testWidgets('composer/enter: after a tap with a pen, Enter makes a new line', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(
        composer(onSend: texts.add),
        around: const Around(size: Windows.tablet),
      );
      await tester.click(entry);
      await tester.tap(entry, kind: PointerDeviceKind.stylus);
      await tester.enterText(entry, 'One');
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
      expect(texts, isEmpty);
    });

    testWidgets('composer: the app gets each key first', (tester) async {
      final texts = <String>[];
      var isListOpen = true;
      await tester.pumpMono(
        composer(
          onSend: texts.add,
          initialValue: '@s',
          onKeyEvent: (_, event) => isListOpen && event.logicalKey == LogicalKeyboardKey.enter
              ? KeyEventResult.handled
              : KeyEventResult.ignored,
        ),
        around: _computer,
      );
      await tester.click(entry);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(texts, isEmpty);
      isListOpen = false;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(texts, ['@s']);
      await tester.pump(_hour);
    });
  });

  group('the send', () {
    testWidgets('composer/sending: the text stays and cannot change, then the field is empty and it is told', (
      tester,
    ) async {
      final answer = Completer<void>();
      final texts = <String>[], changes = <String>[];
      await tester.pumpMono(
        composer(
          onChanged: changes.add,
          onSend: (text) {
            texts.add(text);
            return answer.future;
          },
        ),
        around: _computer,
      );
      await tester.click(entry);
      await tester.enterText(entry, 'One');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.descendant(of: send, matching: find.byType(Spinner)), findsOneWidget);
      expect(find.descendant(of: send, matching: find.byType(MonoIcon)), findsNothing);
      expect(tester.semanticsOf(send).value, 'Sending');
      expect(isActive(tester), isFalse);
      await tester.enterText(entry, 'One and more');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(send);
      expect(text(tester), 'One');
      expect(texts, ['One']);
      answer.complete();
      await tester.pump();
      await tester.pump();
      expect(text(tester), '');
      expect(changes, ['One', '']);
      expect(find.byType(Spinner), findsNothing);
      expect(await told(tester), ['Sent']);
    });

    testWidgets('composer/sending: a different text of the app stays, and the user can send it', (tester) async {
      final answers = <Completer<void>>[];
      final texts = <String>[];
      final controller = TextEditingController(text: 'One');
      addTearDown(controller.dispose);
      await tester.pumpMono(
        composer(
          controller: controller,
          onSend: (text) {
            texts.add(text);
            answers.add(Completer());
            return answers.last.future;
          },
        ),
      );
      await tester.tap(send);
      await tester.pump();
      controller.text = 'Two';
      await tester.pump();
      expect(isActive(tester), isTrue);
      await tester.enterText(entry, 'Two and three');
      await tester.pump();
      answers.first.complete();
      await tester.pump();
      await tester.pump();
      expect(controller.text, 'Two and three');
      await tester.tap(send);
      expect(texts, ['One', 'Two and three']);
      answers.last.complete();
      await tester.pump(_hour);
      expect(controller.text, '');
    });

    testWidgets('composer/failure: the text stays, and each failure shows and tells the message again', (tester) async {
      var answer = Completer<void>();
      final moments = await tester.pumpMono(composer(initialValue: 'One', onSend: (_) => answer.future));
      bool showsMessage() => find.text(_failed).evaluate().isNotEmpty;
      for (var i = 0; i < 2; i++) {
        moments.clear();
        await tester.tap(send);
        await tester.pump();
        expect(showsMessage(), isFalse, reason: 'The message goes away when the user sends again');
        answer.completeError(_Refused());
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(text(tester), 'One');
        expect(showsMessage(), isTrue);
        final node = tester.getSemantics(find.text(_failed)).getSemanticsData();
        expect(node.label, _failed);
        expect(node.flagsCollection.isLiveRegion, isTrue);
        expect(tester.semanticsOf(entry).hint, contains(_failed));
        expect(moments.map((it) => it.moment), [MonoMoment.send, MonoMoment.error]);
        answer = Completer();
      }
      // The message is above the field.
      expect(tester.getRect(find.text(_failed)).bottom, lessThan(box(tester).top));
      await tester.enterText(entry, 'One more');
      await tester.pump();
      expect(showsMessage(), isTrue);
      await tester.enterText(entry, '  ');
      await tester.pump();
      expect(showsMessage(), isFalse);
      await tester.enterText(entry, 'One');
      await tester.pump();
      expect(showsMessage(), isFalse);
    });

    testWidgets('composer/failure: an exception with no wait also shows, also in the same frame', (tester) async {
      final moments = await tester.pumpMono(composer(initialValue: 'One', onSend: (_) => throw _Refused()));
      for (var i = 0; i < 2; i++) {
        moments.clear();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(find.text(_failed), findsOneWidget);
        expect(text(tester), 'One');
        expect(moments.map((it) => it.moment), [MonoMoment.send, MonoMoment.error]);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('composer/failure: a defect in the code of the app also goes to the log', (tester) async {
      await tester.pumpMono(composer(initialValue: 'One', onSend: (_) async => throw StateError('A defect')));
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isStateError);
      expect(find.text(_failed), findsOneWidget);
    });

    testWidgets('composer/failure: the text comes back when the app emptied the field', (tester) async {
      final controller = TextEditingController(text: 'One');
      addTearDown(controller.dispose);
      final answer = Completer<void>();
      await tester.pumpMono(
        composer(
          controller: controller,
          onSend: (_) {
            controller.clear();
            return answer.future;
          },
        ),
      );
      await tester.tap(send);
      await tester.pump();
      expect(controller.text, '');
      answer.completeError(_Refused());
      await tester.pumpAndSettle();
      expect(controller.text, 'One');
      expect(find.text(_failed), findsOneWidget);
    });

    group('an app that empties the field at once,', () {
      late TextEditingController controller;
      late List<Completer<void>> answers;
      setUp(() {
        controller = TextEditingController();
        answers = [];
      });
      tearDown(() => controller.dispose());

      MonoComposer quick() => composer(
        controller: controller,
        onSend: (_) {
          controller.clear();
          answers.add(Completer());
          return answers.last.future;
        },
      );
      Future<void> write(WidgetTester tester, String text, {bool sends = true}) async {
        await tester.enterText(entry, text);
        await tester.pump();
        if (sends) await tester.tap(send);
        await tester.pump();
      }

      Iterable<MonoMoment> errors(List<MonoMomentEvent> moments) =>
          moments.map((it) => it.moment).where((it) => it == MonoMoment.error);

      testWidgets('composer/failure: the message also shows when the user wrote the next text', (tester) async {
        final moments = await tester.pumpMono(quick());
        await write(tester, 'First');
        await write(tester, 'Second', sends: false);
        answers.single.completeError(_Refused());
        await tester.pumpAndSettle();
        expect(controller.text, 'Second');
        expect(find.text(_failed), findsOneWidget);
        expect(errors(moments), hasLength(1));
        // The next send takes the message away.
        await write(tester, 'Second');
        expect(find.text(_failed), findsNothing);
      });

      testWidgets('composer/failure: a later text that goes out keeps the message, and each failure is told', (
        tester,
      ) async {
        final moments = await tester.pumpMono(quick());
        for (final text in ['First', 'Second', 'Third']) {
          await write(tester, text);
        }
        await write(tester, 'Fourth', sends: false);
        answers.first.completeError(_Refused());
        await tester.pumpAndSettle();
        expect(find.text(_failed), findsOneWidget);
        answers.last.complete();
        await tester.pumpAndSettle();
        expect(await told(tester), ['Sent']);
        expect(find.text(_failed), findsOneWidget);
        answers[1].completeError(_Refused());
        await tester.pump();
        await tester.pump();
        expect(find.text(_failed), findsNothing, reason: 'A screen reader reads the same words again');
        await tester.pumpAndSettle();
        expect(find.text(_failed), findsOneWidget);
        expect(errors(moments), hasLength(2));
        expect(controller.text, 'Fourth');
      });

      testWidgets('composer/sending: the same words again are a new text', (tester) async {
        await tester.pumpMono(quick());
        await write(tester, 'Yes');
        await write(tester, 'Yes', sends: false);
        expect(isActive(tester), isTrue);
        await write(tester, 'Yes, please', sends: false);
        expect(controller.text, 'Yes, please');
        await write(tester, 'Yes', sends: false);
        answers.single.complete();
        await tester.pump(_hour);
        expect(controller.text, 'Yes');
      });
    });

    group('a controller for each conversation:', () {
      late TextEditingController sam, alex;
      late Completer<void> answer;
      final changes = <String>[];
      setUp(() {
        sam = TextEditingController(text: 'For Sam');
        alex = TextEditingController();
        changes.clear();
      });
      MonoComposer page(TextEditingController controller) =>
          composer(controller: controller, onSend: (_) => answer.future, onChanged: changes.add);

      /// Sends the text for Sam and goes to the conversation with Alex.
      Future<List<MonoMomentEvent>> leave(WidgetTester tester) async {
        addTearDown(alex.dispose);
        answer = Completer();
        await tester.pumpMono(page(sam));
        await tester.tap(send);
        await tester.pump();
        final moments = await tester.pumpMono(page(alex), settle: false);
        await tester.pump();
        expect(isActive(tester), isFalse);
        expect(find.byType(Spinner), findsNothing);
        return moments;
      }

      testWidgets('composer/failure: a text that does not go out stays in its conversation', (tester) async {
        addTearDown(() => sam.dispose());
        final moments = await leave(tester);
        sam.clear();
        answer.completeError(_Refused());
        await tester.pumpAndSettle();
        expect((sam.text, alex.text), ('For Sam', ''));
        expect(find.text(_failed), findsNothing);
        expect(moments, isEmpty);
        await tester.pumpMono(page(sam));
        expect(find.text(_failed), findsOneWidget);
        await tester.pumpMono(page(alex));
        expect(find.text(_failed), findsNothing);
        expect(changes, isEmpty);
      });

      testWidgets('composer/sending: a text that goes out leaves only its conversation', (tester) async {
        addTearDown(() => sam.dispose());
        await leave(tester);
        alex.text = 'For Alex';
        answer.complete();
        await tester.pumpAndSettle();
        expect((sam.text, alex.text), ('', 'For Alex'));
        expect(await told(tester), isEmpty);
        expect(changes, isEmpty);
      });

      testWidgets('composer/sending: a conversation that comes back still waits for its answer', (tester) async {
        addTearDown(() => sam.dispose());
        await leave(tester);
        await tester.pumpMono(page(sam), settle: false);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(Spinner), findsOneWidget);
        await tester.enterText(entry, 'For Sam and more');
        expect(sam.text, 'For Sam');
        answer.complete();
        await tester.pump(_hour);
        expect(sam.text, '');
      });

      for (final isSent in [true, false]) {
        testWidgets('a conversation that the app closed gives no error (${isSent ? 'sent' : 'not sent'})', (
          tester,
        ) async {
          await leave(tester);
          if (!isSent) sam.clear();
          sam.dispose();
          isSent ? answer.complete() : answer.completeError(_Refused());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(alex.text, '');
        });
      }
    });

    testWidgets('composer/error: the error of the app wins, and it does not show while the text goes out', (
      tester,
    ) async {
      const refused = 'A comment cannot have a link.';
      String? error;
      var answer = Completer<void>();
      late StateSetter change;
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return composer(initialValue: 'One', error: error, onSend: (_) => answer.future);
          },
        ),
      );
      final mono = tester.monoAt(entry);
      expect(edge(tester), isNull);
      await tester.tap(send);
      await tester.pump();
      change(() => error = refused);
      await tester.pump();
      expect(find.text(refused), findsNothing);
      answer.completeError(_Refused());
      await tester.pumpAndSettle();
      expect(find.text(refused), findsOneWidget);
      expect(find.text(_failed), findsNothing);
      expect(edge(tester), mono.color.danger);
      expect(tester.semanticsOf(entry).validationResult, SemanticsValidationResult.invalid);
      final icon = find.byWidgetPredicate((it) => it is MonoIcon && it.icon == MonoIcons.error);
      expect(tester.getSize(icon).width, ComposerGeometry(mono).errorIcon);
      expect(tester.getRect(icon).right, lessThan(tester.getRect(find.text(refused)).left));
      expect(moments.where((it) => it.moment == MonoMoment.error), hasLength(1));
      // It stays during the edit, and until the app removes it.
      await tester.enterText(entry, 'Two');
      await tester.pump();
      expect(find.text(refused), findsOneWidget);
      answer = Completer();
      await tester.tap(send);
      await tester.pump();
      expect(find.text(refused), findsNothing);
      expect(edge(tester), isNull);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text(refused), findsOneWidget);
      change(() => error = null);
      await tester.pump();
      expect(find.text(refused), findsNothing);
      expect(find.text(_failed), findsNothing);
      await tester.pump(_hour);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('composer/focus-stays: the keyboard stays open on ${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        final answer = Completer<void>();
        await tester.pumpMono(composer(onSend: (_) => answer.future));
        await tester.showKeyboard(entry);
        await tester.enterText(entry, 'One');
        await tester.pump();
        await tester.tap(send);
        await tester.pump(const Duration(seconds: 1));
        expect(hasFocus(tester), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(tester.widget<EditableText>(entry).readOnly, isFalse);
        answer.complete();
        await tester.pump(_hour);
        expect(hasFocus(tester), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('composer/focus-stays: from Send, the focus goes to the field, and from a different place it stays', (
      tester,
    ) async {
      final other = FocusNode();
      addTearDown(other.dispose);
      await tester.pumpMono(
        Column(
          children: [
            Focus(focusNode: other, child: const SizedBox.square(dimension: 44)),
            composer(initialValue: 'One'),
          ],
        ),
        around: _computer,
      );
      other.requestFocus();
      await tester.pump();
      await tester.click(send);
      await tester.pump(_hour);
      expect(text(tester), '');
      expect(other.hasPrimaryFocus, isTrue);
      await tester.enterText(entry, 'Two');
      await tester.tab();
      expect(hasFocus(tester), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(_hour);
      expect(text(tester), '');
      expect(hasFocus(tester), isTrue);
    });

    testWidgets('composer: the end of a send after the end of the composer does nothing', (tester) async {
      final answer = Completer<void>();
      await tester.pumpMono(composer(initialValue: 'One', onSend: (_) => answer.future));
      await tester.tap(send);
      await tester.pumpMono(const SizedBox());
      answer.completeError(_Refused());
      await tester.pump(_hour);
      expect(tester.takeException(), isNull);
    });
  });

  group('the limit', () {
    testWidgets('composer/limit: the counter shows from 90 % with the characters that the reader sees', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(composer(limit: 10, onSend: texts.add), around: _computer);
      final mono = tester.monoAt(entry);
      await tester.click(entry);
      await tester.enterText(entry, '12345678');
      await tester.pump();
      expect(find.text('8 / 10'), findsNothing);
      // A family is one character for the reader and more than one for the computer.
      await tester.enterText(entry, '12345678\u{1F468}\u200D\u{1F469}\u200D\u{1F467}');
      await tester.pump();
      expect(find.text('9 / 10'), findsOneWidget);
      expect(tester.widget<Text>(find.text('9 / 10')).style!.color, mono.color.fgMuted);
      expect(tester.semanticsOf(entry).hint, contains('9 of 10 characters'));
      expect(isActive(tester), isTrue);
      await tester.enterText(entry, '123456789012');
      await tester.pump();
      expect(text(tester), hasLength(12));
      expect(find.text('12 / 10'), findsOneWidget);
      expect(tester.widget<Text>(find.text('12 / 10')).style!.color, mono.color.dangerText);
      expect(edge(tester), mono.color.danger);
      expect(isActive(tester), isFalse);
      expect(tester.semanticsOf(send).hint, '2 characters over the limit');
      expect(await told(tester), ['2 characters over the limit']);
      await tester.enterText(entry, '1234567890123');
      await tester.pump();
      expect(await told(tester), isEmpty, reason: 'It is told one time');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(await told(tester), ['3 characters over the limit'], reason: 'And at each try');
      expect(texts, isEmpty);
      await tester.enterText(entry, '1234567890');
      await tester.pump();
      expect(edge(tester), isNull);
      expect(isActive(tester), isTrue);
    });

    testWidgets('composer/limit: on Android, the counter also counts the word that the user writes', (tester) async {
      final texts = <String>[];
      await tester.pumpMono(composer(limit: 10, onSend: texts.add));
      await compose(tester, 'Hello ', TextRange.empty);
      await compose(tester, 'Hello wonderful', const TextRange(start: 6, end: 15));
      expect(find.text('15 / 10'), findsOneWidget);
      expect(isActive(tester), isFalse);
      await tester.tap(send);
      await press(tester, LogicalKeyboardKey.enter, withKey: LogicalKeyboardKey.controlLeft);
      expect(texts, isEmpty);
    }, variant: _android);

    testWidgets('composer/limit: a text over the limit does not go out before the end of its composition', (
      tester,
    ) async {
      final texts = <String>[];
      await tester.pumpMono(composer(limit: 3, onSend: texts.add));
      await compose(tester, 'nihao', const TextRange(start: 0, end: 5));
      expect(find.text('5 / 3'), findsNothing);
      await tester.tap(send);
      expect(texts, isEmpty);
      expect(await told(tester), ['2 characters over the limit']);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    test('composer/limit: a limit of less than 1 gives an assertion', () {
      expect(() => composer(limit: 0), throwsAssertionError);
      expect(() => composer(limit: -1), throwsAssertionError);
    });

    testWidgets('composer/limit: the numbers have the format of the locale', (tester) async {
      await tester.pumpMono(composer(limit: 1000, locale: const Locale('de'), initialValue: 'x' * 1200));
      expect(find.text('1.200 / 1.000'), findsOneWidget);
      expect(tester.semanticsOf(send).hint, contains('200'));
    });
  });

  group('the look', () {
    testWidgets('composer/density: 32 px and 14 px for pointer, 44 px and 16 px for touch, with a gap of 8 px', (
      tester,
    ) async {
      for (final (density, height, size) in [(MonoDensity.pointer, 32.0, 14.0), (MonoDensity.touch, 44.0, 16.0)]) {
        await tester.pumpMono(
          composer(initialValue: 'One'),
          around: Around(density: density),
        );
        final mono = tester.monoAt(entry), geometry = ComposerGeometry(mono);
        expect(box(tester).height, height);
        expect(tester.getSize(send), Size.square(height));
        expect(tester.getRect(send).left - box(tester).right, 8);
        expect(tester.widget<EditableText>(entry).style.fontSize, size);
        expect(tester.getRect(entry).left - box(tester).left, geometry.fieldPaddingInline);
        expect(looks(tester).first.borderRadius, BorderRadius.circular(geometry.fieldRadius));
        expect(looks(tester).first.color, mono.color.selected);
      }
    });

    testWidgets('composer/place: Send and the last line stay at the bottom edge, and the message is above', (
      tester,
    ) async {
      Future<void> show({String value = 'One', String? error}) => tester.pumpMono(
        composer(initialValue: value, error: error),
        alignment: Alignment.bottomCenter,
      );
      await show();
      final bottom = box(tester).bottom, place = tester.getRect(send);
      await tester.enterText(entry, 'One\ntwo\nthree');
      await tester.pumpAndSettle();
      expect(box(tester).bottom, bottom);
      expect(tester.getRect(send), place);
      expect(place.bottom, bottom);
      await show(error: 'Not correct');
      expect(tester.getRect(send), place);
      expect(tester.getRect(find.text('Not correct')).bottom, lessThan(box(tester).top));
      final geometry = ComposerGeometry(tester.monoAt(entry));
      expect(
        tester.getRect(find.byWidgetPredicate((it) => it is MonoIcon && it.icon == MonoIcons.error)).left,
        box(tester).left + geometry.fieldPaddingInline,
      );
      expect(box(tester).bottom, bottom);
    });

    testWidgets('composer/focus: each input method shows a ring of 2 px directly around the field', (tester) async {
      await tester.pumpMono(composer(), around: _computer);
      final mono = tester.monoAt(entry);
      expect(looks(tester).first.boxShadow, isEmpty);
      for (final focus in [() => tester.tap(entry), () => tester.click(entry), () => tester.tab()]) {
        await focus();
        await tester.pumpAndSettle();
        final ring = looks(tester).first.boxShadow!.single;
        expect(ring.color, mono.color.ring);
        expect(ring.spreadRadius, 2);
        expect(ring.blurRadius, 0);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        expect(looks(tester).first.boxShadow, isEmpty);
      }
      // The ring of Send shows for a key.
      await tester.enterText(entry, 'One');
      await tester.tab();
      expect(tester.widget<FocusRing>(find.descendant(of: send, matching: find.byType(FocusRing))).show, isTrue);
    });

    testWidgets('composer/contrast: with more contrast, the field has an edge', (tester) async {
      await tester.pumpMono(composer(), around: const Around(moreContrast: true));
      final mono = tester.monoAt(entry);
      expect(mono.moreContrast, isTrue);
      expect(edge(tester), mono.color.fieldLine);
      await tester.pumpMono(composer(error: 'Not correct'), around: const Around(moreContrast: true));
      expect(edge(tester), mono.color.danger);
    });

    testWidgets('composer/motion: the field grows at once, an error fades in, and Send does not scale', (tester) async {
      final around = _computer.copyWith(reducedMotion: true);
      await tester.pumpMono(composer(initialValue: 'One'), around: around);
      await tester.enterText(entry, 'One\ntwo');
      await tester.pump();
      final height = box(tester).height;
      await tester.pumpAndSettle();
      expect(box(tester).height, height);
      await tester.pumpMono(
        composer(initialValue: 'One', error: 'Not correct'),
        around: around,
        settle: false,
      );
      double opacity() => tester
          .widgetList<FadeTransition>(
            find.ancestor(of: find.text('Not correct'), matching: find.byType(FadeTransition)),
          )
          .fold(1, (all, it) => all * it.opacity.value);
      double shown() => find
          .ancestor(of: find.text('Not correct'), matching: find.byType(Opacity))
          .evaluate()
          .fold(opacity(), (all, it) => all * (it.widget as Opacity).opacity);
      expect(shown(), lessThan(0.5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(shown(), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(shown(), 1);
      final before = tester.getRect(find.descendant(of: send, matching: find.byType(MonoIcon)));
      final press = await tester.startGesture(tester.getCenter(send), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.descendant(of: send, matching: find.byType(MonoIcon))), before);
      await press.up();
      await tester.pump(_hour);
    });
  });

  group('the state', () {
    testWidgets('composer/disabled: no input, a cause in full opacity that is told, and the focus stays', (
      tester,
    ) async {
      const reason = 'Sign in to write a comment.';
      final texts = <String>[];
      Future<List<MonoMomentEvent>> show({required bool enabled}) => tester.pumpMono(
        composer(
          initialValue: 'One',
          enabled: enabled,
          disabledReason: reason,
          error: 'Not correct',
          onSend: texts.add,
        ),
        around: _computer,
        settle: false,
      );
      await show(enabled: true);
      expect(find.text(reason), findsNothing);
      await tester.click(entry);
      await tester.pump();
      final moments = await show(enabled: false);
      expect(await told(tester), [reason]);
      await tester.pumpAndSettle();
      expect(hasFocus(tester), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(send);
      await tester.enterText(entry, 'Two');
      await tester.pumpAndSettle();
      expect(text(tester), 'One');
      expect(texts, isEmpty);
      expect(moments, isEmpty);
      expect(find.text('Not correct'), findsNothing);
      final off = tester.monoAt(entry).opacity.disabled;
      double opacity(Finder finder) => find
          .ancestor(of: finder, matching: find.byType(Opacity))
          .evaluate()
          .fold(1, (all, it) => all * (it.widget as Opacity).opacity);
      expect(opacity(entry), off);
      expect(opacity(find.text(reason)), 1);
      expect(tester.getRect(find.text(reason)).bottom, lessThan(box(tester).top));
      final node = tester.semanticsOf(entry);
      expect(node.flagsCollection.isEnabled, Tristate.isFalse);
      expect(node.hint, contains(reason));
      expect(tester.semanticsOf(send).hint, contains(reason));
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.tab();
      expect(hasFocus(tester), isFalse);
    });

    testWidgets(
      'composer/form: the form gets the text, a reset brings the first text back, and Enter does not send it',
      (tester) async {
        final forms = <Object?>[], texts = <String>[];
        var answer = Completer<void>();
        await tester.pumpMono(
          MonoForm(
            scrolls: false,
            submitLabel: 'Save',
            onReset: () => true,
            onSubmit: (data) {
              forms.add(data['note']);
              return MonoForm.stopped;
            },
            secondary: [
              Builder(
                builder: (context) => MonoButton(onPressed: MonoForm.of(context).reset, child: const Text('Reset')),
              ),
            ],
            children: [
              composer(
                name: 'note',
                initialValue: 'First',
                onSend: (text) {
                  texts.add(text);
                  return answer.future;
                },
              ),
            ],
          ),
          around: _computer,
        );
        final button = find.descendant(of: find.byType(MonoComposer), matching: send);
        await tester.click(entry);
        await tester.enterText(entry, 'Second');
        await tester.click(find.text('Save'));
        await tester.pumpAndSettle();
        expect(forms, ['Second']);
        expect(texts, isEmpty);
        for (final isSent in [true, false]) {
          await tester.enterText(entry, 'Third');
          await tester.pump();
          await tester.click(button);
          await tester.pump();
          await tester.click(find.text('Reset'));
          await tester.pump();
          expect(text(tester), 'First');
          isSent ? answer.complete() : answer.completeError(_Refused());
          expect(await told(tester), isEmpty);
          expect(text(tester), 'First', reason: 'The late answer changes nothing');
          expect(find.text(_failed), findsNothing);
          answer = Completer();
        }
        expect(texts, ['Third', 'Third']);
        expect(forms, ['Second']);
        // A text that did not go out: the message goes away with the reset.
        await tester.enterText(entry, 'Fourth');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        answer.completeError(_Refused());
        await tester.pumpAndSettle();
        expect(find.text(_failed), findsOneWidget);
        await tester.click(find.text('Reset'));
        await tester.pumpAndSettle();
        expect(find.text(_failed), findsNothing);
        expect(text(tester), 'First');
      },
    );

    testWidgets('composer/form: after its own send, an empty composer is no change of the user', (tester) async {
      final form = MonoFormController();
      final button = find.descendant(of: find.byType(MonoComposer), matching: send);
      addTearDown(form.dispose);
      var answer = Completer<void>();
      await tester.pumpMono(
        MonoForm(
          controller: form,
          onSubmit: (_) => null,
          children: [composer(name: 'note', initialValue: 'Hello', onSend: (_) => answer.future)],
        ),
        alignment: null,
      );
      expect(form.isChanged, isFalse);
      await tester.enterText(entry, 'Hello Sam');
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(form.isChanged, isTrue);
      answer.complete();
      await tester.pump(_hour);
      expect((text(tester), form.isChanged), ('', false));
      answer = Completer();
      await tester.enterText(entry, 'Two');
      await tester.pump();
      await tester.tap(button);
      answer.completeError(_Refused());
      await tester.pumpAndSettle();
      expect((text(tester), form.isChanged), ('Two', true));
    });

    testWidgets('composer: a list that scrolls keeps the text of the user, and a text that did not go out', (
      tester,
    ) async {
      await tester.pumpMono(
        ListView(
          children: [
            composer(onSend: (_) => throw _Refused()),
            for (var i = 0; i < 40; i++) SizedBox(height: 100, child: Text('Comment $i')),
          ],
        ),
        alignment: null,
      );
      Future<void> scroll() async {
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        for (final distance in [-3000.0, 3500.0]) {
          await tester.drag(find.byType(ListView), Offset(0, distance));
          await tester.pumpAndSettle();
        }
      }

      await tester.enterText(entry, 'A long comment');
      await scroll();
      expect(text(tester), 'A long comment');
      await tester.tap(send);
      await tester.pumpAndSettle();
      await scroll();
      expect(text(tester), 'A long comment');
      expect(find.text(_failed), findsOneWidget);
    });

    testWidgets('composer/moment: send with the text, and error one time', (tester) async {
      final order = <String>[];
      final moments = await tester.pumpMono(composer(initialValue: 'One', onSend: order.add));
      await tester.tap(send);
      await tester.pump(_hour);
      expect(moments, [moment(MonoMoment.send, 'composer')]);
      await tester.tap(send);
      expect(moments, hasLength(1));
      expect(order, ['One']);
      moments.clear();
      final errors = await tester.pumpMono(composer(error: 'Not correct'));
      await tester.enterText(entry, 'Two');
      await tester.pumpMono(composer(error: 'Not correct'));
      expect([...moments, ...errors], [moment(MonoMoment.error, 'composer')]);
    });

    test('composer/no-direct-feedback: the code starts no haptic and no sound', () {
      final code = File('lib/src/components/composer/composer.dart').readAsStringSync();
      expect(code, isNot(contains('HapticFeedback')));
      expect(code, isNot(contains('SystemSound')));
    });

    testWidgets('composer: a new controller and a new focus node take their place', (tester) async {
      final first = TextEditingController(text: 'One'), second = TextEditingController(text: 'Two');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpMono(composer(controller: first));
      await tester.pumpMono(composer(controller: second));
      expect(text(tester), 'Two');
      first.text = 'Three';
      await tester.pump();
      expect(text(tester), 'Two');
      await tester.pumpMono(composer());
      expect(text(tester), 'Two');
      expect(tester.takeException(), isNull);
    });
  });

  final samples = <String, WidgetBuilder>{
    'empty': (_) => composer(label: 'Add a comment about the bag that you bought'),
    'text': (_) => composer(initialValue: 'Is the bag also available in a large size?\nThank you.'),
    'error': (_) => composer(
      initialValue: 'A longer text is not cut. The user makes it shorter.',
      limit: 20,
      error: 'A comment cannot have a link. Remove the link.',
    ),
    'disabled': (_) => composer(enabled: false, disabledReason: 'Sign in to write a comment.'),
  };
  sizeTests('composer', samples);
  targetTests('composer', samples);
  contrastTests('composer', samples);
  fieldTests(fieldCase);
}
