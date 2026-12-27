import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/segmented_control/segment_layout.dart';
import 'package:monorithm_ui/src/base/cross_fade.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/message_line.dart';
import 'package:monorithm_ui/src/base/name_tip.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';
import 'package:monorithm_ui/src/components/segmented_control/segmented_control.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  const periods = [
    MonoSegment(value: '7d', label: '7d'),
    MonoSegment(value: '30d', label: '30d'),
    MonoSegment(value: 'year', label: 'Year'),
  ];
  const withDisabled = [
    MonoSegment(value: 'grid', label: 'Grid', icon: MonoIcon(MonoIcons.grid), iconOnly: true),
    MonoSegment(
      value: 'map',
      label: 'Map',
      icon: MonoIcon(MonoIcons.map),
      iconOnly: true,
      enabled: false,
      disabledReason: 'No item has a location',
    ),
    MonoSegment(value: 'list', label: 'List', icon: MonoIcon(MonoIcons.listBullet), iconOnly: true),
  ];

  Finder control() => find.byType(MonoSegmentedControl<String>);
  Finder segment(String value) =>
      find.descendant(of: find.byKey(ValueKey<String>(value)), matching: find.byType(Pressable));
  Finder pill() => find.byKey(const Key('segment pill'));
  bool isSelected(WidgetTester tester, String value) =>
      tester.semanticsOf(segment(value)).flagsCollection.isChecked == CheckedState.isTrue;
  bool hasFocus(WidgetTester tester, String value) =>
      tester.semanticsOf(segment(value)).flagsCollection.isFocused.toBoolOrNull() ?? false;

  testWidgets('segmented-control/role segmented-control/name: a group with radio buttons', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods, initialValue: '30d'));
    final group = tester.nodeOf(control()).getSemanticsData();
    expect(group.label, 'Period');
    expect(group.role, SemanticsRole.radioGroup);
    for (final option in periods) {
      expect(
        tester.nodeOf(segment(option.value)),
        isSemantics(
          label: option.label,
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: option.value == '30d',
          isEnabled: true,
          hasTapAction: true,
        ),
      );
    }
  });

  testWidgets('segmented-control/count: two to five segments, and one is selected', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    expect([for (final option in periods) isSelected(tester, option.value)], [true, false, false]);
    await tester.pumpMono(MonoSegmentedControl(label: 'Period', segments: periods.take(1).toList()));
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('segmented-control/keyboard: one Tab stop, and the arrow keys move the focus and the selection', (
    tester,
  ) async {
    final values = <String>[];
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoSegmentedControl(label: 'Period', segments: periods, initialValue: '30d', onChanged: values.add),
          Pressable(
            key: const Key('after'),
            source: 'button',
            label: 'After',
            onPressed: () {},
            builder: (_, _) => const SizedBox.square(dimension: 44),
          ),
        ],
      ),
    );
    await tester.tab();
    expect(hasFocus(tester, '30d'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(hasFocus(tester, 'year'), isTrue);
    expect(isSelected(tester, 'year'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(isSelected(tester, '7d'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(values, ['year', '7d', 'year']);
    await tester.tab();
    expect(tester.semanticsOf(find.byKey(const Key('after'))).flagsCollection.isFocused.toBoolOrNull(), isTrue);
    await tester.tab(back: true);
    expect(hasFocus(tester, 'year'), isTrue);
  });

  testWidgets('segmented-control/target segmented-control/density: the track and the targets of each density', (
    tester,
  ) async {
    for (final (density, height, large) in [(MonoDensity.pointer, 32.0, 40.0), (MonoDensity.touch, 44.0, 52.0)]) {
      for (final size in MonoSegmentedControlSize.values) {
        await tester.pumpMono(
          MonoSegmentedControl(label: 'Period', segments: periods, size: size, block: false),
          around: Around(density: density),
        );
        final side = size == MonoSegmentedControlSize.md ? height : large;
        expect(tester.getSize(control()).height, side);
        expect(tester.getSize(segment('7d')).height, side, reason: 'The full height of the track');
        expect(tester.getSize(segment('7d')).width, greaterThanOrEqualTo(density == MonoDensity.touch ? 44 : 24));
      }
      await tester.pumpMono(
        const MonoSegmentedControl(label: 'View', segments: withDisabled),
        around: Around(density: density),
      );
      expect(tester.getSize(find.byType(MonoIcon).first).width, density == MonoDensity.touch ? 20 : 16);
    }
  });

  testWidgets('segmented-control/focus: the ring is around the segment for a key, and not for a press', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    bool ring(String value) =>
        tester.widget<FocusRing>(find.descendant(of: segment(value), matching: find.byType(FocusRing))).show;
    await tester.click(segment('30d'));
    await tester.pumpAndSettle();
    expect(ring('30d'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect((ring('7d'), ring('30d')), (true, false));
  });

  testWidgets(
    'segmented-control/selected-sign segmented-control/pill segmented-control/radius: the pill and the label',
    (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          MonoSegmentedControl(key: ValueKey(brightness), label: 'Period', segments: periods, initialValue: '30d'),
          around: Around(brightness: brightness),
        );
        final mono = tester.monoAt(control());
        final track = tester.getRect(control());
        final sign = tester.getRect(pill());
        final option = tester.getRect(segment('30d'));
        expect((sign.left, sign.right), (option.left, option.right));
        expect((sign.top - track.top, track.bottom - sign.bottom), (2, 2));
        expect(tester.getRect(segment('7d')).left - track.left, 2);
        expect(option.left - tester.getRect(segment('7d')).right, 2);
        final look = tester.widget<DecoratedBox>(pill()).decoration as BoxDecoration;
        expect(look.color, mono.color.segmentPill);
        expect(look.boxShadow, mono.shadow.raised);
        expect(look.borderRadius, BorderRadius.circular(6));
        final outer = tester
            .widgetList<DecoratedBox>(find.descendant(of: control(), matching: find.byType(DecoratedBox)))
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .firstWhere((box) => box.color == mono.color.segmentTrack);
        expect(outer.borderRadius, BorderRadius.circular(8));
        TextStyle style(String label) => tester
            .renderObject<RenderParagraph>(find.descendant(of: segment(label), matching: find.text(label)).last)
            .text
            .style!;
        expect((style('30d').color, style('30d').fontWeight), (mono.color.fgStrong, mono.fontWeight.strong));
        expect((style('7d').color, style('7d').fontWeight), (mono.color.fgMuted, mono.fontWeight.regular));
      }
    },
  );

  testWidgets(
    'segmented-control/segment segmented-control/direction: the icon is at the start side, 6 px from the label',
    (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const MonoSegmentedControl(
            label: 'View',
            block: false,
            segments: [
              MonoSegment(value: 'grid', label: 'Grid', icon: MonoIcon(MonoIcons.grid)),
              MonoSegment(value: 'list', label: 'List of items', icon: MonoIcon(MonoIcons.listBullet)),
            ],
          ),
          around: Around(direction: direction),
        );
        final isLtr = direction == TextDirection.ltr;
        final option = tester.getRect(segment('list'));
        final icon = tester.getRect(find.byType(MonoIcon).last);
        final label = tester.getRect(find.text('List of items').last);
        expect(isLtr ? label.left - icon.right : icon.left - label.right, closeTo(6, 0.6));
        expect(isLtr ? icon.left - option.left : option.right - icon.right, closeTo(10, 0.6));
        expect(isLtr ? option.right - label.right : label.left - option.left, closeTo(10, 0.6));
        expect(tester.getCenter(segment('grid')).dx < option.center.dx, isLtr);
        expect(tester.getRect(pill()).center.dx, closeTo(tester.getCenter(segment('grid')).dx, 0.01));
      }
    },
  );

  testWidgets('segmented-control/icon: a segment with only an icon has a name and a tooltip', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'View', segments: withDisabled));
    expect(tester.semanticsOf(segment('grid')).label, 'Grid');
    String? tip(String value) => tester
        .widgetList<NameTip>(find.descendant(of: segment(value), matching: find.byType(NameTip)))
        .firstOrNull
        ?.text;
    expect(tip('grid'), 'Grid');
    expect(tip('map'), 'No item has a location');
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    expect(tip('7d'), isNull, reason: 'The label is on the screen');
  });

  testWidgets('segmented-control/full-width: a phone fills the container, and a computer takes the labels', (
    tester,
  ) async {
    Future<double> width(Size window, {bool? block}) async {
      await tester.pumpMono(
        MonoSegmentedControl(label: 'Period', segments: periods, block: block),
        around: Around(size: window),
      );
      final widths = {for (final option in periods) tester.getSize(segment(option.value)).width.toStringAsFixed(2)};
      expect(widths, hasLength(1), reason: 'Each segment has the same width');
      return tester.getSize(control()).width;
    }

    expect(await width(Windows.phone), Windows.phone.width);
    final labels = await width(Windows.desktop);
    expect(labels, lessThan(300));
    expect(await width(Windows.phone, block: false), labels);
    expect(await width(Windows.desktop, block: true), Windows.desktop.width);
    await tester.pumpMono(
      const Row(
        children: [
          MonoSegmentedControl(label: 'Period', segments: periods),
          SizedBox(width: 20),
        ],
      ),
    );
    expect(
      tester.takeException(),
      isNull,
      reason: 'A row gives no limit, thus the control takes the width of the labels',
    );
    expect(tester.getSize(control()).width, labels);
  });

  testWidgets('segmented-control/full-width: a column that stretches changes only a control with block', (
    tester,
  ) async {
    Future<double> width({required bool block}) async {
      await tester.pumpMono(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [MonoSegmentedControl(label: 'Period', segments: periods, block: block)],
        ),
      );
      return tester.getSize(find.byType(RovingGroup)).width;
    }

    expect(await width(block: false), lessThan(300));
    expect(await width(block: true), Windows.phone.width);
  });

  testWidgets('segmented-control/form: an error shows below the control, and a screen reader reads it with the name', (
    tester,
  ) async {
    Widget page(String? error) => Column(
      children: [MonoSegmentedControl(label: 'Period', segments: periods, error: error)],
    );
    final moments = await tester.pumpMono(page(null));
    final before = tester.getRect(find.byType(RovingGroup));
    await tester.tap(segment('30d'));
    await tester.pumpMono(page('Select a period of 7 days'), moments: moments);
    await tester.pumpAndSettle();
    expect(moments, [moment(MonoMoment.select, 'segmented-control'), moment(MonoMoment.error, 'segmented-control')]);
    expect(tester.getRect(find.byType(RovingGroup)), before, reason: 'the control does not move');
    expect(isSelected(tester, '30d'), isTrue);
    final group = tester.nodeOf(control()).getSemanticsData();
    expect((group.label, group.hint), ('Period', 'Not valid, Select a period of 7 days'));
    expect(group.validationResult, SemanticsValidationResult.invalid);
    final line = tester.semanticsOf(find.byType(MessageLine));
    expect((line.label, line.flagsCollection.isLiveRegion), ('Select a period of 7 days', true));
    expect(tester.getRect(find.byType(MessageLine)).top, before.bottom + 6);
  });

  testWidgets('a test finds each option by its text, one time', (tester) async {
    final changes = <String>[];
    await tester.pumpMono(MonoSegmentedControl(label: 'Period', segments: periods, onChanged: changes.add));
    for (final option in periods.reversed) {
      expect(find.text(option.label), findsOneWidget);
      await tester.tap(find.text(option.label));
      await tester.pumpAndSettle();
    }
    expect(changes, ['year', '30d', '7d']);
  });

  testWidgets('segmented-control/wrap: long labels go to a second line in the container', (tester) async {
    await tester.pumpMono(
      const SizedBox(
        width: 320,
        child: MonoSegmentedControl(
          label: 'Status',
          segments: [
            MonoSegment(value: 'a', label: 'Waiting for the payment'),
            MonoSegment(value: 'b', label: 'Sent'),
            MonoSegment(value: 'c', label: 'Arrived at the customer'),
          ],
        ),
      ),
      around: const Around(textSize: 2),
    );
    expect(tester.getSize(control()).width, 320);
    expect(tester.getSize(control()).height, greaterThan(60));
    for (final paragraph in tester.renderObjectList<RenderParagraph>(find.textContaining('Waiting'))) {
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.size.height, lessThanOrEqualTo(tester.getSize(control()).height));
    }
    expect(tester.getSize(pill()).height, tester.getSize(control()).height - 4);
  });

  testWidgets('segmented-control/hover: only a mouse shows it, and not on the selected segment', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    Color? color(String label) => tester
        .renderObject<RenderParagraph>(find.descendant(of: segment(label), matching: find.text(label)).last)
        .text
        .style!
        .color;
    final tokens = tester.monoAt(control()).color;
    final mouse = await tester.hover(segment('30d'));
    await tester.pumpAndSettle();
    expect(color('30d'), tokens.fg);
    await mouse.moveTo(tester.getCenter(segment('7d')));
    await tester.pumpAndSettle();
    expect((color('30d'), color('7d')), (tokens.fgMuted, tokens.fgStrong));
  });

  testWidgets('segmented-control/direction-keys: the key moves in its direction, also in right-to-left', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        MonoSegmentedControl(key: ValueKey(direction), label: 'Period', segments: periods, initialValue: '30d'),
        around: Around(direction: direction),
      );
      await tester.tab();
      final from = tester.getCenter(pill()).dx;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(tester.getCenter(pill()).dx, lessThan(from));
      expect(isSelected(tester, direction == TextDirection.ltr ? '7d' : 'year'), isTrue);
    }
  });

  testWidgets('segmented-control/motion segmented-control/motion-keyboard: a key moves the pill faster than a press', (
    tester,
  ) async {
    Future<double> progress({required bool byKey}) async {
      await tester.pumpMono(MonoSegmentedControl(key: UniqueKey(), label: 'Period', segments: periods));
      final from = tester.getCenter(pill()).dx;
      final to = tester.getCenter(segment('30d')).dx;
      if (byKey) {
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      } else {
        await tester.tap(segment('30d'));
      }
      await tester.pump();
      expect(tester.getCenter(pill()).dx, closeTo(from, 0.01), reason: 'It starts at the old place');
      await tester.pump(const Duration(milliseconds: 80));
      final part = (tester.getCenter(pill()).dx - from) / (to - from);
      await tester.pumpAndSettle();
      expect(tester.getCenter(pill()).dx, closeTo(to, 0.01));
      return part;
    }

    final press = await progress(byKey: false);
    final key = await progress(byKey: true);
    expect(press, inExclusiveRange(0.05, 0.98));
    expect(key, greaterThan(press));
  });

  testWidgets('segmented-control/reduced-motion: the pill does not move, and the color changes over time', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoSegmentedControl(label: 'Period', segments: periods),
      around: const Around(reducedMotion: true),
    );
    await expectNoMovement(tester, pill(), change: () => tester.tap(segment('30d')));
    expect(tester.getCenter(pill()).dx, closeTo(tester.getCenter(segment('30d')).dx, 0.01));
  });

  fingerAndMouse('segmented-control/moment: a change emits select one time, and no other press emits a moment', (
    tester,
    press,
  ) async {
    final values = <String>[];
    final moments = await tester.pumpMono(
      MonoSegmentedControl(label: 'View', segments: withDisabled, onChanged: values.add),
    );
    await press(segment('grid'));
    await press(segment('map'));
    expect(moments, isEmpty);
    await press(segment('list'));
    expect(moments, [moment(MonoMoment.select, 'segmented-control')], reason: 'At the change, not after the motion');
    await tester.pumpAndSettle();
    expect(moments, hasLength(1));
    expect(values, ['list']);
  });

  testWidgets('segmented-control/no-direct-feedback: it calls no service of the platform', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    calls.clear();
    await tester.tap(segment('30d'));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('segmented-control/disabled: a disabled segment has the opacity and the cause, and a key goes past it', (
    tester,
  ) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'View', segments: withDisabled));
    expect(
      tester.nodeOf(segment('map')),
      isSemantics(label: 'Map', hint: 'No item has a location', isEnabled: false, hasTapAction: false),
    );
    final opacity = tester.widget<Opacity>(find.descendant(of: segment('map'), matching: find.byType(Opacity)).first);
    expect(opacity.opacity, tester.monoAt(control()).opacity.disabled);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(isSelected(tester, 'list'), isTrue);
    await tester.pumpMono(
      const MonoSegmentedControl(
        key: Key('period'),
        label: 'Period',
        segments: periods,
        enabled: false,
        disabledReason: 'Add a product first',
      ),
    );
    for (final option in periods) {
      expect(tester.semanticsOf(segment(option.value)).hint, 'Add a product first');
    }
    await tester.tap(segment('30d'));
    await tester.pumpAndSettle();
    expect(isSelected(tester, '7d'), isTrue);
  });

  testWidgets('segmented-control/form segmented-control/reset: the form gets the value, and a reset brings it back', (
    tester,
  ) async {
    final form = _Form();
    addTearDown(form.dispose);
    final values = <String>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoSegmentedControl(
          label: 'Period',
          name: 'period',
          segments: periods,
          initialValue: '30d',
          onChanged: values.add,
        ),
      ),
    );
    final field = form.fields.single;
    expect((field.name, field.formValue), ('period', '30d'));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(field.formValue, 'year');
    FocusManager.instance.primaryFocus!.unfocus();
    moments.clear();
    field.reset();
    await tester.pumpAndSettle();
    expect(field.formValue, '30d');
    expect(values, ['year', '30d']);
    expect(moments, isEmpty);
    await tester.tab();
    expect(hasFocus(tester, '30d'), isTrue, reason: 'Tab goes to the selected segment');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    field.takeFocus();
    await tester.pump();
    await tester.pump();
    expect(hasFocus(tester, '30d'), isTrue, reason: 'The form gives the focus to the selected segment');
  });

  testWidgets('segmented-control/focus-stays: the focus goes to the nearest segment', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods, initialValue: 'year'));
    await tester.tab();
    expect(hasFocus(tester, 'year'), isTrue);
    await tester.pumpMono(MonoSegmentedControl(label: 'Period', segments: periods.take(2).toList(), value: '7d'));
    expect(hasFocus(tester, '30d'), isTrue);
    expect(isSelected(tester, '7d'), isTrue, reason: 'The app has the value');
  });

  testWidgets('the app can keep the value, and a focus node of the app goes to the selected segment', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final focus = <bool>[];
    Widget show(String value) => MonoSegmentedControl(
      label: 'Period',
      segments: periods,
      value: value,
      focusNode: node,
      onFocusChange: focus.add,
    );
    await tester.pumpMono(show('30d'));
    await tester.tap(segment('year'));
    await tester.pumpAndSettle();
    expect(isSelected(tester, '30d'), isTrue, reason: 'The app did not take the new value');
    await tester.pumpMono(show('7d'));
    expect(isSelected(tester, '7d'), isTrue);
    node.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(hasFocus(tester, '7d'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(focus, [true], reason: 'The focus moved in the control');
  });

  testWidgets('segmented-control/count: wrong segments and an unknown value tell the developer', (tester) async {
    Widget control(List<String> values, {String? value, String? initialValue}) => MonoSegmentedControl<String>(
      label: 'Period',
      segments: [for (final value in values) MonoSegment(value: value, label: value)],
      value: value,
      initialValue: initialValue,
      onChanged: (_) {},
    );
    for (final (page, text) in [
      (control(const []), 'two to five segments'),
      (control(const ['a']), 'two to five segments'),
      (control(const ['a', 'a']), 'have the same value'),
      (control(const ['a', 'b'], value: 'c'), 'is not in the segments'),
      (control(const ['a', 'b'], initialValue: 'c'), 'is not in the segments'),
    ]) {
      await tester.pumpMono(KeyedSubtree(key: UniqueKey(), child: page), settle: false);
      expect('${tester.takeException()}', contains(text));
    }
  });

  testWidgets('segmented-control/count segmented-control/form: an own value goes to a segment that is there', (
    tester,
  ) async {
    final form = TestForm();
    addTearDown(form.dispose);
    final changes = <String>[];
    Widget page(List<String> values) => FormScope(
      registry: form,
      child: MonoSegmentedControl<String>(
        label: 'Period',
        name: 'period',
        segments: [for (final value in values) MonoSegment(value: value, label: value, enabled: value != 'a')],
        initialValue: 'c',
        onChanged: changes.add,
      ),
    );
    final moments = await tester.pumpMono(page(['a', 'b', 'c']));
    await tester.pumpMono(page(['a', 'b']));
    await tester.pumpAndSettle();
    expect(find.byType(SegmentPill), findsOne);
    expect(form.fields.single.formValue, 'b');
    expect(changes, ['b']);
    expect(moments, isEmpty);
    form.fields.single.reset();
    await tester.pumpAndSettle();
    expect((form.fields.single.formValue, find.byType(SegmentPill).evaluate().length), ('b', 1));
    expect(changes, ['b']);
  });

  testWidgets('segmented-control/focus: with autofocus, the selected segment has the focus at the start', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoSegmentedControl<String>(
        label: 'Period',
        autofocus: true,
        initialValue: 'b',
        segments: [
          MonoSegment(value: 'a', label: 'Day'),
          MonoSegment(value: 'b', label: 'Week'),
        ],
      ),
    );
    expect(tester.semanticsOf(find.bySemanticsLabel('Week')).flagsCollection.isFocused, Tristate.isTrue);
  });

  testWidgets('segmented-control/content: the view below changes with a cross-fade of 150 ms, and does not slide', (
    tester,
  ) async {
    var period = '7d';
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MonoSegmentedControl(
              label: 'Period',
              segments: periods,
              value: period,
              onChanged: (value) => setState(() => period = value),
            ),
            MonoCrossFade(id: period, child: Text('Sales of $period')),
          ],
        ),
      ),
    );
    final place = tester.getTopLeft(find.text('Sales of 7d'));
    double opacity(String text) =>
        tester.widget<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first).opacity;
    await tester.tap(segment('year'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    for (final text in ['Sales of 7d', 'Sales of year']) {
      expect(opacity(text), inExclusiveRange(0, 1), reason: text);
      expect(tester.getTopLeft(find.text(text)), place, reason: text);
    }
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Sales of 7d'), findsNothing);
    expect(opacity('Sales of year'), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('the end in the middle of the motion gives no error', (tester) async {
    await tester.pumpMono(const MonoSegmentedControl(label: 'Period', segments: periods));
    await tester.tap(segment('year'));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  // n/a segmented-control/forced-colors: Flutter has no forced colors.
  // n/a segmented-control/tv: the package has no TV app. The large size is there, and the arrow keys are those of a remote.
  // n/a segmented-control/watch: the package has no watch app.
  // n/a segmented-control/xr: the package has no app for a headset.

  final samples = <String, WidgetBuilder>{
    'labels': (_) => const MonoSegmentedControl(
      label: 'Status',
      segments: [
        MonoSegment(value: 'a', label: 'Waiting'),
        MonoSegment(value: 'b', label: 'In preparation'),
        MonoSegment(value: 'c', label: 'On the way'),
        MonoSegment(value: 'd', label: 'At the customer'),
        MonoSegment(value: 'e', label: 'Returned'),
      ],
    ),
    'icons': (_) => const MonoSegmentedControl(label: 'View', segments: withDisabled),
    'disabled': (_) => const MonoSegmentedControl(label: 'Period', segments: periods, enabled: false),
  };
  sizeTests('segmented-control', samples);
  targetTests('segmented-control', samples);
  contrastTests('segmented-control', samples);
}

class _Form extends FormRegistry {
  final List<FormEntry> fields = [];

  @override
  void add(FormEntry field) => fields.add(field);

  @override
  void remove(FormEntry field) => fields.remove(field);

  @override
  bool get isSending => false;

  @override
  void changed(FormEntry field) {}

  @override
  void submit({String? action, bool validate = true}) {}

  @override
  void submitFrom(FormEntry field) {}

  @override
  String? serverErrorOf(String name) => null;
}
