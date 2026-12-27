import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/dashed_border.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';

const _sizes = [
  MonoOptionGroupOption(value: 's', label: 'Small'),
  MonoOptionGroupOption(value: 'm', label: 'Medium'),
  MonoOptionGroupOption(value: 'l', label: 'Large'),
  MonoOptionGroupOption(value: 'xl', label: 'Extra large', enabled: false, disabledReason: 'Not in stock'),
];

void main() {
  testWidgets('option-group: the minus sign stays on the line of its number', (tester) async {
    const text = 'The refund of the order is \u2212\$300.00 today';
    for (var width = 200.0; width < 390; width += 5) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoOptionGroup<int>(
            label: 'Refund',
            options: const [
              MonoOptionGroupOption(value: 1, label: text),
              MonoOptionGroupOption(value: 2, label: 'None'),
            ],
            onChanged: (_) {},
          ),
        ),
        settle: false,
      );
      expect(find.text(text), findsWidgets);
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
  });

  final group = find.byType(MonoOptionGroup<String>);
  // Each option has its text two times: a hidden copy in the other weight holds the size of the box.
  Finder option(String label) => find.byWidgetPredicate((widget) => widget is Pressable && widget.label == label);
  Finder text(String label) => find.descendant(of: option(label), matching: find.text(label)).last;
  TextStyle style(WidgetTester tester, String label) => tester.renderObject<RenderParagraph>(text(label)).text.style!;
  BoxDecoration look(WidgetTester tester, String label) =>
      tester.widget<DecoratedBox>(find.descendant(of: option(label), matching: find.byType(DecoratedBox))).decoration
          as BoxDecoration;
  Color edge(WidgetTester tester, String label) => (look(tester, label).border! as Border).top.color;
  Finder dashes(String label) => find.descendant(
    of: option(label),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.foregroundPainter is DashedBorderPainter,
    ),
  );
  Color dashColor(WidgetTester tester, String label) =>
      (tester.widget<CustomPaint>(dashes(label)).foregroundPainter! as DashedBorderPainter).color;
  List<String> selected(WidgetTester tester) => [
    for (final Pressable(:label!, :checked) in tester.widgetList<Pressable>(find.byType(Pressable)))
      if (checked!) label,
  ];
  bool hasFocus(WidgetTester tester, String label) =>
      tester.semanticsOf(option(label)).flagsCollection.isFocused == Tristate.isTrue;
  SemanticsData groupNode(WidgetTester tester) => tester.semanticsOf(
    find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.radioGroup),
  );
  final select = moment(MonoMoment.select, 'option-group');

  testWidgets('option-group/name: a hidden label takes no space, and it stays the name of the group', (tester) async {
    Future<double> heightWith({required bool labelHidden}) async {
      await tester.pumpMono(
        MonoOptionGroup(
          label: 'Delivery',
          labelHidden: labelHidden,
          optional: true,
          help: 'Two days or less',
          options: const [
            MonoOptionGroupOption(value: 'a', label: 'Home'),
            MonoOptionGroupOption(value: 'b', label: 'Shop'),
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
      return tester.getSize(find.byType(MonoOptionGroup<String>)).height;
    }

    final shown = await heightWith(labelHidden: false);
    final label = tester.getSize(find.text('Delivery')).height;
    expect(await heightWith(labelHidden: true), shown - label - 10);
  });

  testWidgets('option-group/role option-group/name: a screen reader gets the group and its radio buttons', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 'm', help: 'Extra large is not in stock.'),
    );
    expect(groupNode(tester).label, 'Size');
    expect(groupNode(tester).hint, 'Extra large is not in stock.');
    for (final (label, isOn, isEnabled) in [
      ('Small', false, true),
      ('Medium', true, true),
      ('Extra large', false, false),
    ]) {
      expect(
        tester.getSemantics(option(label)),
        isSemantics(
          label: label,
          hint: isEnabled ? '' : 'Not in stock',
          hasCheckedState: true,
          isChecked: isOn,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: isEnabled,
          isFocusable: true,
          hasTapAction: isEnabled,
        ),
      );
    }
    expect(tester.spoken(), hasLength(5), reason: 'One node for the group and one for each option');
    final name = tester.renderObject<RenderParagraph>(find.text('Size')).text.style!;
    final mono = tester.monoAt(group);
    expect((name.fontSize, name.fontWeight, name.color), (mono.fontSize.small, mono.fontWeight.strong, mono.color.fg2));
    expect(tester.getRect(option('Small')).top - tester.getRect(find.text('Size')).bottom, 10);
  });

  testWidgets('option-group/keyboard: Tab goes to the selected option, and the arrow keys move the selection', (
    tester,
  ) async {
    final changes = <String?>[];
    final moments = await tester.pumpMono(
      Column(
        children: [
          MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 'm', onChanged: changes.add),
          const MonoOptionGroup(
            label: 'Guests',
            options: [MonoOptionGroupOption(value: '1', label: '1')],
          ),
        ],
      ),
    );
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue);
    for (final (key, label) in [
      (LogicalKeyboardKey.arrowRight, 'Large'),
      (LogicalKeyboardKey.arrowDown, 'Small'),
      (LogicalKeyboardKey.arrowLeft, 'Large'),
      (LogicalKeyboardKey.arrowUp, 'Medium'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(selected(tester), [label], reason: 'It goes past the option that is not available');
      expect(hasFocus(tester, label), isTrue);
    }
    expect(changes, ['l', 's', 'l', 'm']);
    expect(moments, List.filled(4, select));
    await tester.tab();
    expect(hasFocus(tester, '1'), isTrue, reason: 'With no selection, the first available option');
    expect(selected(tester), ['Medium']);
  });

  testWidgets('option-group/keyboard: an arrow key with Control, Alt, or Meta changes nothing', (tester) async {
    final changes = <String?>[];
    await tester.pumpMono(MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 's', onChanged: changes.add));
    await tester.tab();
    for (final modifier in [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.altLeft, LogicalKeyboardKey.metaLeft]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
    }
    expect(changes, isEmpty);
    expect(selected(tester), ['Small']);
  });

  testWidgets('option-group/keyboard: an arrow key that moved nothing selects nothing later', (tester) async {
    final changes = <String?>[];
    Widget sample(List<MonoOptionGroupOption<String>> options, String? value) =>
        MonoOptionGroup(label: 'Size', options: options, value: value, onChanged: changes.add);
    final extra = _sizes.last;
    await tester.pumpMono(sample([_sizes[0], extra], 's'));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    await tester.pumpMono(sample([_sizes[1], extra], 's'));
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 'Medium'), isTrue, reason: 'The nearest option gets the focus');
    expect(changes, isEmpty);
  });

  testWidgets('option-group/target: the box has the height of the control, and the text size of the density', (
    tester,
  ) async {
    for (final (density, height, size) in [(MonoDensity.pointer, 32.0, 14.0), (MonoDensity.touch, 44.0, 16.0)]) {
      await tester.pumpMono(
        const MonoOptionGroup(
          label: 'Guests',
          options: [MonoOptionGroupOption(value: '1', label: '1')],
        ),
        around: Around(density: density),
      );
      expect(tester.getSize(option('1')).height, height);
      expect(tester.getSize(option('1')).width, greaterThanOrEqualTo(density == MonoDensity.touch ? 44 : 24));
      expect(style(tester, '1').fontSize, size);
    }
  });

  fingerAndMouse('option-group/moment option-group/target: a press on the edge of the box selects it one time', (
    tester,
    press,
  ) async {
    final changes = <String?>[];
    final moments = await tester.pumpMono(MonoOptionGroup(label: 'Size', options: _sizes, onChanged: changes.add));
    await tester.tapAt(tester.getRect(option('Large')).topLeft + const Offset(8, 1));
    await tester.pumpAndSettle();
    await press(option('Large'));
    await press(option('Extra large'));
    expect(changes, ['l']);
    expect(moments, [select], reason: 'The selected option and an option that is not available emit nothing');
  });

  testWidgets('option-group/focus: the ring is around the box for the keyboard, and not for a press', (tester) async {
    await tester.pumpMono(const MonoOptionGroup(label: 'Size', options: _sizes));
    bool ring(String label) =>
        tester.widget<FocusRing>(find.descendant(of: option(label), matching: find.byType(FocusRing))).show;
    await tester.click(option('Small'));
    await tester.pumpAndSettle();
    expect(ring('Small'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(ring('Medium'), isTrue);
    expect(ring('Small'), isFalse);
  });

  testWidgets('option-group/selected-sign: the border, the tint, and the weight change, and no width changes', (
    tester,
  ) async {
    await tester.pumpMono(const MonoOptionGroup(label: 'Size', options: _sizes));
    final mono = tester.monoAt(group);
    List<Rect> places() => [for (final item in _sizes) tester.getRect(option(item.label))];
    final before = places();
    expect(edge(tester, 'Medium'), mono.color.line);
    expect(look(tester, 'Medium').color!.a, 0);
    expect(
      (style(tester, 'Medium').color, style(tester, 'Medium').fontWeight),
      (mono.color.fg, mono.fontWeight.regular),
    );
    await tester.tap(option('Medium'));
    await tester.pumpAndSettle();
    expect(edge(tester, 'Medium'), mono.color.accent);
    expect(look(tester, 'Medium').color, mono.color.accentSoft);
    expect(
      (style(tester, 'Medium').color, style(tester, 'Medium').fontWeight),
      (mono.color.fgStrong, mono.fontWeight.strong),
    );
    expect(places(), before);
    final mouse = await tester.hover(option('Small'));
    await tester.pumpAndSettle();
    expect(edge(tester, 'Small'), mono.color.lineStrong);
    await mouse.moveTo(tester.getCenter(option('Medium')));
    await tester.pumpAndSettle();
    expect(edge(tester, 'Medium'), mono.color.accent);
  });

  testWidgets('option-group/unavailable: a dashed border, a line through the text, and no value in the form', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    Widget sample({required bool inStock}) => FormScope(
      registry: form,
      child: MonoOptionGroup(
        label: 'Size',
        name: 'size',
        initialValue: 'm',
        options: [
          _sizes.first,
          MonoOptionGroupOption(value: 'm', label: 'Medium', enabled: inStock, disabledReason: 'Not in stock'),
          _sizes.last,
        ],
      ),
    );
    await tester.pumpMono(sample(inStock: true));
    final mono = tester.monoAt(group);
    expect(dashes('Small'), findsNothing);
    expect(dashColor(tester, 'Extra large'), mono.color.line);
    expect(edge(tester, 'Extra large').a, 0, reason: 'No solid line below the dashes');
    expect(style(tester, 'Extra large').decoration, TextDecoration.lineThrough);
    expect(style(tester, 'Extra large').color, mono.color.fgMuted);
    expect(form.data, {'size': 'm'});
    final place = tester.getRect(option('Medium'));
    await tester.pumpMono(sample(inStock: false));
    expect(tester.getRect(option('Medium')), place, reason: 'It stays in its place');
    expect(dashColor(tester, 'Medium'), mono.color.accent);
    expect(look(tester, 'Medium').color, mono.color.accentSoft);
    expect(form.data, isEmpty);
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue, reason: 'Tab goes to the selected option');
    expect(tester.semanticsOf(option('Medium')).hint, 'Not in stock');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(form.data, {'size': 's'});
  });

  testWidgets('option-group/wrap: the options go to the next line, and a long text to a second line', (tester) async {
    const long = 'Two single beds and one sofa bed in the living room of the flat';
    await tester.pumpMono(
      const MonoOptionGroup(
        label: 'Beds',
        options: [
          MonoOptionGroupOption(value: 'a', label: 'One'),
          MonoOptionGroupOption(value: 'b', label: 'Two'),
          MonoOptionGroupOption(value: 'c', label: long),
        ],
      ),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    final one = tester.getRect(option('One')), two = tester.getRect(option('Two')), last = tester.getRect(option(long));
    expect(two.left - one.right, 8);
    expect(last.top - one.bottom, 8);
    expect(last.left, 0);
    expect(last.width, lessThanOrEqualTo(320));
    expect(last.height, greaterThan(one.height * 2));
    expect(tester.renderObject<RenderParagraph>(text(long)).didExceedMaxLines, isFalse);
  });

  testWidgets('option-group/direction: the first option is at the right, and the left arrow goes to the left', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 'm'),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(tester.getRect(option('Small')).right, 390);
    expect(tester.getRect(option('Medium')).right, lessThan(tester.getRect(option('Small')).left));
    expect(tester.renderObject<RenderParagraph>(text('Small')).textDirection, TextDirection.ltr);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(selected(tester), ['Large']);
  });

  testWidgets('option-group/motion: the colors change in 150 ms, also with reduced motion, and nothing moves', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        MonoOptionGroup(key: ValueKey(reduced), label: 'Size', options: _sizes),
        around: Around(reducedMotion: reduced),
      );
      final mono = tester.monoAt(group);
      await expectNoMovement(
        tester,
        option('Small'),
        change: () async {
          await tester.tap(option('Small'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 75));
          expect(edge(tester, 'Small'), isNot(anyOf(mono.color.line, mono.color.accent)));
          await tester.pump(const Duration(milliseconds: 80));
          expect(edge(tester, 'Small'), mono.color.accent);
        },
      );
      expect(find.descendant(of: group, matching: find.byType(SpringValue)), findsNothing);
    }
  });

  testWidgets('option-group/error: it replaces the help text and colors each available option', (tester) async {
    const error = 'This size is not in stock now. Select a different size.';
    final moments = await tester.pumpMono(const MonoOptionGroup(label: 'Size', options: _sizes, help: 'Help'));
    Future<void> show(String? error, {bool enabled = true}) => tester.pumpMono(
      MonoOptionGroup(label: 'Size', options: _sizes, help: 'Help', error: error, enabled: enabled),
      moments: moments,
    );
    await show(error);
    final mono = tester.monoAt(group);
    expect(find.text('Help'), findsNothing);
    expect(tester.widget<MonoIcon>(find.byType(MonoIcon)).icon, MonoIcons.error);
    expect(edge(tester, 'Small'), mono.color.danger);
    expect(dashColor(tester, 'Extra large'), mono.color.line);
    expect(groupNode(tester).hint, 'Not valid, $error');
    expect(tester.spoken(), contains(error), reason: 'The line is a live region');
    // option-group/moment: the error has one moment.
    expect(moments, [moment(MonoMoment.error, 'option-group')]);
    await tester.tap(option('Large'));
    await tester.pumpAndSettle();
    expect(find.text(error), findsOneWidget, reason: 'The app removes the error');
    expect(edge(tester, 'Large'), mono.color.danger);
    expect(look(tester, 'Large').color, mono.color.accentSoft);
    await show(error, enabled: false);
    expect(find.text(error), findsNothing);
  });

  errorWaitsTest('option-group', (error) => MonoOptionGroup(label: 'Size', options: _sizes, error: error));

  testWidgets('option-group/no-direct-feedback: the group calls no service of the platform', (tester) async {
    await tester.pumpMono(const MonoOptionGroup(label: 'Size', options: _sizes));
    await expectNoPlatformFeedback(tester, () => tester.tap(option('Small')));
  });

  testWidgets('option-group/disabled: the options are dim, the cause is readable, and nothing changes', (tester) async {
    final changes = <String?>[];
    final moments = await tester.pumpMono(
      MonoOptionGroup(
        label: 'Size',
        options: _sizes,
        initialValue: 'm',
        help: 'Help',
        enabled: false,
        disabledReason: 'Select a color first.',
        onChanged: changes.add,
      ),
    );
    double opacityOf(Finder finder) => tester
        .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
        .fold(1, (all, widget) => all * widget.opacity);
    expect(opacityOf(text('Small')), tester.monoAt(group).opacity.disabled);
    expect(opacityOf(find.text('Select a color first.')), 1);
    expect(find.text('Help'), findsNothing);
    expect(groupNode(tester).hint, 'Select a color first.');
    await tester.tap(option('Small'));
    await tester.tab();
    expect(hasFocus(tester, 'Medium'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(selected(tester), ['Medium']);
    expect(changes, isEmpty);
    expect(moments, isEmpty);
  });

  testWidgets('option-group/form: the group starts with no selection, and a reset brings the first one back', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final changes = <String?>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoOptionGroup(label: 'Size', name: 'size', options: _sizes, onChanged: changes.add),
      ),
    );
    expect(form.data, isEmpty);
    await tester.tap(option('Large'));
    await tester.pumpAndSettle();
    expect(form.data, {'size': 'l'});
    moments.clear();
    form.reset();
    await tester.pumpAndSettle();
    expect(form.data, isEmpty);
    expect(selected(tester), isEmpty);
    expect(changes, ['l', null]);
    expect(moments, isEmpty);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(form.sends, 1);
    expect(selected(tester), isEmpty);
  });

  test('the dashes fit the edge, and the border paints again only for a new look', () {
    DashedBorderPainter painter(Color color) => DashedBorderPainter(color: color, width: 1, radius: 10);
    const black = Color(0xff000000);
    expect(painter(black).shouldRepaint(painter(black)), isFalse);
    expect(painter(black).shouldRepaint(painter(const Color(0xffffffff))), isTrue);
  });

  const long = [
    MonoOptionGroupOption(value: 1, label: 'One double bed'),
    MonoOptionGroupOption(value: 2, label: 'Two single beds and one sofa bed in the living room'),
    MonoOptionGroupOption(value: 3, label: 'Extra large', enabled: false, disabledReason: 'Not in stock'),
  ];
  Widget sample({String? error, bool enabled = true}) => MonoOptionGroup(
    label: 'The beds of the room',
    optional: true,
    options: long,
    initialValue: 2,
    help: 'Extra large is not in stock at this time',
    error: error,
    enabled: enabled,
  );
  final samples = <String, WidgetBuilder>{
    'help': (_) => sample(),
    'error': (_) => sample(error: 'This size is not in stock now. Select a different size.'),
  };
  sizeTests('option-group', {...samples, 'disabled': (_) => sample(enabled: false)});
  targetTests('option-group', samples);
  contrastTests('option-group', samples);

  testWidgets('option-group/direction: a text with no letter keeps its sequence in a right-to-left layout', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoOptionGroup(
        label: 'Guests',
        options: [MonoOptionGroupOption(value: 5, label: '5+')],
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(isBefore(tester, '5+', '5', '+'), isTrue);
  });

  testWidgets('option-group/keyboard: after a reset to no selection, Tab goes to the first available option', (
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
            const MonoOptionGroup(
              label: 'Size',
              options: [
                MonoOptionGroupOption(value: 's', label: 'Small'),
                MonoOptionGroupOption(value: 'm', label: 'Medium'),
                MonoOptionGroupOption(value: 'l', label: 'Large'),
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

  testWidgets('option-group/keyboard: the focus node of the app goes to the selected option, else to the first one', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final focus = <bool>[], changes = <Object?>[];
    Widget sample(String? value, FocusNode? focusNode) => MonoOptionGroup(
      label: 'Size',
      value: value,
      focusNode: focusNode,
      onChanged: changes.add,
      onFocusChange: focus.add,
      options: const [
        MonoOptionGroupOption(value: 's', label: 'Small'),
        MonoOptionGroupOption(value: 'm', label: 'Medium'),
        MonoOptionGroupOption(value: 'l', label: 'Large'),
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

  testWidgets('option-group/form: the check of the form does not accept a value that the form does not send', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final key = GlobalKey();
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoOptionGroup<String>(
          key: key,
          label: 'Size',
          name: 'size',
          isRequired: true,
          initialValue: 'xl',
          validator: (value) => value == null ? 'Select a size' : null,
          options: const [
            MonoOptionGroupOption(value: 's', label: 'Small'),
            MonoOptionGroupOption(value: 'xl', label: 'Extra large', enabled: false),
          ],
        ),
      ),
    );
    expect(form.data, isEmpty);
    expect((key.currentState! as FieldValue).check(), isFalse);
  });

  test('option-group/name: an empty label gives an assertion with a clear text', () {
    final isNameless = throwsA(isA<AssertionError>().having((error) => '${error.message}', 'text', contains('label')));
    const empty = String.fromEnvironment('nothing');
    final option = MonoOptionGroupOption(value: 1, label: 'One${empty.trim()}');
    expect(() => MonoOptionGroup(label: empty.trim(), options: [option]), isNameless);
    expect(() => MonoOptionGroupOption(value: 1, label: empty.trim()), isNameless);
  });
}
