import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/tooltip/tooltip.dart';
import 'package:monorithm_ui/src/components/chip/chip_set.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/name_tip.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/chip/chip.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icon_data.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  Finder chip([String label = 'On sale']) =>
      find.byWidgetPredicate((widget) => widget is MonoChip && widget.label == label);
  Finder control([String label = 'On sale']) => find.descendant(of: chip(label), matching: find.byType(Pressable));
  Finder box([String label = 'On sale']) => find.descendant(of: chip(label), matching: find.byType(FocusRing));
  BoxDecoration look(WidgetTester tester, [String label = 'On sale']) =>
      tester
              .widget<DecoratedBox>(find.descendant(of: chip(label), matching: find.byType(DecoratedBox)).first)
              .decoration
          as BoxDecoration;
  TextStyle style(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
  Finder icon(MonoIconData data) => find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == data);
  Color? visible(Color? color) => color == null || color.a == 0 ? null : color;

  MonoChip onSale({bool? pressed, bool enabled = true, ValueChanged<bool>? onChanged}) => MonoChip(
    label: 'On sale',
    pressed: pressed,
    enabled: enabled,
    disabledReason: 'No item has this filter',
    onChanged: onChanged,
  );

  group('a filter', () {
    testWidgets('chip/role chip/name: a screen reader gets a button with the label and the state', (tester) async {
      await tester.pumpMono(onSale(pressed: false));
      expect(
        tester.getSemantics(control()),
        isSemantics(label: 'On sale', isButton: true, isSelected: false, hasToggledState: false, isEnabled: true),
      );
      final off = tester.semanticsOf(chip()).value;
      await tester.pumpMono(onSale(pressed: true));
      expect(tester.getSemantics(control()), isSemantics(label: 'On sale', isSelected: true));
      expect(tester.semanticsOf(chip()).value, isNot(off));
      expect(find.text('On sale'), findsOne);
    });

    testWidgets('chip/keyboard: Tab goes to the chip, and Enter and Space change it', (tester) async {
      final values = <bool>[];
      await tester.pumpMono(onSale(onChanged: values.add));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(values, [true, false]);
    });

    testWidgets('chip/density chip/shape chip/target chip/icon: the sizes of each density', (tester) async {
      for (final (density, height, text, side) in [
        (MonoDensity.pointer, 32.0, 13.0, 16.0),
        (MonoDensity.touch, 44.0, 14.0, 20.0),
      ]) {
        await tester.pumpMono(onSale(pressed: true), around: Around(density: density));
        final shape = tester.getRect(box());
        final label = tester.getRect(find.text('On sale'));
        final check = tester.getRect(icon(MonoIcons.check));
        expect(shape.height, height);
        expect(style(tester, 'On sale').fontSize, text);
        expect(check.size, Size.square(side));
        expect(check.left - shape.left, 13, reason: '12 px and the border');
        expect(shape.right - label.right, closeTo(13, 0.01));
        expect(label.left - check.right, 6);
        expect(tester.widget<MonoIcon>(icon(MonoIcons.check)).color, tester.monoAt(chip()).color.accentText);
        expect(look(tester).borderRadius, BorderRadius.circular(tester.monoAt(chip()).radius.full));
        await tester.pumpMono(
          const MonoChip(label: 'A'),
          around: Around(density: density),
        );
        final target = density == MonoDensity.touch ? 44.0 : 24.0;
        expect(tester.getSize(chip('A')).width, greaterThanOrEqualTo(target));
      }
    });

    testWidgets('chip/long-label: a long label goes to a second line and is never cut', (tester) async {
      const label = 'Products that this shop sells in the summer';
      await tester.pumpMono(
        const SizedBox(
          width: 180,
          child: Center(child: MonoChip(label: label)),
        ),
      );
      expect(tester.getSize(box(label)).width, lessThanOrEqualTo(180));
      expect(tester.getSize(box(label)).height, 46, reason: 'Two lines, 2 px of space, and the border');
      expect(tester.renderObject<RenderParagraph>(find.text(label)).didExceedMaxLines, isFalse);
      // Next to a long text, the chip keeps its longest word.
      await tester.pumpMono(
        const SizedBox(
          width: 320,
          child: Row(
            children: [
              MonoChip(label: 'Electronics'),
              Expanded(child: Text('A long text that needs much more space than the row has at its end')),
            ],
          ),
        ),
      );
      expect(tester.renderObject<RenderParagraph>(find.text('Electronics')).size.height, lessThan(30));
    });

    testWidgets('chip/off-sign chip/on-sign chip/on-border: the look of the two states', (tester) async {
      for (final brightness in Brightness.values) {
        final mono = MonoTokens(brightness: brightness, density: MonoDensity.touch);
        final around = Around(brightness: brightness);
        await tester.pumpMono(onSale(pressed: false), around: around);
        expect(visible(look(tester).color), isNull);
        expect((look(tester).border! as Border).top.color, mono.color.line);
        expect(style(tester, 'On sale').color, mono.color.fg2);
        expect(icon(MonoIcons.check), findsNothing);
        await tester.pumpMono(onSale(pressed: true), around: around);
        expect(look(tester).color, mono.color.accentSoft);
        expect(visible((look(tester).border! as Border).top.color), isNull);
        expect((look(tester).border! as Border).top.width, 1);
        expect(style(tester, 'On sale').color, mono.color.accentText);
        expect(style(tester, 'On sale').fontWeight, mono.fontWeight.strong);
        expect(icon(MonoIcons.check), findsOne);
      }
    });

    testWidgets('chip/hover: only a mouse shows it, and a chip that is on keeps its colors', (tester) async {
      await tester.pumpMono(onSale(pressed: false));
      final color = tester.monoAt(chip()).color;
      final finger = await tester.startGesture(tester.getCenter(chip()));
      await tester.pumpAndSettle();
      expect(visible(look(tester).color), isNull, reason: 'A finger shows only the scale');
      await finger.up();
      await tester.pumpAndSettle();
      await tester.hover(chip());
      await tester.pumpAndSettle();
      expect(look(tester).color, color.hover);
      expect(style(tester, 'On sale').color, color.fg);
      await tester.pumpMono(onSale(pressed: true));
      expect(look(tester).color, color.accentSoft);
    });

    testWidgets('chip/press: the chip gets smaller in 100 ms', (tester) async {
      await tester.pumpMono(onSale());
      final width = tester.getRect(box()).width;
      final finger = await tester.startGesture(tester.getCenter(chip()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(box()).width, closeTo(width * 0.97, 0.01));
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('chip/focus: the round ring shows for the keyboard and not for a press', (tester) async {
      await tester.pumpMono(onSale());
      FocusRing ring() => tester.widget<FocusRing>(box());
      await tester.click(chip());
      await tester.pumpAndSettle();
      expect(ring().show, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(ring().show, isTrue);
      expect(ring().radius, tester.monoAt(chip()).radius.full);
    });

    testWidgets('chip/disabled: it has the opacity and the cause, keeps the focus, and does not change', (
      tester,
    ) async {
      final values = <bool>[];
      final moments = await tester.pumpMono(onSale(enabled: false, onChanged: values.add));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, tester.monoAt(chip()).opacity.disabled);
      await tester.tab();
      expect(
        tester.getSemantics(control()),
        isSemantics(label: 'On sale', hint: 'No item has this filter', isEnabled: false, isFocused: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(chip());
      await tester.pumpAndSettle();
      expect(values, isEmpty);
      expect(moments, isEmpty);
      expect(icon(MonoIcons.check), findsNothing);
    });

    testWidgets('chip/motion: the colors change in 150 ms, and with reduced motion at once with no scale', (
      tester,
    ) async {
      await tester.pumpMono(onSale(pressed: false));
      await tester.pumpMono(onSale(pressed: true), settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      final accent = tester.monoAt(chip()).color.accentSoft;
      expect(look(tester).color, isNot(accent));
      await tester.pump(const Duration(milliseconds: 80));
      expect(look(tester).color, accent);
      const around = Around(reducedMotion: true);
      await tester.pumpMono(onSale(pressed: false), around: around);
      await tester.pumpMono(onSale(pressed: true), around: around, settle: false);
      await tester.pump();
      expect(look(tester).color, accent);
      await expectNoMovement(tester, box(), change: () => tester.startGesture(tester.getCenter(chip())));
    });

    fingerAndMouse('chip/moment: a change emits select with on or off at the release', (tester, press) async {
      final moments = await tester.pumpMono(onSale());
      await press(chip());
      await press(chip());
      await tester.pumpAndSettle();
      expect(moments, [
        moment(MonoMoment.select, 'chip', variant: 'on'),
        moment(MonoMoment.select, 'chip', variant: 'off'),
      ]);
    });

    testWidgets('the app can keep the state', (tester) async {
      await tester.pumpMono(onSale(pressed: false));
      await tester.tap(chip());
      await tester.pumpAndSettle();
      expect(icon(MonoIcons.check), findsNothing, reason: 'The app did not take the new state');
    });
  });

  group('a menu chip', () {
    testWidgets('chip/menu-role chip/menu-value: the state of the menu, and the value in the label', (tester) async {
      await tester.pumpMono(MonoChip.menu(label: 'Size', onPressed: () {}));
      expect(tester.getSemantics(control('Size')), isSemantics(label: 'Size', isButton: true, isExpanded: false));
      expect(icon(MonoIcons.chevron), findsOne);
      final closed = tester.semanticsOf(chip('Size')).value;
      expect(visible(look(tester, 'Size').color), isNull);
      await tester.pumpMono(MonoChip.menu(label: 'Size', value: 'Medium', expanded: true, onPressed: () {}));
      expect(
        tester.getSemantics(control('Size')),
        isSemantics(label: 'Size: Medium', isExpanded: true, isSelected: true),
      );
      expect(tester.semanticsOf(chip('Size')).value, isNot(closed), reason: 'iOS does not read the expanded state');
      expect(look(tester, 'Size').color, tester.monoAt(chip('Size')).color.accentSoft);
      expect(icon(MonoIcons.check), findsNothing);
      expect(icon(MonoIcons.chevron), findsOne);
    });

    testWidgets('chip/menu-moment: it emits no moment', (tester) async {
      var presses = 0;
      final moments = await tester.pumpMono(MonoChip.menu(label: 'Size', onPressed: () => presses++));
      await tester.tap(chip('Size'));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(moments, isEmpty);
    });

    testWidgets('chip/direction chip/chevron-direction: the parts mirror, and a value with a number keeps its order', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final isLtr = direction == TextDirection.ltr;
        await tester.pumpMono(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MonoChip(label: '30 cm', initialPressed: true),
              MonoChip.menu(label: 'Size', onPressed: () {}),
            ],
          ),
          around: Around(direction: direction),
        );
        expect(tester.getCenter(icon(MonoIcons.check)).dx < tester.getCenter(find.text('30 cm')).dx, isLtr);
        expect(tester.getCenter(icon(MonoIcons.chevron)).dx > tester.getCenter(find.text('Size')).dx, isLtr);
        final text = tester.renderObject<RenderParagraph>(find.text('30 cm'));
        double place(int offset) => text.getOffsetForCaret(TextPosition(offset: offset), Rect.zero).dx;
        expect(place(0), lessThan(place(4)), reason: 'The number is at the left of its unit');
      }
      expect(MonoIcons.chevron.mirror, isFalse);
    });
  });

  group('an input chip', () {
    Finder remove(String label) => find.descendant(of: chip(label), matching: find.byType(NameTip));
    bool hasFocus(WidgetTester tester, String label) =>
        tester.semanticsOf(remove(label)).flagsCollection.isFocused.toBoolOrNull() ?? false;

    testWidgets('chip/input-role: a text, and a button with the name of the value', (tester) async {
      await tester.pumpMono(MonoChip.input(label: 'Blue', onRemove: () {}));
      expect(tester.spoken().first, 'Blue');
      expect(
        tester.getSemantics(remove('Blue')),
        isSemantics(label: 'Remove Blue', isButton: true, hasSelectedState: false),
      );
      await tester.pumpMono(MonoChip.input(label: 'Blue', removeLabel: 'Take Blue away', onRemove: () {}));
      expect(tester.semanticsOf(remove('Blue')).label, 'Take Blue away');
    });

    testWidgets('chip/input-look chip/input-remove: the sizes and the colors of each density', (tester) async {
      for (final (density, height, side) in [(MonoDensity.pointer, 24.0, 20.0), (MonoDensity.touch, 30.0, 25.0)]) {
        await tester.pumpMono(
          MonoChip.input(label: 'Blue', onRemove: () {}),
          around: Around(density: density),
        );
        final mono = tester.monoAt(chip('Blue'));
        final shape = find.descendant(of: chip('Blue'), matching: find.byType(DecoratedBox)).first;
        expect(tester.getSize(shape).height, height);
        expect(look(tester, 'Blue').color, mono.color.selected);
        expect(look(tester, 'Blue').border, isNull);
        expect(look(tester, 'Blue').borderRadius, BorderRadius.circular(mono.radius.sm));
        expect(style(tester, 'Blue').color, mono.color.fgStrong);
        expect(tester.getSize(box('Blue')), Size.square(side));
        expect(tester.getRect(shape).right - tester.getRect(box('Blue')).right, 2);
        expect(tester.getRect(box('Blue')).left - tester.getRect(find.text('Blue')).right, closeTo(2, 0.01));
      }
    });

    testWidgets('chip/input-look: a long label goes to a second line, also in right-to-left', (tester) async {
      const label = 'A color with a long name that goes to a second line';
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          SizedBox(
            width: 200,
            child: Align(
              child: MonoChip.input(label: label, onRemove: () {}),
            ),
          ),
          around: Around(direction: direction),
        );
        final shape = tester.getRect(find.descendant(of: chip(label), matching: find.byType(DecoratedBox)).first);
        expect(shape.width, lessThanOrEqualTo(200));
        expect(shape.height, greaterThan(50));
        expect(tester.getCenter(box(label)).dx > shape.center.dx, direction == TextDirection.ltr);
        expect(tester.renderObject<RenderParagraph>(find.text(label)).didExceedMaxLines, isFalse);
      }
    });

    testWidgets('chip/input-target: only the button is a target, and it stays in the width of the chip', (
      tester,
    ) async {
      for (final (density, side) in [(MonoDensity.pointer, 24.0), (MonoDensity.touch, 44.0)]) {
        var removes = 0;
        await tester.pumpMono(
          MonoChip.input(label: 'A long value', onRemove: () => removes++),
          around: Around(density: density),
        );
        final shape = tester.getRect(
          find.descendant(of: chip('A long value'), matching: find.byType(DecoratedBox)).first,
        );
        expect(tester.getSize(chip('A long value')).width, shape.width, reason: 'The target does not make it wider');
        expect(tester.getSize(remove('A long value')), Size.square(side));
        await tester.tapAt(shape.centerRight - const Offset(1, 0));
        await tester.tapAt(shape.centerRight - Offset(side - 1, 0));
        await tester.pump();
        expect(removes, 2);
        await tester.tapAt(shape.centerLeft + const Offset(10, 0));
        await tester.pump();
        expect(removes, 2, reason: 'The label is not a target');
      }
    });

    testWidgets('chip/input-keyboard: four keys remove the value, and a held key removes one value', (tester) async {
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.delete,
        LogicalKeyboardKey.backspace,
      ]) {
        final removed = <String>[];
        await tester.pumpMono(_Colors(key: UniqueKey(), onRemove: removed.add));
        await tester.tab();
        expect(hasFocus(tester, 'Blue'), isTrue);
        await tester.sendKeyDownEvent(key);
        for (var i = 0; i < 3; i++) {
          await tester.sendKeyRepeatEvent(key);
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.sendKeyUpEvent(key);
        await tester.pumpAndSettle();
        expect(removed, ['Blue'], reason: key.debugName);
        expect(hasFocus(tester, 'Green'), isTrue);
      }
    });

    testWidgets('chip/input-focus: after a key the next chip, then the previous one, then the set', (tester) async {
      await tester.pumpMono(const _Colors());
      await tester.tab(times: 2);
      expect(hasFocus(tester, 'Green'), isTrue);
      for (final next in ['Red', 'Blue']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(hasFocus(tester, next), isTrue);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      expect(_focusedLabel(), 'Colors');
    });

    testWidgets('chip/input-focus: after a press the set, thus Space removes nothing more', (tester) async {
      final removed = <String>[];
      await tester.pumpMono(_Colors(onRemove: removed.add));
      await tester.tap(remove('Green'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(_focusedLabel(), 'Colors');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(removed, ['Green']);
    });

    testWidgets('chip/input-disabled: the user cannot remove it, and its button tells why', (tester) async {
      var removes = 0;
      final moments = await tester.pumpMono(
        MonoChip.input(
          label: 'White',
          enabled: false,
          disabledReason: 'The list always has this color',
          onRemove: () => removes++,
        ),
      );
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, tester.monoAt(chip('White')).opacity.disabled);
      await tester.tab();
      expect(
        tester.getSemantics(remove('White')),
        isSemantics(hint: 'The list always has this color', isEnabled: false, isFocused: true),
      );
      expect(tester.widget<NameTip>(remove('White')).text, 'The list always has this color');
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tap(remove('White'));
      expect(removes, 0);
      expect(moments, isEmpty);
    });

    fingerAndMouse('chip/input-moment: a removal emits select with off', (tester, press) async {
      final moments = await tester.pumpMono(MonoChip.input(label: 'Blue', onRemove: () {}));
      await press(remove('Blue'));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      expect(moments, List.filled(2, moment(MonoMoment.select, 'chip', variant: 'off')));
    });
  });

  group('a set', () {
    testWidgets('chip/gap: 8 px between the chips, and 44 px from row to row of input chips', (tester) async {
      await tester.pumpMono(
        const MonoChipGroup(
          label: 'Filters',
          children: [
            MonoChip(label: 'New'),
            MonoChip(label: 'On sale'),
          ],
        ),
      );
      expect(tester.getRect(box()).left - tester.getRect(box('New')).right, 8);
      await tester.pumpMono(
        SizedBox(
          width: 100,
          child: MonoChipGroup(
            label: 'Colors',
            children: [
              MonoChip.input(label: 'Blue', onRemove: () {}),
              MonoChip.input(label: 'Green', onRemove: () {}),
            ],
          ),
        ),
      );
      Rect shape(String label) =>
          tester.getRect(find.descendant(of: chip(label), matching: find.byType(DecoratedBox)).first);
      expect(shape('Green').top - shape('Blue').bottom, 14);
    });

    testWidgets('chip/clear chip/set-focus: Clear filters turns the filters off with no moment of a chip', (
      tester,
    ) async {
      var clears = 0;
      Widget page({required bool action}) => MonoChipGroup(
        label: 'Filters',
        clearLabel: action ? 'Clear filters' : null,
        onClear: action ? () => clears++ : null,
        children: const [
          MonoChip(label: 'On sale', initialPressed: true),
          MonoChip(label: 'New', initialPressed: true),
        ],
      );
      final moments = await tester.pumpMono(page(action: true));
      expect(tester.semantics.find(find.byType(MonoChipGroup)).label, 'Filters');
      expect(icon(MonoIcons.check), findsNWidgets(2));
      await tester.tab(times: 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(clears, 1);
      expect(icon(MonoIcons.check), findsNothing);
      expect(moments, [moment(MonoMoment.press, 'button')]);
      await tester.pumpMono(page(action: false), moments: moments);
      expect(_focusedLabel(), 'Filters', reason: 'The action with the focus went away');
    });

    testWidgets('chip/set-focus: when the set goes away too, a key goes to the next control', (tester) async {
      Widget page({required bool filters}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (filters)
            const MonoChipGroup(
              label: 'Filters',
              children: [MonoChip(label: 'On sale')],
            ),
          MonoButton(onPressed: () {}, child: const Text('Next')),
        ],
      );
      await tester.pumpMono(page(filters: true));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpMono(page(filters: false));
      await tester.pump();
      expect(tester.semanticsOf(find.byType(MonoButton)).flagsCollection.isFocused.toBoolOrNull(), isTrue);
    });
  });

  removalTests(
    'chip',
    build: (items, onRemove) => MonoChipGroup(
      label: 'Colors',
      children: [
        for (final item in items) MonoChip.input(key: ValueKey(item), label: item, onRemove: () => onRemove(item)),
      ],
    ),
    remove: (item) => find.descendant(of: chip(item), matching: find.byType(NameTip)),
    key: LogicalKeyboardKey.backspace,
  );

  testWidgets('chip/long-label: a chip keeps its own width in a place that stretches it', (tester) async {
    final chips = [
      const MonoChip(label: 'On sale'),
      MonoChip.menu(label: 'Size', onPressed: () {}),
      MonoChip.input(label: 'Blue', onRemove: () {}),
    ];
    for (final direction in TextDirection.values) {
      final around = Around(direction: direction);
      for (final chip in chips) {
        await tester.pumpMono(Center(child: chip), around: around);
        final look = find.descendant(of: find.byType(MonoChip), matching: find.byType(DecoratedBox)).first;
        final own = tester.getSize(look);
        for (final place in [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [chip]),
          Row(children: [Expanded(child: chip)]),
          SizedBox(width: 300, height: 120, child: chip),
        ]) {
          await tester.pumpMono(SizedBox(width: 300, child: place), around: around);
          expect(tester.getSize(look), own);
          final box = tester.getRect(find.byType(MonoChip));
          final rect = tester.getRect(look);
          expect(box.width, 300);
          expect(direction == TextDirection.ltr ? rect.left - box.left : box.right - rect.right, moreOrLessEquals(0));
        }
      }
    }
  });

  testWidgets('chip/target: the free space next to a chip is not a target', (tester) async {
    var changes = 0;
    await tester.pumpMono(
      SizedBox(
        width: 300,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [MonoChip(label: 'On sale', onChanged: (_) => changes++)],
        ),
      ),
    );
    final box = tester.getRect(find.byType(MonoChip));
    await tester.tapAt(box.centerRight - const Offset(20, 0));
    expect(changes, 0);
    await tester.tapAt(box.centerLeft + const Offset(20, 0));
    expect(changes, 1);
  });

  testWidgets('chip/trigger: a disabled chip gets the hover and the focus of a trigger', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(MonoChip(label: 'On sale', enabled: false, focusNode: node));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect(tester.semanticsOf(chip()).flagsCollection.isFocused.toBoolOrNull(), isTrue);
  });

  testWidgets('a filter shows its count after the label, in the color of the label when it is on', (tester) async {
    for (final isOn in [false, true]) {
      await tester.pumpMono(MonoChip(label: 'Paid', count: 26, pressed: isOn, onChanged: (_) {}));
      final color = tester.monoAt(find.byType(MonoChip)).color;
      Color? of(String text) => tester.widget<Text>(find.text(text)).style?.color;
      expect(of('26'), isOn ? color.accentText : color.fgMuted);
      expect(tester.getTopLeft(find.text('26')).dx, greaterThan(tester.getTopRight(find.text('Paid')).dx));
      expect(tester.semanticsOf(find.byType(MonoChip)).label, 'Paid, 26');
    }
  });

  testWidgets('the count is one space of the text after the label, and an icon keeps its larger gap', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        Directionality(
          textDirection: direction,
          child: MonoChip(label: 'Paid', count: 26, pressed: true, onChanged: (_) {}),
        ),
      );
      double gap(Finder first, Finder second) {
        final (a, b) = (tester.getRect(first), tester.getRect(second));
        return direction == TextDirection.ltr ? b.left - a.right : a.left - b.right;
      }

      expect(gap(find.text('Paid'), find.text('26')), 4, reason: '$direction');
      expect(gap(find.byType(MonoIcon), find.text('Paid')), 6, reason: '$direction');
    }
  });

  testWidgets('the count of a filter has the format of the language', (tester) async {
    for (final (locale, text) in [(const Locale('en'), '1,240'), (const Locale('de'), '1.240')]) {
      await tester.pumpMono(
        MonoChip(label: 'Paid', count: 1240, onChanged: (_) {}),
        around: Around(locale: locale),
      );
      expect(find.text(text), findsOne);
      expect(tester.semanticsOf(find.byType(MonoChip)).label, 'Paid, $text');
    }
  });

  testWidgets('chip/input-target: the target of a very short label is as wide as a finger needs', (tester) async {
    for (final label in ['I', '1', '']) {
      await tester.pumpMono(MonoChip.input(label: label, removeLabel: 'Remove', onRemove: () {}));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(Pressable)), const Size.square(44), reason: '"$label"');
      expect(tester.getSize(find.byType(MonoChip)).width, 44);
    }
  });

  testWidgets('chip/clear chip/disabled: Clear filters does not change a disabled chip', (tester) async {
    await tester.pumpMono(
      const MonoChipGroup(
        label: 'Filters',
        clearLabel: 'Clear',
        children: [
          MonoChip(label: 'On sale', initialPressed: true, enabled: false),
          MonoChip(label: 'New', initialPressed: true),
        ],
      ),
    );
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(find.byType(MonoChip).first).flagsCollection.isSelected, Tristate.isTrue);
    expect(tester.semanticsOf(find.byType(MonoChip).last).flagsCollection.isSelected, Tristate.isFalse);
  });

  testWidgets('chip/gap: input chips in a different widget have the same gap between the lines', (tester) async {
    final moved = GlobalKey();
    Future<double> gap({required bool wraps, bool input = true}) async {
      final chips = [
        for (final label in ['Dark green', 'Dark blue'])
          input ? MonoChip.input(label: label, onRemove: () {}) : MonoChip(label: label),
      ];
      await tester.pumpMono(
        SizedBox(
          width: 120,
          child: MonoChipGroup(
            label: 'Tags',
            children: [for (final chip in chips) wraps ? MonoTooltip(label: 'A color', child: chip) : chip],
          ),
        ),
        settle: false,
      );
      // The first frame has the correct gap.
      return tester.getTopLeft(find.byType(MonoChip).last).dy - tester.getBottomLeft(find.byType(MonoChip).first).dy;
    }

    final plain = await gap(wraps: false);
    expect(await gap(wraps: true), plain);
    expect(await gap(wraps: true, input: false), 8);
    expect(await gap(wraps: true), plain);

    // A chip that moves to a different set takes its gap with it.
    Widget sets({required bool first}) => Column(
      children: [
        for (final isHere in [first, !first])
          MonoChipGroup(
            label: 'Tags',
            children: [
              if (isHere) MonoChip.input(key: moved, label: 'Blue', onRemove: () {}) else const MonoChip(label: 'A'),
            ],
          ),
      ],
    );
    List<double> gaps() => [
      for (final element in find.byType(ChipLines).evaluate()) (element.renderObject! as RenderChipLines).runSpacing,
    ];
    await tester.pumpMono(sets(first: true));
    expect(gaps(), [plain, 8]);
    await tester.pumpMono(sets(first: false));
    expect(gaps(), [8, plain]);
  });

  for (final (id, input) in [('chip/set-focus', false), ('chip/input-focus', true)]) {
    testWidgets('$id: in a lazy list, a scroll after a key does not bring the list back to a chip', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView.builder(
          controller: scroll,
          itemCount: 200,
          itemExtent: 60,
          itemBuilder: (context, index) => Align(
            alignment: Alignment.centerLeft,
            child: input ? MonoChip.input(label: 'Tag $index', onRemove: () {}) : MonoChip(label: 'Filter $index'),
          ),
        ),
        alignment: null,
        around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
      );
      await tester.tab();
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(const Offset(600, 400));
      for (var i = 0; i < 13; i++) {
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
        await tester.pumpAndSettle();
      }
      expect(scroll.offset, 1300);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(scroll.offset, 1300 + 0.8 * Windows.desktop.height);
    });
  }

  testWidgets('chip/no-direct-feedback: the chip calls no service of the platform', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(onSale());
    calls.clear();
    await tester.tap(chip());
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  // n/a chip/menu: the chip only calls onPressed and shows the state. The tests of the menu examine a chip as its trigger.
  // n/a chip/forced-colors: Flutter has no forced colors.
  // n/a chip/tv: the package has no TV app.
  // n/a chip/tv-keys: the package has no TV app.
  // n/a chip/xr: the package has no app for a headset.

  final samples = <String, WidgetBuilder>{
    'filters': (_) => const MonoChipGroup(
      label: 'Filters',
      clearLabel: 'Clear all the filters of this list',
      children: [
        MonoChip(label: 'Products that are on sale at this time', initialPressed: true),
        MonoChip(label: 'In stock'),
        MonoChip(label: 'Archived', enabled: false),
      ],
    ),
    'menu': (_) => MonoChip.menu(label: 'Size of the product', value: 'Medium for adults', onPressed: () {}),
    'input': (_) => MonoChipGroup(
      label: 'Colors',
      children: [
        MonoChip.input(label: 'Blue', onRemove: () {}),
        MonoChip.input(label: 'A color with a long name that goes to a second line', onRemove: () {}),
      ],
    ),
  };
  sizeTests('chip', samples);
  targetTests('chip', samples);
  contrastTests('chip', samples);
}

/// The name of the nearest part with semantics around the focus.
String? _focusedLabel() {
  String? label;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Semantics) label = widget.properties.label;
    return label == null;
  });
  return label;
}

class _Colors extends StatefulWidget {
  const _Colors({super.key, this.onRemove});

  final ValueChanged<String>? onRemove;

  @override
  State<_Colors> createState() => _ColorsState();
}

class _ColorsState extends State<_Colors> {
  final List<String> _values = ['Blue', 'Green', 'Red'];

  @override
  Widget build(BuildContext context) => MonoChipGroup(
    label: 'Colors',
    children: [
      for (final value in _values)
        MonoChip.input(
          key: ValueKey(value),
          label: value,
          onRemove: () {
            widget.onRemove?.call(value);
            setState(() => _values.remove(value));
          },
        ),
    ],
  );
}
