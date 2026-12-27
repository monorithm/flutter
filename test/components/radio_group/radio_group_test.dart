import 'dart:ui' show CheckedState, LocaleStringAttribute, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/choice_row.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';
import '../../common/letters.dart';

const _plans = [
  MonoRadioGroupOption(value: 'month', label: 'Monthly', description: 'Stop at any time', detail: '\u20ac12'),
  MonoRadioGroupOption(value: 'year', label: 'Yearly', description: 'Two months free', detail: '\u20ac120'),
  MonoRadioGroupOption(
    value: 'team',
    label: 'Team',
    description: 'For ten members',
    detail: '\u20ac400',
    enabled: false,
    disabledReason: 'Add two members first',
  ),
];
const _sizes = [
  MonoRadioGroupOption(value: 's', label: 'Small'),
  MonoRadioGroupOption(value: 'm', label: 'Medium'),
  MonoRadioGroupOption(value: 'l', label: 'Large'),
];
const _cards = MonoRadioGroupVariant.cards;

void main() {
  final group = find.byType(MonoRadioGroup<String>);
  Finder option(String label) => find.ancestor(of: find.text(label), matching: find.byType(Pressable));
  Finder ring(String label) => find.descendant(of: option(label), matching: find.byType(FocusRing)).last;
  Finder dot(String label) => find.descendant(
    of: find.descendant(of: ring(label), matching: find.byType(Transform)),
    matching: find.byType(DecoratedBox),
  );
  BoxDecoration look(WidgetTester tester, Finder of) =>
      tester.widget<DecoratedBox>(find.descendant(of: of, matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  Color edge(WidgetTester tester, Finder of) => (look(tester, of).border! as Border).top.color;
  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
      .fold(1, (all, widget) => all * widget.opacity);
  bool isSelected(WidgetTester tester, String label) =>
      tester.semanticsOf(option(label)).flagsCollection.isChecked == CheckedState.isTrue;
  List<String> selected(WidgetTester tester) => [
    for (final option in _sizes)
      if (isSelected(tester, option.label)) option.label,
  ];
  bool hasFocus(WidgetTester tester, String label) =>
      tester.semanticsOf(option(label)).flagsCollection.isFocused == Tristate.isTrue;
  SemanticsData groupNode(WidgetTester tester) => tester.semanticsOf(
    find.descendant(
      of: group,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.role == SemanticsRole.radioGroup,
      ),
    ),
  );
  final select = moment(MonoMoment.select, 'radio-group');

  testWidgets('radio-group/name: a hidden label takes no space, and it stays the name of the group', (tester) async {
    Future<double> heightWith({required bool labelHidden}) async {
      await tester.pumpMono(
        MonoRadioGroup(
          label: 'Delivery',
          labelHidden: labelHidden,
          optional: true,
          help: 'Two days or less',
          options: const [
            MonoRadioGroupOption(value: 'a', label: 'Home'),
            MonoRadioGroupOption(value: 'b', label: 'Shop'),
          ],
        ),
      );
      expect(find.text('Delivery'), labelHidden ? findsNothing : findsOneWidget);
      expect(find.text('(optional)'), labelHidden ? findsNothing : findsOneWidget);
      expect(find.text('Two days or less'), findsOneWidget);
      final node = tester.semanticsOf(
        find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.radioGroup),
      );
      expect((node.label, node.hint), ('Delivery (optional)', 'Two days or less'));
      return tester.getSize(find.byType(MonoRadioGroup<String>)).height;
    }

    final shown = await heightWith(labelHidden: false);
    final label = tester.getSize(find.text('Delivery')).height;
    expect(await heightWith(labelHidden: true), shown - label - 6);
  });

  testWidgets('radio-group/role radio-group/name: a screen reader gets the group, and a radio button for each option', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoRadioGroup(
        label: 'Plan',
        variant: _cards,
        options: _plans,
        initialValue: 'month',
        help: 'For the shop',
      ),
    );
    expect(groupNode(tester).role, SemanticsRole.radioGroup);
    expect(groupNode(tester).label, 'Plan');
    expect(groupNode(tester).hint, 'For the shop');
    for (final (label, value, hint, isOn) in [
      ('Monthly', '\u20ac12', 'Stop at any time', true),
      ('Yearly', '\u20ac120', 'Two months free', false),
    ]) {
      expect(
        tester.getSemantics(option(label)),
        isSemantics(
          label: label,
          value: value,
          hint: hint,
          hasCheckedState: true,
          isChecked: isOn,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          isButton: false,
        ),
      );
    }
    expect(tester.spoken(), hasLength(4), reason: 'One node for the group and one for each option');
  });

  testWidgets('radio-group/role: an option has the font, the direction, and the voice of its language', (tester) async {
    const arabic = '\u0627\u0644\u0639\u0631\u0628\u064a\u0629';
    for (final variant in MonoRadioGroupVariant.values) {
      await tester.pumpMono(
        MonoRadioGroup(
          label: 'Area',
          variant: variant,
          options: const [
            MonoRadioGroupOption(value: 'n', label: 'North'),
            MonoRadioGroupOption(value: 's', label: arabic, locale: Locale('ar')),
          ],
        ),
      );
      final text = tester.widget<Text>(find.text(arabic));
      expect((text.locale, text.textDirection), (const Locale('ar'), TextDirection.rtl));
      final name = tester.semanticsOf(option(arabic)).attributedLabel;
      final voice = name.attributes.single as LocaleStringAttribute;
      expect((name.string, voice.locale), (arabic, const Locale('ar')));
      expect(voice.range, const TextRange(start: 0, end: arabic.length));
      expect(tester.semanticsOf(option('North')).attributedLabel.attributes, isEmpty);
    }
  });

  testWidgets('radio-group/role: iOS also gets the selected flag', (tester) async {
    await tester.pumpMono(const MonoRadioGroup(label: 'Size', options: _sizes, initialValue: 's'));
    final isApple = {TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);
    expect(tester.semanticsOf(option('Small')).flagsCollection.isSelected, isApple ? Tristate.isTrue : Tristate.none);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));

  testWidgets(
    'radio-group/label radio-group/optional: the name looks like the label of a field, 6 px above the options',
    (tester) async {
      for (final variant in MonoRadioGroupVariant.values) {
        await tester.pumpMono(MonoRadioGroup(label: 'Color', optional: true, variant: variant, options: _sizes));
        final mono = tester.monoAt(group);
        final name = tester.renderObject<RenderParagraph>(find.text('Color')).text.style!;
        expect(name.fontSize, mono.fontSize.small);
        expect(name.fontWeight, mono.fontWeight.strong);
        expect(name.color, mono.color.fg2);
        final optional = tester.renderObject<RenderParagraph>(find.text('(optional)')).text.style!;
        expect(optional.color, mono.color.fgMuted);
        expect(optional.fontWeight, mono.fontWeight.regular);
        expect(tester.getRect(option('Small')).top - tester.getRect(find.text('Color')).bottom, 6);
        expect(groupNode(tester).label, 'Color (optional)');
      }
      await tester.pumpMono(
        const MonoRadioGroup(label: 'Color', optional: true, optionalLabel: 'facultatif', options: _sizes),
      );
      expect(find.text('facultatif'), findsOneWidget);
      await tester.pumpMono(const MonoRadioGroup(label: 'Color', options: _sizes));
      expect(find.text('(optional)'), findsNothing, reason: 'A necessary group has no mark');
    },
  );

  testWidgets('radio-group/keyboard: Tab goes to the selected option, and the arrow keys move the selection', (
    tester,
  ) async {
    final changes = <String?>[];
    final focus = <bool>[];
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final before = FocusNode(), after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            Focus(focusNode: before, child: const SizedBox(height: 10)),
            MonoRadioGroup(
              label: 'Size',
              options: [
                ..._sizes,
                const MonoRadioGroupOption(value: 'xl', label: 'Extra large', enabled: false),
              ],
              initialValue: 'm',
              onChanged: changes.add,
              onFocusChange: focus.add,
            ),
            Focus(focusNode: after, child: const SizedBox(height: 10)),
          ],
        ),
      ),
    );
    before.requestFocus();
    await tester.pump();
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue);
    for (final (key, label) in [
      (LogicalKeyboardKey.arrowDown, 'Large'),
      (LogicalKeyboardKey.arrowRight, 'Small'),
      (LogicalKeyboardKey.arrowUp, 'Large'),
      (LogicalKeyboardKey.arrowLeft, 'Medium'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(selected(tester), [label], reason: 'It goes past the option that is not available');
      expect(hasFocus(tester, label), isTrue);
    }
    expect(changes, ['l', 's', 'l', 'm']);
    expect(moments, List.filled(4, select));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(form.sends, 1);
    await tester.tab();
    expect(after.hasFocus, isTrue);
    expect(focus, [true, false], reason: 'A move in the group is not a change');
    await tester.tab(back: true);
    expect(hasFocus(tester, 'Medium'), isTrue);
  });

  testWidgets('radio-group/keyboard: with no selection, Tab goes to the first available option, and Space selects it', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoRadioGroup(
        label: 'Size',
        options: [
          MonoRadioGroupOption(value: 'xs', label: 'Extra small', enabled: false),
          ..._sizes,
        ],
      ),
    );
    await tester.tab();
    expect(hasFocus(tester, 'Small'), isTrue);
    expect(selected(tester), isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(selected(tester), ['Small']);
  });

  testWidgets('radio-group/keyboard: the app selects an option, and Tab goes to it', (tester) async {
    Widget sample(String? value) => MonoRadioGroup(label: 'Size', options: _sizes, value: value);
    final moments = await tester.pumpMono(sample('s'));
    await tester.pumpMono(sample('l'), moments: moments);
    expect(moments, isEmpty, reason: 'A change by the app has no moment');
    await tester.tab();
    expect(hasFocus(tester, 'Large'), isTrue);
    await tester.pumpMono(sample(null), moments: moments);
    expect(selected(tester), isEmpty);
  });

  fingerAndMouse('radio-group/target radio-group/moment: a press on each part of an option selects it one time', (
    tester,
    press,
  ) async {
    final changes = <String?>[];
    final moments = await tester.pumpMono(
      MonoRadioGroup(label: 'Plan', variant: _cards, options: _plans, onChanged: changes.add),
    );
    await press(find.text('Yearly'));
    await press(find.text('Stop at any time'));
    await press(find.text('\u20ac120'));
    await press(find.text('Yearly'));
    expect(changes, ['year', 'month', 'year']);
    expect(moments, [select, select, select], reason: 'A press on the selected option changes nothing');
  });

  testWidgets('radio-group/target: a row and a card are 44 px high or more for touch, and as wide as the group', (
    tester,
  ) async {
    for (final variant in MonoRadioGroupVariant.values) {
      for (final (density, height) in [(MonoDensity.touch, 44), (MonoDensity.pointer, 24)]) {
        await tester.pumpMono(
          MonoRadioGroup(label: 'Size', variant: variant, options: _sizes),
          around: Around(density: density),
        );
        final size = tester.getSize(option('Small'));
        expect(size.height, greaterThanOrEqualTo(height));
        expect(size.width, 390);
      }
    }
  });

  testWidgets('radio-group/focus: the keyboard shows the ring on the ring of a row, or on the full card', (
    tester,
  ) async {
    for (final variant in MonoRadioGroupVariant.values) {
      await tester.pumpMono(MonoRadioGroup(key: ValueKey(variant), label: 'Size', variant: variant, options: _sizes));
      List<Size> rings() => [
        for (final element in find.byType(FocusRing).evaluate())
          if ((element.widget as FocusRing).show) element.size!,
      ];
      await tester.click(option('Small'));
      await tester.pumpAndSettle();
      expect(rings(), isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(rings(), [variant == _cards ? tester.getSize(option('Medium')) : const Size.square(20)]);
    }
  });

  testWidgets('radio-group/selected-sign: the accent border, the dot, and the tint of a card', (tester) async {
    for (final variant in MonoRadioGroupVariant.values) {
      await tester.pumpMono(MonoRadioGroup(label: 'Size', variant: variant, options: _sizes, initialValue: 's'));
      final mono = tester.monoAt(group);
      expect(edge(tester, ring('Small')), mono.color.accent);
      expect(edge(tester, ring('Medium')), mono.color.fieldLine);
      expect(look(tester, ring('Small')).color, mono.color.surface);
      expect(tester.getSize(dot('Small')), const Size.square(7.5));
      expect(tester.getRect(dot('Medium')).size, Size.zero);
      expect((tester.widget<DecoratedBox>(dot('Small')).decoration as BoxDecoration).color, mono.color.accent);
      if (variant == _cards) {
        expect(edge(tester, option('Small')), mono.color.accent);
        expect(edge(tester, option('Medium')), mono.color.line);
        // radio-group/contrast: the tint is on the surface.
        expect(look(tester, option('Small')).color, Color.alphaBlend(mono.color.accentSoft, mono.color.surface));
        expect(look(tester, option('Medium')).color, mono.color.surface);
      }
    }
  });

  testWidgets('a mouse over a card makes its border stronger, only for an available option', (tester) async {
    await tester.pumpMono(const MonoRadioGroup(label: 'Plan', variant: _cards, options: _plans, initialValue: 'month'));
    final mono = tester.monoAt(group);
    final mouse = await tester.hover(option('Yearly'));
    await tester.pumpAndSettle();
    expect(edge(tester, option('Yearly')), mono.color.lineStrong);
    for (final (label, color) in [('Monthly', mono.color.accent), ('Team', mono.color.line)]) {
      await mouse.moveTo(tester.getCenter(option(label)));
      await tester.pumpAndSettle();
      expect(edge(tester, option(label)), color);
    }
  });

  testWidgets(
    'radio-group/density radio-group/direction: the ring is at the start side, and the detail at the end side',
    (tester) async {
      for (final direction in TextDirection.values) {
        for (final (density, size) in [(MonoDensity.pointer, 16.0), (MonoDensity.touch, 20.0)]) {
          await tester.pumpMono(
            const MonoRadioGroup(label: 'Plan', variant: _cards, options: _plans, initialValue: 'month'),
            around: Around(density: density, direction: direction),
          );
          final isLtr = direction == TextDirection.ltr;
          final card = tester.getRect(option('Monthly'));
          final place = tester.getRect(ring('Monthly'));
          final label = tester.getRect(find.text('Monthly'));
          final detail = tester.getRect(find.text('\u20ac12'));
          expect(place.size, Size.square(size));
          expect(tester.getSize(dot('Monthly')), Size.square(size * 0.375));
          expect(isLtr ? place.left - card.left : card.right - place.right, 17);
          expect(isLtr ? label.left - place.right : place.left - label.right, 12);
          expect(isLtr ? card.right - detail.right : detail.left - card.left, 17);
          expect(place.center.dy, closeTo(label.center.dy, 0.6), reason: 'On the first line');
        }
      }
    },
  );

  testWidgets('radio-group/direction: the label and the detail of a card are on one baseline', (tester) async {
    const options = [
      MonoRadioGroupOption(value: 1, label: 'Monthly', description: 'Stop at any time', detail: r'$12'),
      MonoRadioGroupOption(value: 2, label: 'Post', detail: 'Free'),
    ];
    for (final density in MonoDensity.values) {
      for (final direction in TextDirection.values) {
        for (final (textSize, lineHeight) in [(1.0, null), (1.3, null), (2.0, null), (1.0, 2.0)]) {
          tester.useLineHeight(lineHeight);
          await tester.pumpMono(
            const MonoRadioGroup(label: 'Plan', variant: _cards, options: options),
            around: Around(density: density, direction: direction, textSize: textSize),
          );
          final reason = '$density $direction $textSize $lineHeight';
          for (final (label, detail) in [('Monthly', r'$12'), ('Post', 'Free')]) {
            expect(baselineOf(tester, detail), closeTo(baselineOf(tester, label), 0.01), reason: '$label: $reason');
            // The ring stays on the line of the label.
            expect(
              tester.getCenter(ring(label)).dy,
              closeTo(lettersOf(tester, label).first.center.dy, 1),
              reason: '$label: $reason',
            );
          }
        }
      }
    }
  });

  testWidgets('radio-group/target: each row of the list has the same space above and below its texts', (tester) async {
    const options = [
      MonoRadioGroupOption(value: 1, label: 'My team', description: 'Only the members can open it'),
      MonoRadioGroupOption(value: 2, label: 'Only me'),
      MonoRadioGroupOption(
        value: 3,
        label: 'Each person with the link',
        description: 'Also a person without an account',
      ),
      MonoRadioGroupOption(value: 4, label: 'No person', description: 'The page is closed'),
    ];
    for (final (density, space) in [(MonoDensity.touch, 11.0), (MonoDensity.pointer, 2.0)]) {
      for (final direction in TextDirection.values) {
        for (final (size, textSize, lineHeight) in [
          (Windows.narrow, 1.0, null),
          (const Size(390, 844), 1.0, null),
          (const Size(1280, 800), 1.0, null),
          (const Size(390, 844), 2.0, null),
          (const Size(390, 844), 1.0, 1.5),
          (const Size(390, 844), 1.3, 2.5),
        ]) {
          tester.useLineHeight(lineHeight);
          await tester.pumpMono(
            const MonoRadioGroup(label: 'Access', options: options),
            around: Around(size: size, density: density, direction: direction, textSize: textSize),
          );
          final reason = '$density $direction $size $textSize $lineHeight';
          double top(String words) => tester.getRect(find.text(words)).top;
          double bottom(String words) => tester.getRect(find.text(words)).bottom;
          final gaps = <double>[
            for (final (index, it) in options.indexed) ...[
              top(it.label) - tester.getRect(option(it.label)).top,
              tester.getRect(option(it.label)).bottom - bottom(it.description ?? it.label),
              if (index > 0) (top(it.label) - bottom(options[index - 1].description ?? options[index - 1].label)) / 2,
            ],
          ];
          expect(gaps, everyElement(closeTo(gaps.first, 0.01)), reason: reason);
          expect(gaps.first, closeTo(space, 0.01), reason: reason);
          for (final it in options) {
            expect(
              tester.getCenter(ring(it.label)).dy,
              closeTo(lettersOf(tester, it.label).first.center.dy, 1),
              reason: '${it.label}: $reason',
            );
          }
        }
      }
      // A text that is smaller than usual does not make the target smaller.
      tester.useLineHeight(null);
      await tester.pumpMono(
        const MonoRadioGroup(label: 'Access', options: options),
        around: Around(density: density, textSize: 0.8),
      );
      final height = tester.getSize(option('Only me')).height;
      expect(height, density == MonoDensity.touch ? 44 : 24);
    }
  });

  testWidgets('radio-group/motion: the dot grows with a spring, faster for a key, and at once with reduced motion', (
    tester,
  ) async {
    Future<double> widthAfter(Future<void> Function() change, {bool reduced = false}) async {
      await tester.pumpMono(
        MonoRadioGroup(key: UniqueKey(), label: 'Size', options: _sizes, initialValue: 's'),
        around: Around(reducedMotion: reduced),
      );
      await tester.tab();
      await change();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 50));
      return tester.getRect(dot('Medium')).width;
    }

    Future<void> press() => tester.tap(option('Medium'));
    Future<void> key() => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    final byPress = await widthAfter(press);
    final byKey = await widthAfter(key);
    expect(byPress, inExclusiveRange(0, 7.5));
    expect(byKey, greaterThan(byPress));
    expect(await widthAfter(press, reduced: true), 7.5);
    expect(edge(tester, ring('Medium')), isNot(tester.monoAt(group).color.accent), reason: 'The change of color stays');
    await tester.pumpAndSettle();
  });

  testWidgets('radio-group/moment: the error emits one moment when it shows, and a new text emits nothing', (
    tester,
  ) async {
    final moments = await tester.pumpMono(const MonoRadioGroup(label: 'Size', options: _sizes));
    Future<void> show(String? error, {bool enabled = true}) => tester.pumpMono(
      MonoRadioGroup(label: 'Size', options: _sizes, error: error, enabled: enabled),
      moments: moments,
    );
    await show('Select a size');
    await show('Select one of the sizes');
    expect(moments, [moment(MonoMoment.error, 'radio-group')]);
    await show(null);
    await show('Select a size', enabled: false);
    expect(moments, hasLength(1), reason: 'A disabled group shows no error');
  });

  errorWaitsTest('radio-group', (error) => MonoRadioGroup(label: 'Plan', options: _plans, error: error));

  testWidgets('radio-group/no-direct-feedback: the group calls no service of the platform', (tester) async {
    await tester.pumpMono(const MonoRadioGroup(label: 'Size', options: _sizes));
    await expectNoPlatformFeedback(tester, () => tester.tap(option('Small')));
  });

  testWidgets('radio-group/disabled: an option is dim with a readable cause, and the user cannot select it', (
    tester,
  ) async {
    final changes = <String?>[];
    for (final variant in MonoRadioGroupVariant.values) {
      final moments = await tester.pumpMono(
        MonoRadioGroup(label: 'Plan', variant: variant, options: _plans, onChanged: changes.add),
      );
      final dim = tester.monoAt(group).opacity.disabled;
      for (final part in [dot('Team'), find.text('Team'), if (variant == _cards) find.text('\u20ac400')]) {
        expect(opacityOf(tester, part), dim);
      }
      expect(opacityOf(tester, find.text('Add two members first')), 1);
      expect(find.text('For ten members'), findsNothing);
      await tester.tap(option('Team'));
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(moments, isEmpty);
      expect(tester.semanticsOf(option('Team')).hint, 'Add two members first');
      expect(tester.semanticsOf(option('Team')).flagsCollection.isEnabled, Tristate.isFalse);
    }
  });

  // n/a radio-group/forced-colors: Flutter has no forced colors.

  testWidgets('radio-group/help: the cause of a disabled group replaces the help text, and the group keeps the focus', (
    tester,
  ) async {
    const reason = 'Your organization controls this option';
    final changes = <String?>[];
    Widget sample({required bool enabled}) => MonoRadioGroup(
      label: 'Size',
      options: _sizes,
      initialValue: 'm',
      help: 'You can change it later',
      disabledReason: reason,
      enabled: enabled,
      onChanged: changes.add,
    );
    await tester.pumpMono(sample(enabled: true));
    expect(groupNode(tester).hint, 'You can change it later');
    expect(tester.getRect(find.text('You can change it later')).top - tester.getRect(option('Large')).bottom, 6);
    await tester.pumpMono(sample(enabled: false));
    expect(find.text('You can change it later'), findsNothing);
    expect(groupNode(tester).hint, reason);
    expect(opacityOf(tester, find.text(reason)), 1);
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(selected(tester), ['Medium']);
    expect(changes, isEmpty);
  });

  testWidgets('radio-group/error: it replaces the help text and colors each available option', (tester) async {
    const error = 'Select a plan';
    for (final variant in MonoRadioGroupVariant.values) {
      await tester.pumpMono(
        MonoRadioGroup(
          label: 'Plan',
          variant: variant,
          options: _plans,
          help: 'Help',
          error: error,
          initialValue: 'year',
        ),
      );
      final mono = tester.monoAt(group);
      final part = variant == _cards ? option : ring;
      expect(find.text('Help'), findsNothing);
      expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).icon, MonoIcons.error);
      expect(tester.renderObject<RenderParagraph>(find.text(error)).text.style!.color, mono.color.dangerText);
      expect(edge(tester, part('Monthly')), mono.color.danger);
      expect(edge(tester, part('Yearly')), mono.color.danger);
      expect(edge(tester, part('Team')), variant == _cards ? mono.color.line : mono.color.fieldLine);
      expect(groupNode(tester).hint, 'Not valid, $error');
      expect(tester.spoken(), contains(error), reason: 'The line is a live region');
      await tester.tap(option('Monthly'));
      await tester.pumpAndSettle();
      expect(find.text(error), findsOneWidget, reason: 'The app removes the error');
    }
  });

  testWidgets('radio-group/necessary: a screen reader tells it, and only the validator of the app examines it', (
    tester,
  ) async {
    await tester.pumpMono(const MonoRadioGroup(label: 'Size', options: _sizes, isRequired: true));
    expect(groupNode(tester).label, 'Size, Required');
    expect((tester.state(group) as FormEntry).check(), isTrue);
    await tester.pumpMono(
      MonoRadioGroup(label: 'Size', options: _sizes, validator: (value) => value == null ? 'Select a size' : null),
    );
    expect((tester.state(group) as FormEntry).check(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Select a size'), findsOneWidget);
    (tester.state(group) as FormEntry).takeFocus();
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 'Small'), isTrue, reason: 'The form moves the focus to the group');
  });

  testWidgets('radio-group/focus-stays: the option with the focus goes away, and the nearest one gets the focus', (
    tester,
  ) async {
    final changes = <String?>[];
    Widget sample(List<MonoRadioGroupOption<String>> options) =>
        MonoRadioGroup(label: 'Size', options: options, onChanged: changes.add);
    await tester.pumpMono(sample(_sizes));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(changes, ['m']);
    await tester.pumpMono(sample([_sizes.first, _sizes.last]));
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 'Large'), isTrue);
    expect(changes, ['m'], reason: 'The focus alone selects nothing');
  });

  testWidgets('radio-group/form radio-group/reset: the form gets the value, and a reset brings the first one back', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final changes = <String?>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          children: [
            MonoRadioGroup(label: 'Size', name: 'size', options: _sizes, initialValue: 'm', onChanged: changes.add),
            MonoRadioGroup(label: 'Plan', name: 'plan', options: _plans, onChanged: changes.add),
          ],
        ),
      ),
    );
    expect(form.data, {'size': 'm'});
    await tester.tap(option('Large'));
    await tester.tap(option('Yearly'));
    await tester.pumpAndSettle();
    expect(form.data, {'size': 'l', 'plan': 'year'});
    moments.clear();
    changes.clear();
    form.reset();
    await tester.pumpAndSettle();
    expect(form.data, {'size': 'm'});
    expect(changes, ['m', null]);
    expect(selected(tester), ['Medium']);
    expect(isSelected(tester, 'Yearly'), isFalse);
    expect(moments, isEmpty);
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue, reason: 'Tab goes to the selected option');
  });

  testWidgets('radio-group/disabled: the text of an option is the same as the text of a checkbox', (tester) async {
    await tester.pumpMono(const MonoRadioGroup(label: 'Plan', options: _plans));
    final mono = tester.monoAt(group);
    expect(find.byType(ChoiceRow), findsNWidgets(3));
    final label = tester.renderObject<RenderParagraph>(find.text('Monthly')).text.style!;
    final description = tester.renderObject<RenderParagraph>(find.text('Stop at any time')).text.style!;
    expect((label.fontSize, label.color), (mono.fontSize.body, mono.color.fg));
    expect((description.fontSize, description.color), (mono.fontSize.small, mono.color.fgMuted));
  });

  const long = [
    MonoRadioGroupOption(
      value: 1,
      label: 'The fastest delivery to your address',
      description: 'It comes tomorrow before noon, also on a Saturday',
      detail: '\u20ac1,234.50',
    ),
    MonoRadioGroupOption(
      value: 2,
      label: 'Pickup in the shop',
      detail: 'Free',
      enabled: false,
      disabledReason: 'The shop has no pickup at this time',
    ),
  ];
  Widget sample(MonoRadioGroupVariant variant, {bool enabled = true, String? error}) => MonoRadioGroup(
    label: 'The method of the delivery',
    optional: true,
    variant: variant,
    options: enabled ? long : long.sublist(0, 1),
    initialValue: 1,
    help: 'You can change the method until the shop sends the order',
    error: error,
  );
  final samples = <String, WidgetBuilder>{
    for (final variant in MonoRadioGroupVariant.values) variant.name: (_) => sample(variant),
    'error': (_) => sample(_cards, error: 'Select a different delivery method for this address'),
  };
  sizeTests('radio-group', samples);
  targetTests('radio-group', samples);
  // radio-group/contrast: also in a selected card. A dim label has no contrast rule.
  contrastTests('radio-group/contrast:', {
    for (final variant in MonoRadioGroupVariant.values) variant.name: (_) => sample(variant, enabled: false),
  });

  testWidgets('radio-group/keyboard: after a reset to no selection, Tab goes to the first available option', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MonoRadioGroup(
              label: 'Size',
              options: [
                MonoRadioGroupOption(value: 's', label: 'Small'),
                MonoRadioGroupOption(value: 'm', label: 'Medium'),
                MonoRadioGroupOption(value: 'l', label: 'Large'),
              ],
            ),
            MonoButton(onPressed: form.reset, child: const Text('Reset')),
          ],
        ),
      ),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.tab(back: true);
    final small = tester.semanticsOf(find.bySemanticsLabel('Small'));
    expect(small.flagsCollection.isFocused.toBoolOrNull(), isTrue);
  });

  testWidgets('radio-group/keyboard: the focus node of the app goes to the selected option, else to the first one', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final focus = <bool>[], changes = <Object?>[];
    Widget sample(String? value, FocusNode? focusNode) => MonoRadioGroup(
      label: 'Size',
      value: value,
      focusNode: focusNode,
      onChanged: changes.add,
      onFocusChange: focus.add,
      options: const [
        MonoRadioGroupOption(value: 's', label: 'Small'),
        MonoRadioGroupOption(value: 'm', label: 'Medium'),
        MonoRadioGroupOption(value: 'l', label: 'Large'),
      ],
    );
    bool hasFocus(String label) =>
        tester.semanticsOf(find.bySemanticsLabel(label)).flagsCollection.isFocused.toBoolOrNull() ?? false;
    await tester.pumpMono(sample(null, node));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(hasFocus('Small'), isTrue);
    expect(changes, isEmpty, reason: 'The focus of the app selects nothing');
    await tester.pumpMono(sample('m', node));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(hasFocus('Medium'), isTrue, reason: 'Also with the focus in the group');
    expect(focus, [true]);
    await tester.pumpMono(sample('m', null));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('radio-group/form: the check of the form does not accept a value that the form does not send', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final key = GlobalKey();
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoRadioGroup<String>(
          key: key,
          label: 'Size',
          name: 'size',
          isRequired: true,
          initialValue: 'xl',
          validator: (value) => value == null ? 'Select a size' : null,
          options: const [
            MonoRadioGroupOption(value: 's', label: 'Small'),
            MonoRadioGroupOption(value: 'xl', label: 'Extra large', enabled: false),
          ],
        ),
      ),
    );
    expect(form.data, isEmpty);
    expect((key.currentState! as FieldValue).check(), isFalse);
  });

  test('radio-group/name: an empty label gives an assertion with a clear text', () {
    final isNameless = throwsA(isA<AssertionError>().having((error) => '${error.message}', 'text', contains('label')));
    const empty = String.fromEnvironment('nothing');
    final option = MonoRadioGroupOption(value: 1, label: 'One${empty.trim()}');
    expect(() => MonoRadioGroup(label: empty.trim(), options: [option]), isNameless);
    expect(() => MonoRadioGroupOption(value: 1, label: empty.trim()), isNameless);
  });
}
