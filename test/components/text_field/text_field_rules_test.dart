import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'fields.dart';

const _irish = Locale('en', 'IE');

void main() {
  final input = find.byType(EditableText);

  Future<void> blur(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(input, text);
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester) => tester.widget<EditableText>(input).controller.text;
  final wrong = find.textContaining('Type an amount');

  group('the text of the app', () {
    testWidgets('the app writes again the text that the user typed: the field has it, and a rebuild keeps it', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final form = TestForm();
      Widget page(String help) => form.around(
        MonoTextField(
          label: 'Search',
          name: 'q',
          controller: controller,
          help: help,
          validator: (value) => value.isEmpty ? 'Empty' : null,
        ),
      );
      await tester.pumpMono(page('a'));
      await type(tester, 'bag');
      controller.clear();
      await tester.pumpAndSettle();
      expect(form.values, {'q': ''});
      controller.text = 'bag';
      await tester.pumpAndSettle();
      expect(form.values, {'q': 'bag'});
      await blur(tester);
      expect(find.text('Empty'), findsNothing);
      await tester.pumpMono(page('b'));
      expect(controller.text, 'bag');
    });

    testWidgets('the app can empty its controller in onChanged', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final form = TestForm();
      await tester.pumpMono(
        form.around(
          MonoTextField(
            label: 'Tag',
            name: 'tag',
            controller: controller,
            onChanged: (value) {
              if (value.endsWith(',')) controller.clear();
            },
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        await type(tester, 'bag,');
        expect(text(tester), '');
        expect(form.values, {'tag': ''});
      }
    });

    testWidgets('text-field/reset: with a new controller, the reset brings the text of that controller', (
      tester,
    ) async {
      final a = TextEditingController(text: 'one'), b = TextEditingController(text: 'two');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final form = TestForm();
      Widget page(TextEditingController controller) =>
          form.around(MonoTextField(label: 'Name', name: 'n', controller: controller));
      await tester.pumpMono(page(a));
      await tester.pumpMono(page(b));
      await type(tester, 'three');
      form.reset();
      await tester.pumpAndSettle();
      expect(b.text, 'two');
      expect(form.values, {'n': 'two'});
    });
  });

  group('the amount', () {
    /// A page of an app that keeps its amount when it gets no amount.
    Widget keeper(
      ValueChanged<StateSetter> onSet,
      ValueGetter<int> amount,
      ValueChanged<int> give, {
      ValueGetter<bool>? on,
    }) => StatefulBuilder(
      builder: (context, set) {
        onSet(set);
        return MonoMoneyField(
          label: 'Price',
          currency: 'EUR',
          locale: _irish,
          value: amount(),
          enabled: on?.call() ?? true,
          onChanged: (value) {
            if (value != null) set(() => give(value));
          },
        );
      },
    );

    testWidgets('text-field/money-error: a wrong text shows an error also when the app keeps its amount', (
      tester,
    ) async {
      var amount = 2550;
      late StateSetter change;
      await tester.pumpMono(keeper((set) => change = set, () => amount, (value) => amount = value));
      await type(tester, '30.5o');
      expect(wrong, findsNothing);
      await blur(tester);
      expect(text(tester), '30.5o');
      expect(wrong, findsOneWidget);
      expect(amount, 2550);
      // A build with the same amount changes nothing.
      change(() {});
      await tester.pumpAndSettle();
      expect(text(tester), '30.5o');
      change(() => amount = 500);
      await tester.pumpAndSettle();
      expect(text(tester), '5.00');
      expect(wrong, findsNothing);
    });

    testWidgets('text-field/money-error: the user corrects the wrong text', (tester) async {
      var amount = 2550;
      await tester.pumpMono(keeper((_) {}, () => amount, (value) => amount = value));
      await type(tester, '30.5o');
      await blur(tester);
      await type(tester, '30.5');
      expect(wrong, findsNothing);
      await blur(tester);
      expect(amount, 3050);
      expect(text(tester), '30.50');
      // The user removes the amount, and the app does not permit it: that is not a wrong text.
      await type(tester, '');
      await blur(tester);
      expect(text(tester), '30.50');
      expect(wrong, findsNothing);
    });

    testWidgets('text-field/money-limit: a disabled field shows the amount of the app and not a wrong text', (
      tester,
    ) async {
      var amount = 2550, on = true;
      late StateSetter change;
      await tester.pumpMono(keeper((set) => change = set, () => amount, (value) => amount = value, on: () => on));
      await type(tester, '30.5o');
      await blur(tester);
      change(() => on = false);
      await tester.pumpAndSettle();
      expect(text(tester), '25.50');
      change(() => on = true);
      await tester.pumpAndSettle();
      expect(text(tester), '25.50');
      expect(wrong, findsNothing, reason: 'The error was of the wrong text');
    });

    testWidgets('text-field/money-currency: a wrong text stays with a new currency when the app keeps its amount', (
      tester,
    ) async {
      final values = <int?>[];
      Widget page(String currency) =>
          MonoMoneyField(label: 'Price', currency: currency, locale: _irish, value: 2550, onChanged: values.add);
      await tester.pumpMono(page('EUR'));
      await type(tester, '1.234');
      await blur(tester);
      expect(wrong, findsOneWidget);
      await tester.pumpMono(page('KWD'));
      await tester.pumpAndSettle();
      expect(values, [null, 1234], reason: 'It is an amount in the new currency');
      expect(wrong, findsNothing);
    });

    testWidgets('text-field/money-negative: the keyboard keeps its minus sign during the full edit', (tester) async {
      int? amount = -2550;
      late StateSetter change;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, set) {
            change = set;
            return MonoMoneyField(
              label: 'Refund',
              currency: 'EUR',
              locale: _irish,
              value: amount,
              onChanged: (value) => set(() => amount = value),
            );
          },
        ),
      );
      bool? signed() => tester.widget<EditableText>(input).keyboardType.signed;
      expect(signed(), isTrue);
      for (final next in ['', '3', '']) {
        await type(tester, next);
        expect(signed(), isTrue, reason: 'after "$next"');
      }
      change(() => amount = 700);
      await tester.pumpAndSettle();
      expect(signed(), isTrue, reason: 'The user types');
      await blur(tester);
      expect(signed(), isFalse, reason: 'The amount of the app is not negative now');
    });

    for (final first in ['-25.5o', '', '30']) {
      testWidgets('text-field/money-negative: after "$first", the user can write the amount of the app again', (
        tester,
      ) async {
        final values = <int?>[];
        await tester.pumpMono(
          MonoMoneyField(label: 'Refund', currency: 'EUR', locale: _irish, initialValue: -2550, onChanged: values.add),
        );
        await type(tester, first);
        await blur(tester);
        await type(tester, '-25.50');
        await blur(tester);
        expect(wrong, findsNothing);
        expect(values.last, -2550);
        await type(tester, '-25.51');
        await blur(tester);
        expect(wrong, findsOneWidget, reason: 'The app does not permit a different negative amount');
      });
    }
  });

  group('the save', () {
    testWidgets('text-field/save: a field that the app removes during the edit saves the change', (tester) async {
      final saves = <String>[];
      var step = 0, saved = '';
      final moments = await tester.pumpMono(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The app builds in its function.
              if (step == 0) MonoTextField(label: 'Name', onSave: (value) => set(() => saves.add(saved = value))),
              Text('Saved: $saved'),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => set(() => step = 1),
                child: const SizedBox(height: 60, width: 300, child: Text('Continue')),
              ),
            ],
          ),
        ),
      );
      await tester.tap(input);
      await type(tester, 'Sam');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(input, findsNothing);
      expect(saves, ['Sam']);
      expect(find.text('Saved: Sam'), findsOneWidget);
      expect(moments, isEmpty);
    });

    testWidgets('text-field/save: a removed field saves no wrong value, and nothing without a change', (tester) async {
      final saves = <Object?>[];
      Future<void> remove(Widget field, String? typed) async {
        await tester.pumpMono(KeyedSubtree(key: UniqueKey(), child: field));
        await tester.showKeyboard(input);
        if (typed != null) await type(tester, typed);
        await tester.pumpMono(const SizedBox());
        await tester.pumpAndSettle();
      }

      await remove(MonoTextField(label: 'Name', initialValue: 'Sam', onSave: saves.add), null);
      await remove(MonoTextField(label: 'Name', validator: (_) => 'Wrong', onSave: saves.add), 'Alex');
      await remove(MonoMoneyField(label: 'Price', currency: 'EUR', value: 100, onSave: saves.add), '1o');
      expect(saves, isEmpty);
      await remove(MonoMoneyField(label: 'Price', currency: 'EUR', locale: _irish, onSave: saves.add), '10');
      expect(saves, [1000]);
    });

    testWidgets('text-field/save text-field/money-format: the system fills a field with no focus', (tester) async {
      final saves = <int?>[];
      int? amount;
      late StateSetter change;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, set) {
            change = set;
            return MonoMoneyField(
              label: 'Price',
              currency: 'EUR',
              locale: _irish,
              value: amount,
              onChanged: (value) => set(() => amount = value),
              onSave: saves.add,
            );
          },
        ),
      );
      tester.state<EditableTextState>(input).autofill(const TextEditingValue(text: '1234.5'));
      await tester.pumpAndSettle();
      expect(amount, 123450);
      expect(text(tester), '1,234.50');
      expect(saves, [123450]);
      change(() => amount = 500);
      await tester.pumpAndSettle();
      expect(text(tester), '5.00');
    });

    testWidgets('text-field/error-timing: a wrong text of the system shows no error before the check', (tester) async {
      final saves = <String>[];
      final form = TestForm();
      Widget page({bool on = true}) => form.around(
        MonoTextField(
          label: 'Email',
          type: MonoTextFieldType.email,
          enabled: on,
          validator: (value) => value.contains('@') ? null : 'Type an address',
          onSave: saves.add,
        ),
      );
      await tester.pumpMono(page());
      final state = tester.state<EditableTextState>(input)..autofill(const TextEditingValue(text: 'sam'));
      await tester.pumpAndSettle();
      await tester.pumpMono(page(on: false));
      await tester.pumpMono(page());
      expect(find.text('Type an address'), findsNothing);
      expect(saves, isEmpty);
      expect(form.fields.single.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Type an address'), findsOneWidget);
      state.autofill(const TextEditingValue(text: 'sam@example.com'));
      await tester.pumpAndSettle();
      expect(find.text('Type an address'), findsNothing);
      expect(saves, ['sam@example.com']);
    });
  });

  group('the focus', () {
    testWidgets('text-field/save text-field/focus: a new focus node ends the edit, and the change goes out', (
      tester,
    ) async {
      final a = FocusNode(), b = FocusNode();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final saves = <String>[], focus = <bool>[];
      Widget page(FocusNode? node) =>
          MonoTextField(label: 'Name', focusNode: node, onSave: saves.add, onFocusChange: focus.add);
      bool ring() => tester.widget<FieldBox>(find.byType(FieldBox)).focused;
      await tester.pumpMono(page(a));
      await type(tester, 'Sam');
      expect(ring(), isTrue);
      await tester.pumpMono(page(b));
      await tester.pumpAndSettle();
      expect(a.hasFocus || b.hasFocus, isFalse);
      expect(ring(), isFalse);
      expect(saves, ['Sam']);
      expect(focus, [true, false]);
    });

    testWidgets('text-field/focus: the app gives the focus to the new node, and the edit continues', (tester) async {
      final a = FocusNode(), b = FocusNode();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final saves = <String>[], focus = <bool>[];
      Widget page(FocusNode node) =>
          MonoTextField(label: 'Name', focusNode: node, onSave: saves.add, onFocusChange: focus.add);
      await tester.pumpMono(page(a));
      await type(tester, 'Sam');
      b.requestFocus();
      await tester.pumpMono(page(b));
      await tester.pumpAndSettle();
      expect(b.hasFocus, isTrue);
      expect(focus, [true]);
      expect(saves, isEmpty);
      await blur(tester);
      expect(saves, ['Sam']);
    });

    testWidgets('the field keeps the setting canRequestFocus of the node of the app', (tester) async {
      final closed = FocusNode(canRequestFocus: false), open = FocusNode();
      addTearDown(closed.dispose);
      addTearDown(open.dispose);
      Widget page(FocusNode node, {bool on = true}) => MonoTextField(label: 'Name', focusNode: node, enabled: on);
      for (final (node, setting) in [(closed, false), (open, true)]) {
        await tester.pumpMono(page(node));
        expect(node.canRequestFocus, setting);
        await tester.pumpMono(page(node, on: false));
        expect(node.canRequestFocus, isFalse, reason: 'A disabled field takes no focus');
        await tester.pumpMono(page(node));
        expect(node.canRequestFocus, setting);
        await tester.pumpMono(page(node, on: false));
      }
      expect(closed.canRequestFocus, isFalse);
      await tester.pumpMono(const SizedBox());
      expect(open.canRequestFocus, isTrue, reason: 'The app can use its node at a different place');
    });

    testWidgets('the button of a password shows its focus ring for a key', (tester) async {
      await tester.pumpMono(const MonoTextField(label: 'Password', type: MonoTextFieldType.password));
      bool ring() => tester
          .widget<FocusRing>(find.ancestor(of: find.byType(MonoIcon), matching: find.byType(FocusRing)).first)
          .show;
      await tester.tab();
      expect(ring(), isFalse, reason: 'The text has the focus');
      await tester.tab();
      expect(ring(), isTrue);
    });

    testWidgets('the key for the field before goes there, and it does not send the form', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        form.around(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MonoTextField(label: 'A', textInputAction: TextInputAction.previous),
              MonoTextField(label: 'B', textInputAction: TextInputAction.previous),
            ],
          ),
        ),
      );
      bool focused(Finder field) => tester.widget<EditableText>(field).focusNode.hasFocus;
      await tester.showKeyboard(input.last);
      await tester.testTextInput.receiveAction(TextInputAction.previous);
      await tester.pumpAndSettle();
      expect(focused(input.first), isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.previous);
      await tester.pumpAndSettle();
      expect(focused(input.first) || focused(input.last), isFalse, reason: 'There is no field before the first one');
      expect(form.submits, 0);
    });
  });

  testWidgets('text-field/error-timing: on a phone, a correct word removes the error during its composition', (
    tester,
  ) async {
    final moments = await tester.pumpMono(
      MonoTextField(label: 'Name', validator: (value) => value.length < 3 ? 'Three letters' : null),
    );
    await type(tester, 'a');
    await blur(tester);
    expect(find.text('Three letters'), findsOneWidget);
    await tester.showKeyboard(input);
    compose(tester, 'anna', const TextRange(start: 0, end: 4));
    await tester.pumpAndSettle();
    expect(find.text('Three letters'), findsNothing);
    compose(tester, 'an', const TextRange(start: 0, end: 2));
    await tester.pumpAndSettle();
    expect(find.text('Three letters'), findsNothing, reason: 'No error comes at a key');
    expect(moments, [moment(MonoMoment.error, 'text-field')]);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  group('the box', () {
    /// The text shows fully: no line and no end is cut.
    void expectFull(WidgetTester tester, String text) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.height, greaterThanOrEqualTo(paragraph.getMaxIntrinsicHeight(paragraph.size.width)));
      final box = tester.getRect(find.byType(FieldBox)), place = tester.getRect(find.text(text));
      expect(box.contains(place.topLeft) && box.contains(place.bottomRight), isTrue);
    }

    testWidgets('text-field/prefix: a long prefix wraps, and the value has space', (tester) async {
      const prefix = 'https://shop.example.com/';
      for (final direction in TextDirection.values) {
        for (final size in [1.0, 2.0]) {
          await tester.pumpMono(
            const MonoTextField(label: 'Address of the shop', prefix: prefix, placeholder: 'name'),
            around: Around(size: Windows.narrow, textSize: size, direction: direction),
          );
          expect(tester.takeException(), isNull);
          expect(tester.getSize(input).width, greaterThan(70), reason: '$direction $size');
          expectFull(tester, prefix);
        }
      }
    });

    testWidgets('text-field/prefix: a short code stays in one line, also in a narrow column', (tester) async {
      await tester.pumpMono(
        const SizedBox(
          width: 130,
          child: MonoTextField(label: 'Price', prefix: 'EUR', initialValue: '12'),
        ),
        around: const Around(textSize: 2),
      );
      expectFull(tester, 'EUR');
      expect(tester.getSize(find.text('EUR')).height, lessThan(60), reason: 'One line');
      expect(tester.getSize(input).width, greaterThan(20));
    });

    testWidgets('text-field/multi-line: the grip shows more lines when there is a maximum', (tester) async {
      final text = List.generate(20, (i) => 'line $i').join('\n');
      for (final (size, hasOptions) in [(1.0, false), (2.0, false), (1.0, true)]) {
        if (hasOptions) tester.useTextOptions();
        await tester.pumpMono(
          MonoTextField.multiline(key: UniqueKey(), label: 'Text', maxLines: 4, initialValue: text),
          around: Around(density: MonoDensity.pointer, size: Windows.desktop, textSize: size),
        );
        final before = tester.getSize(input).height;
        final box = tester.getRect(find.byType(FieldBox));
        final grip = await tester.startGesture(box.bottomRight - const Offset(6, 6), kind: PointerDeviceKind.mouse);
        await grip.moveBy(const Offset(0, 50));
        await grip.moveBy(const Offset(0, 150));
        await tester.pump();
        final after = tester.getRect(find.byType(FieldBox));
        expect(after.height, moreOrLessEquals(box.height + 200, epsilon: 1), reason: 'The box follows the mouse');
        // The free space below the last line is less than one line.
        expect(tester.getSize(input).height, greaterThan(before + 200 - before / 4), reason: '$size, $hasOptions');
        await grip.moveBy(const Offset(0, -300));
        await grip.up();
        await tester.pump();
        expect(tester.getSize(input).height, before, reason: 'The maximum of the app stays');
      }
    });

    testWidgets('text-field/multi-line: the grip counts the lines with the text options of the user', (tester) async {
      tester.useTextOptions();
      await tester.pumpMono(
        MonoTextField.multiline(label: 'Text', maxLines: 4, initialValue: List.filled(20, 'line').join('\n')),
        around: const Around(density: MonoDensity.pointer, size: Windows.desktop),
      );
      final box = tester.getRect(find.byType(FieldBox));
      final line = tester.getSize(input).height / 4;
      final grip = await tester.startGesture(box.bottomRight - const Offset(6, 6), kind: PointerDeviceKind.mouse);
      await grip.moveBy(const Offset(0, 50));
      await grip.moveBy(Offset(0, 3 * line - 40));
      await grip.up();
      await tester.pump();
      expect(tester.getSize(find.byType(FieldBox)).height, moreOrLessEquals(box.height + 3 * line + 10, epsilon: 1));
      expect(tester.getSize(input).height, moreOrLessEquals(7 * line, epsilon: 1));
    });

    test('a password with more lines tells the developer the cause', () {
      for (final type in [MonoTextFieldType.password, MonoTextFieldType.newPassword]) {
        expect(
          () => MonoTextField.multiline(label: 'Text', type: type),
          throwsA(isAssertionError.having((error) => '${error.message}', 'message', contains('one line'))),
        );
      }
    });

    testWidgets('a press below an empty field with the focus goes to the control there', (tester) async {
      var presses = 0;
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MonoTextField(label: 'A'),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => presses++,
              child: const SizedBox(height: 60),
            ),
          ],
        ),
      );
      await tester.tap(input);
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(tester.getRect(input).left + 2, tester.getRect(find.byType(FieldBox)).bottom + 6));
      await tester.pumpAndSettle();
      expect(presses, 1);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  });

  testWidgets('on an iPhone, the dot at the start of a text is above it, in the two directions', (tester) async {
    final handles = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && '${widget.painter.runtimeType}' == '_HandlePainter',
    );
    for (final (direction, value) in [(TextDirection.ltr, 'one'), (TextDirection.rtl, '\u0643\u062a\u0627\u0628')]) {
      await tester.pumpMono(
        MonoTextField(key: ValueKey(direction), label: 'Name', initialValue: value),
        around: Around(direction: direction),
      );
      final field = tester.getRect(input);
      final first = direction == TextDirection.ltr ? field.centerLeft : field.centerRight;
      await tester.longPressAt(Offset.lerp(first, field.center, 0.08)!);
      await tester.pumpAndSettle();
      expect(handles, findsNWidgets(2), reason: '$direction');
      final places = [for (var i = 0; i < 2; i++) tester.getRect(handles.at(i))]
        ..sort((a, b) => a.top.compareTo(b.top));
      final [start, end] = places;
      expect(start.top, lessThan(end.top - 5));
      final isLtr = direction == TextDirection.ltr;
      expect(isLtr ? start.center.dx < end.center.dx : start.center.dx > end.center.dx, isTrue, reason: '$direction');
      await tester.pumpMono(const SizedBox());
      await tester.pumpAndSettle();
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  group('a screen reader', () {
    testWidgets('text-field/optional text-field/role: it reads the word optional after the label', (tester) async {
      for (final (field, name) in [
        (const MonoTextField(label: 'Nickname', optional: true), 'Nickname (optional)'),
        (const MonoTextField(label: 'Nickname', optional: true, optionalLabel: 'if you want'), 'Nickname if you want'),
        (const MonoTextField.multiline(label: 'Note', optional: true), 'Note (optional)'),
        (const MonoMoneyField(label: 'Tip', currency: 'EUR', locale: _irish, optional: true), 'Tip (optional)'),
      ]) {
        await tester.pumpMono(field);
        expect(tester.spoken().join('|'), contains(name));
      }
      await tester.pumpMono(const MonoTextField(label: 'Nickname'));
      expect(tester.spoken().join(), isNot(contains('optional')));
    });

    testWidgets('a label that comes late from a server gives no error', (tester) async {
      final late = ['', 'Name'];
      for (final label in late) {
        await tester.pumpMono(MonoTextField(label: label));
        expect(tester.takeException(), isNull);
      }
      expect(tester.spoken().join(), contains('Name'));
    });

    testWidgets('text-field/money-minus: a copy or a cut with its action has a hyphen', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(
        const MonoMoneyField(label: 'Refund', currency: 'EUR', locale: _irish, initialValue: -2550),
      );
      await tester.showKeyboard(input);
      final controller = tester.widget<EditableText>(input).controller;
      Future<void> act(TextSelection selection, SemanticsAction action) async {
        controller.selection = selection;
        await tester.pumpAndSettle();
        final node = tester.nodeOf(input);
        tester.semantics.performAction(find.semantics.byPredicate((other) => other.id == node.id), action);
        await tester.pumpAndSettle();
      }

      final all = TextSelection(baseOffset: 0, extentOffset: controller.text.length);
      await act(all, SemanticsAction.copy);
      expect(copied, '-25.50');
      expect(text(tester), '\u221225.50');
      await act(const TextSelection(baseOffset: 1, extentOffset: 3), SemanticsAction.copy);
      expect(copied, '25', reason: 'A part with no sign is the selection itself');
      await act(all, SemanticsAction.cut);
      expect(copied, '-25.50');
      expect(text(tester), '');
    });
  });
}
