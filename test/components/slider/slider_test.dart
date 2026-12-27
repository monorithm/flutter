import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/message_line.dart';

import '../../base/choice_form.dart';
import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';
import 'field_case.dart';

String _euro(double value) => '\u20ac${value.round()}';
String _km(double value) => '${value.round()} km';

void main() {
  // The page of the tests, a list, and a switch also have a detector.
  final band = find.byWidgetPredicate(
    (widget) => widget is RawGestureDetector && widget.key is GlobalKey && widget.excludeFromSemantics,
  );
  final knobs = find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).shape == BoxShape.circle,
  );
  final thumbs = find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.slider ?? false));

  /// The circles from left to right.
  List<Rect> circles(WidgetTester tester) =>
      [for (var i = 0; i < knobs.evaluate().length; i++) tester.getRect(knobs.at(i))]
        ..sort((a, b) => a.left.compareTo(b.left));

  /// The point of the band for a place from 0 (left) to 1.
  Offset at(WidgetTester tester, double place, {Finder? of}) {
    final rect = tester.getRect(of ?? band);
    final half = tester.getSize(knobs.first).width / 2;
    return Offset(rect.left + half + place * (rect.width - 2 * half), rect.center.dy);
  }

  /// The place of a circle, from 0 (left) to 1.
  double place(WidgetTester tester, Rect circle) {
    final rect = tester.getRect(band);
    return (circle.center.dx - rect.left - circle.width / 2) / (rect.width - circle.width);
  }

  List<SemanticsData> nodes(WidgetTester tester) =>
      [for (var i = 0; i < thumbs.evaluate().length; i++) tester.semanticsOf(thumbs.at(i))]
        ..sort((a, b) => a.label == b.label ? 0 : (a.label.contains('Minimum') ? -1 : 1));
  List<String> values(WidgetTester tester) => [for (final node in nodes(tester)) node.value];

  /// The name of the thumb that has the focus.
  String? focused(WidgetTester tester) => [
    for (final node in nodes(tester))
      if (node.flagsCollection.isFocused == Tristate.isTrue) node.label,
  ].firstOrNull;
  bool ring(WidgetTester tester) =>
      tester.widgetList<FocusRing>(find.byType(FocusRing)).where((ring) => ring.show).isNotEmpty;

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
  }

  final dragStart = moment(MonoMoment.dragStart, 'slider');
  final snap = moment(MonoMoment.snap, 'slider');

  testWidgets('slider/role slider/name slider/help: a screen reader gets one adjustable node with all its values', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoSlider(
        label: 'Maximum price',
        initialValue: 240,
        max: 500,
        step: 10,
        format: _euro,
        help: 'Per night.',
      ),
    );
    expect(
      tester.nodeOf(thumbs),
      isSemantics(
        label: 'Maximum price',
        hint: 'Per night.',
        value: '\u20ac240',
        increasedValue: '\u20ac250',
        decreasedValue: '\u20ac230',
        isSlider: true,
        isFocusable: true,
        hasEnabledState: true,
        isEnabled: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    final data = nodes(tester).single;
    expect((data.minValue, data.maxValue), ('\u20ac0', '\u20ac500'));
    expect(tester.spoken(), hasLength(1), reason: 'The label, the value, and the help are not told two times');
    expect(tester.getRect(find.text('Maximum price')).bottom, lessThan(circles(tester).single.top));
  });

  testWidgets('slider/role slider/name slider/help: a range is a group with two named thumbs', (tester) async {
    await tester.pumpMono(
      const MonoSliderRange(
        label: 'Price',
        initialValue: (start: 100, end: 400),
        max: 500,
        step: 10,
        format: _euro,
        help: 'Only items in this range show.',
      ),
    );
    final group = tester.nodeOf(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.explicitChildNodes && widget.properties.label == 'Price',
      ),
    );
    expect(group.childrenCount, 2);
    expect([for (final node in nodes(tester)) node.label], ['Price Minimum', 'Price Maximum']);
    expect(values(tester), ['\u20ac100', '\u20ac400']);
    expect({for (final node in nodes(tester)) node.hint}, {'Only items in this range show.'});
    await tester.pumpMono(
      const MonoSliderRange(key: Key('own names'), label: 'Price', max: 100, startLabel: 'from', endLabel: 'to'),
    );
    expect([for (final node in nodes(tester)) node.label]..sort(), ['Price from', 'Price to']);
    expect(values(tester)..sort(), ['0', '100'], reason: 'With no value, a range is full');
  });

  testWidgets('slider/form: an error replaces the help text, and a screen reader reads it with each thumb', (
    tester,
  ) async {
    for (final (Widget slider, names) in const [
      (MonoSlider(label: 'Price', max: 100, help: 'Per night.', error: 'Not possible in July'), ['Price']),
      (
        MonoSliderRange(label: 'Price', max: 100, help: 'Per night.', error: 'Not possible in July'),
        ['Price Minimum', 'Price Maximum'],
      ),
    ]) {
      final moments = await tester.pumpMono(slider);
      expect(moments, [moment(MonoMoment.error, 'slider')]);
      expect(find.textContaining('Per night.', findRichText: true), findsNothing);
      for (final (i, node) in nodes(tester).indexed) {
        expect((node.label, node.hint), (names[i], 'Not valid, Not possible in July'));
        expect(node.validationResult, SemanticsValidationResult.invalid);
      }
      final line = tester.semanticsOf(find.byType(MessageLine));
      expect((line.label, line.flagsCollection.isLiveRegion), ('Not possible in July', true));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'slider/role slider/moment: the actions of a screen reader change the value by one step, with snap at each step that the user can feel',
    (tester) async {
      final changes = <double>[], ends = <double>[];
      final moments = await tester.pumpMono(
        MonoSlider(
          label: 'Zoom',
          max: 100,
          initialValue: 25,
          step: 10,
          stepped: true,
          onChanged: changes.add,
          onChangeEnd: ends.add,
        ),
      );
      tester.semantics.increase(find.semantics.byLabel('Zoom'));
      await tester.pumpAndSettle();
      tester.semantics.decrease(find.semantics.byLabel('Zoom'));
      await tester.pumpAndSettle();
      expect(changes, [30, 20]);
      expect(ends, changes);
      expect(moments, [moment(MonoMoment.snap, 'slider'), moment(MonoMoment.snap, 'slider')]);
    },
  );

  testWidgets('slider/value: the format of the app is on the screen and for a screen reader', (tester) async {
    await tester.pumpMono(const MonoSlider(label: 'Price', initialValue: 240, max: 500, format: _euro));
    final mono = tester.monoAt(band);
    final value = find.textContaining('\u20ac240');
    final style = tester.renderObject<RenderParagraph>(value).text.style!;
    expect(
      (style.color, style.fontWeight, style.fontSize),
      (mono.color.fgStrong, mono.fontWeight.strong, mono.fontSize.small),
    );
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(tester.getRect(value).right, moreOrLessEquals(390, epsilon: 0.5));
    final label = tester.renderObject<RenderParagraph>(find.text('Price')).text.style!;
    expect((label.color, label.fontWeight), (mono.color.fg2, mono.fontWeight.strong));
    await tester.pumpMono(
      const MonoSlider(key: Key('de'), label: 'Price', initialValue: 1240.5, max: 5000, step: 0.5),
      around: const Around(locale: Locale('de')),
    );
    expect(values(tester), ['1.240,5'], reason: 'The language gives the default format');
  });

  testWidgets('slider/minus: a negative number has the true minus sign, zero has none, and the form gets the number', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    Widget sample(double value, {String Function(double)? format}) => FormScope(
      registry: form,
      child: MonoSlider(label: 'Heat', name: 'heat', value: value, min: -10, max: 10, format: format, showLimits: true),
    );
    await tester.pumpMono(sample(-4));
    expect(values(tester), ['\u22124']);
    expect(find.textContaining('\u22124'), findsOneWidget);
    expect(find.text('\u221210'), findsOneWidget);
    expect((nodes(tester).single.increasedValue, nodes(tester).single.minValue), ('\u22123', '\u221210'));
    expect(form.data, {'heat': -4});
    await tester.pumpMono(sample(-0.0001));
    expect(values(tester), ['0']);
    await tester.pumpMono(sample(-4, format: (value) => 'T-4'));
    expect(values(tester), ['T-4'], reason: 'The text of the app stays');
  });

  testWidgets('slider/limits: the minimum is at the start side, and the maximum at the end side', (tester) async {
    await tester.pumpMono(
      const MonoSlider(label: 'Price', max: 500, format: _euro, initialValue: 240, showLimits: true),
    );
    final mono = tester.monoAt(band);
    final style = tester.renderObject<RenderParagraph>(find.text('\u20ac500')).text.style!;
    expect((style.fontSize, style.color), (mono.fontSize.caption, mono.color.fgMuted));
    expect(tester.getRect(find.text('\u20ac0')).left, 0);
    expect(tester.getRect(find.text('\u20ac500')).right, moreOrLessEquals(390, epsilon: 0.5));
    expect(tester.getRect(find.text('\u20ac0')).top, greaterThan(circles(tester).single.bottom));
    await tester.pumpMono(const MonoSlider(label: 'Text size', min: 1, max: 5, minText: 'Small', maxText: 'Large'));
    expect(tester.getRect(find.text('Small')).left, lessThan(tester.getRect(find.text('Large')).left));
    await tester.pumpMono(const MonoSlider(label: 'Text size', min: 1, max: 5));
    expect(find.text('Small'), findsNothing);
    expect(find.text('5'), findsNothing);
  });

  testWidgets(
    'slider/range: a thumb that goes past the other thumb changes its place with it, and the drag continues',
    (tester) async {
      final changes = <MonoSliderValues>[];
      final moments = await tester.pumpMono(
        MonoSliderRange(label: 'Price', max: 100, initialValue: (start: 20, end: 60), step: 10, onChanged: changes.add),
      );
      final finger = await tester.startGesture(at(tester, 0.2), kind: PointerDeviceKind.mouse);
      for (final place in [0.3, 0.4, 0.6, 0.7, 0.8]) {
        await finger.moveTo(at(tester, place));
        await tester.pump();
      }
      expect(values(tester), ['60', '80']);
      expect(focused(tester), 'Price Maximum', reason: 'The focus goes with the thumb');
      await finger.moveTo(at(tester, 0.1));
      await tester.pump();
      expect(values(tester), ['10', '60']);
      expect(focused(tester), 'Price Minimum');
      await finger.up();
      await tester.pumpAndSettle();
      expect(changes.every((value) => value.start <= value.end), isTrue);
      expect(moments, [dragStart]);
      await tester.tab();
      expect(focused(tester), 'Price Maximum', reason: 'Tab follows the places');
    },
  );

  testWidgets('slider/range: a thumb stops at the other thumb for the keyboard and for a screen reader', (
    tester,
  ) async {
    final changes = <MonoSliderValues>[];
    await tester.pumpMono(
      MonoSliderRange(label: 'Price', max: 100, initialValue: (start: 20, end: 40), step: 10, onChanged: changes.add),
    );
    await tester.tab();
    expect(focused(tester), 'Price Minimum');
    await key(tester, LogicalKeyboardKey.end);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(values(tester), ['40', '40']);
    expect(nodes(tester).first.increasedValue, '40');
    tester.semantics.increase(find.semantics.byLabel('Price Minimum'));
    await tester.pumpAndSettle();
    expect(values(tester), ['40', '40']);
    await tester.tab();
    expect(focused(tester), 'Price Maximum');
    await key(tester, LogicalKeyboardKey.home);
    expect(changes, [(start: 40.0, end: 40.0)]);
    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(values(tester), ['40', '50']);
  });

  testWidgets('slider/range: an app that refuses a value in the middle of a drag gets the correct next value', (
    tester,
  ) async {
    MonoSliderValues range = (start: 20, end: 60);
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => MonoSliderRange(
          label: 'Price',
          max: 100,
          value: range,
          step: 10,
          onChanged: (next) {
            if (next.end - next.start >= 20) setState(() => range = next);
          },
        ),
      ),
    );
    final finger = await tester.startGesture(at(tester, 0.2));
    for (final place in [0.3, 0.4, 0.5, 0.7, 0.9]) {
      await finger.moveTo(at(tester, place));
      await tester.pump();
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(range, (start: 60.0, end: 90.0));
  });

  testWidgets('slider/keyboard: the arrow keys, Home, and End change the value and stay in the slider', (tester) async {
    final changes = <double>[], ends = <double>[];
    final moments = await tester.pumpMono(
      Column(
        children: [
          MonoSlider(label: 'Volume', max: 100, initialValue: 50, onChanged: changes.add, onChangeEnd: ends.add),
          const MonoSwitch(label: 'Alerts'),
        ],
      ),
    );
    await tester.tab();
    for (final (keyboardKey, value) in [
      (LogicalKeyboardKey.arrowRight, 51.0),
      (LogicalKeyboardKey.arrowUp, 52.0),
      (LogicalKeyboardKey.arrowLeft, 51.0),
      (LogicalKeyboardKey.arrowDown, 50.0),
      (LogicalKeyboardKey.end, 100.0),
      (LogicalKeyboardKey.arrowRight, 100.0),
      (LogicalKeyboardKey.home, 0.0),
      (LogicalKeyboardKey.arrowDown, 0.0),
    ]) {
      await key(tester, keyboardKey);
      expect(changes.last, value, reason: '$keyboardKey');
      expect(focused(tester), 'Volume');
    }
    expect(changes, [51, 52, 51, 50, 100, 0]);
    expect(ends, changes);
    expect(moments, isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    expect(changes.last, 2, reason: 'A key that stays down continues');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await key(tester, LogicalKeyboardKey.end);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(changes.last, 2);
  });

  testWidgets('slider/keyboard: from a value between two steps, an arrow key goes to the next full step', (
    tester,
  ) async {
    await tester.pumpMono(const MonoSlider(label: 'Price', max: 100, initialValue: 25, step: 10));
    await tester.tab();
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(values(tester), ['30']);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(values(tester), ['40']);
    for (final (value, keyboardKey, next) in [
      (25.0, LogicalKeyboardKey.arrowLeft, '20'),
      (95.0, LogicalKeyboardKey.arrowRight, '95'),
      (95.0, LogicalKeyboardKey.arrowLeft, '90'),
    ]) {
      await tester.pumpMono(
        MonoSlider(
          key: ValueKey((value, next)),
          label: 'Price',
          initialValue: value,
          max: 95,
          step: 10,
          autofocus: true,
        ),
      );
      await tester.pumpAndSettle();
      await key(tester, keyboardKey);
      expect(values(tester), [next]);
    }
    final changes = <double>[];
    await tester.pumpMono(
      MonoSlider(label: 'Zoom', initialValue: 0.1 + 0.2, max: 1, step: 0.1, autofocus: true, onChanged: changes.add),
    );
    await tester.pumpAndSettle();
    await key(tester, LogicalKeyboardKey.arrowLeft);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(changes, [0.2, 0.3]);
  });

  testWidgets('slider/larger-step: it is one tenth in full steps, two steps or more, or the one of the app', (
    tester,
  ) async {
    for (final (max, step, large, expected) in [
      (100.0, 1.0, null, '60'),
      (100.0, 20.0, null, '90'),
      (100.0, 3.0, null, '60'),
      (500.0, 1.0, null, '100'),
      (100.0, 1.0, 25.0, '75'),
      (100.0, 10.0, 2.0, '60'),
    ]) {
      Future<void> show(Object id) => tester.pumpMono(
        MonoSlider(
          key: ValueKey((max, step, large, id)),
          label: 'Volume',
          initialValue: 50,
          max: max,
          step: step,
          largeStep: large,
          autofocus: true,
        ),
      );
      final near = step == 20 ? '100' : expected;
      await show(1);
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.pageUp);
      expect(values(tester), [near], reason: '$max $step $large');
      await show(2);
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.arrowUp, shift: true);
      expect(values(tester), [near]);
    }
    await tester.pumpMono(const MonoSlider(label: 'Volume', max: 100, initialValue: 50, autofocus: true));
    await tester.pumpAndSettle();
    await key(tester, LogicalKeyboardKey.pageDown);
    await key(tester, LogicalKeyboardKey.arrowLeft, shift: true);
    expect(values(tester), ['30']);
  });

  fingerAndMouse('slider/pointer: a press on the track moves the thumb, and a press on the thumb changes nothing', (
    tester,
    press,
  ) async {
    final changes = <double>[], ends = <double>[];
    final moments = await tester.pumpMono(
      MonoSlider(label: 'Price', max: 100, initialValue: 50, step: 10, onChanged: changes.add, onChangeEnd: ends.add),
    );
    await press(band);
    await tester.tapAt(at(tester, 0.5) + const Offset(7, 5));
    expect(changes, isEmpty);
    await tester.tapAt(at(tester, 0.72));
    await tester.pumpAndSettle();
    expect(changes, [70]);
    expect(ends, [70]);
    expect(place(tester, circles(tester).single), closeTo(0.7, 0.001));
    await tester.tapAt(tester.getRect(band).centerLeft + const Offset(1, 0));
    await tester.tapAt(tester.getRect(band).centerRight - const Offset(1, 0));
    expect(changes, [70, 0, 100]);
    expect(moments, isEmpty);
  });

  testWidgets('slider/pointer: a finger on the slider keeps the focus of a text field, and its keyboard', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpMono(
      Column(
        children: [
          const MonoTextField(label: 'Message'),
          MonoSlider(label: 'Price', max: 100, step: 10, onChanged: changes.add),
        ],
      ),
    );
    // The text field also has a detector.
    Offset point(double place) => at(
      tester,
      place,
      of: find.descendant(of: find.byType(MonoSlider), matching: band),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tapAt(point(0.3));
    await tester.dragFrom(point(0.3), point(0.6) - point(0.3));
    await tester.pumpAndSettle();
    expect(changes.first, 30);
    expect(changes.last, 60);
    expect(focused(tester), isNull);
    expect(tester.testTextInput.isVisible, isTrue);
    // The keys operate at the thumb after a press and after a drag with a mouse.
    await tester.tapAt(point(0.6), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(focused(tester), 'Price');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.dragFrom(point(0.6), point(0.4) - point(0.6), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(changes.last, 40);
    expect(focused(tester), 'Price');
  });

  testWidgets('slider/pointer: a drag moves the thumb to the nearest step, and the thumb does not jump to the finger', (
    tester,
  ) async {
    final changes = <double>[], ends = <double>[];
    final moments = await tester.pumpMono(
      MonoSlider(label: 'Volume', max: 100, initialValue: 50, onChanged: changes.add, onChangeEnd: ends.add),
    );
    final step = at(tester, 0.01).dx - at(tester, 0).dx;
    final finger = await tester.startGesture(at(tester, 0.5) + const Offset(6, 0));
    await finger.moveBy(const Offset(7, 0));
    expect(moments, isEmpty, reason: 'A small movement is a press');
    expect(changes, isEmpty);
    await finger.moveBy(Offset(3 * step - 7, 0));
    expect(moments, [dragStart]);
    expect(changes, [53], reason: 'The full movement of the finger, and not its place');
    changes.clear();
    await finger.moveBy(Offset(7 * step, 0));
    expect(changes, [60]);
    await finger.moveBy(Offset(0.3 * step, 0));
    expect(changes, [60]);
    await finger.moveBy(const Offset(0, 200));
    await finger.moveBy(const Offset(900, 0));
    expect(changes, [60, 100], reason: 'The drag continues out of the target');
    expect(ends, isEmpty);
    await finger.up();
    expect(ends, [100]);
    expect(moments, [dragStart]);
    final later = await tester.startGesture(at(tester, 0.2));
    await later.moveBy(const Offset(12, 0));
    await tester.pump();
    expect(
      place(tester, circles(tester).single),
      closeTo(0.2 + 12 / 370, 0.006),
      reason: 'From the track to the finger',
    );
    await later.cancel();
    expect(ends, hasLength(2));
  });

  testWidgets('slider/pointer: the nearest thumb of a range moves', (tester) async {
    final changes = <MonoSliderValues>[];
    await tester.pumpMono(
      MonoSliderRange(label: 'Price', max: 100, initialValue: (start: 20, end: 60), step: 10, onChanged: changes.add),
    );
    await tester.tapAt(at(tester, 0.3));
    await tester.tapAt(at(tester, 0.5));
    await tester.tapAt(at(tester, 0.9));
    await tester.tapAt(at(tester, 0));
    await tester.pumpAndSettle();
    expect(changes.last, (start: 0.0, end: 90.0));
    await tester.pumpMono(
      const MonoSliderRange(key: Key('same'), label: 'Price', max: 100, initialValue: (start: 50, end: 50), step: 10),
    );
    for (final (place, next) in [
      (0.2, ['20', '50']),
      (0.8, ['20', '80']),
    ]) {
      await tester.tapAt(at(tester, place));
      await tester.pumpAndSettle();
      expect(values(tester), next);
    }
  });

  testWidgets('slider/pointer: two events of one finger in one frame give each value one time', (tester) async {
    double value = 30;
    final changes = <double>[];
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) => MonoSlider(
          label: 'Price',
          max: 100,
          value: value,
          step: 10,
          onChanged: (next) {
            changes.add(next);
            setState(() => value = next);
          },
        ),
      ),
    );
    final finger = await tester.startGesture(at(tester, 0.3));
    await finger.moveTo(at(tester, 0.34));
    await tester.pump();
    for (final place in [0.41, 0.42, 0.33, 0.31]) {
      await finger.moveTo(at(tester, place));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(changes, [40, 30], reason: 'Back to the first value is also a change');
    expect(value, 30);
  });

  testWidgets('slider/pointer: a scroll of the page that starts on the slider changes no value', (tester) async {
    final changes = <double>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final moments = await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          MonoSlider(label: 'Volume', max: 100, initialValue: 50, onChanged: changes.add),
          const SizedBox(height: 3000),
        ],
      ),
    );
    for (final move in [const Offset(0, -60), const Offset(-30, -50)]) {
      scroll.jumpTo(0);
      await tester.pump();
      final finger = await tester.startGesture(at(tester, 0.8));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(move / 6);
        await tester.pump();
      }
      expect(scroll.offset, greaterThan(20));
      await finger.up();
      await tester.pumpAndSettle();
    }
    expect(changes, isEmpty);
    expect(moments, isEmpty);
    scroll.jumpTo(0);
    await tester.pump();
    final finger = await tester.startGesture(at(tester, 0.5));
    await finger.moveBy(const Offset(40, 6));
    await finger.moveBy(const Offset(40, 60));
    await tester.pump();
    expect(scroll.offset, 0);
    expect(changes, isNotEmpty);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('slider/pointer: a drag on the slider does not move a pager around it', (tester) async {
    final pages = PageController();
    addTearDown(pages.dispose);
    final changes = <double>[];
    await tester.pumpMono(
      PageView(
        controller: pages,
        children: [
          MonoSlider(label: 'Volume', max: 100, initialValue: 50, onChanged: changes.add),
          const SizedBox(),
        ],
      ),
      around: const Around(size: Size(390, 844)),
    );
    await tester.dragFrom(at(tester, 0.5), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(pages.page, 0);
    expect(changes, isNotEmpty);
  });

  testWidgets('slider/one-finger: a second finger on the slider or on the page changes nothing', (tester) async {
    final changes = <MonoSliderValues>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final moments = await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          MonoSliderRange(
            label: 'Price',
            max: 100,
            initialValue: (start: 20, end: 80),
            step: 10,
            onChanged: changes.add,
          ),
          const SizedBox(height: 3000),
        ],
      ),
    );
    final first = await tester.startGesture(at(tester, 0.2), pointer: 1);
    await first.moveTo(at(tester, 0.3));
    await tester.pump();
    changes.clear();
    final second = await tester.startGesture(at(tester, 0.8), pointer: 2);
    await second.moveBy(const Offset(-60, 0));
    await second.moveBy(const Offset(0, -80));
    await second.up();
    await tester.tapAt(at(tester, 0.95), pointer: 3);
    await tester.pump();
    expect(changes, isEmpty);
    expect(scroll.offset, 0);
    await first.moveTo(at(tester, 0.5));
    await tester.pump();
    expect(changes.last.end, 80);
    expect(changes.last.start, greaterThan(30), reason: 'The first finger still moves its thumb');
    await first.up();
    await tester.pumpAndSettle();
    expect(moments, [dragStart]);
  });

  testWidgets('slider/target slider/density: the sizes of the target, of the thumb, and of the texts', (tester) async {
    for (final (density, target, thumb) in [(MonoDensity.pointer, 24.0, 16.0), (MonoDensity.touch, 44.0, 20.0)]) {
      await tester.pumpMono(
        const MonoSliderRange(label: 'Price', max: 100, showLimits: true),
        around: Around(size: Windows.narrow, density: density),
      );
      final mono = tester.monoAt(band);
      final rect = tester.getRect(band);
      expect((rect.left, rect.width, rect.height), (0, 320, target));
      expect([for (final circle in circles(tester)) circle.width], [thumb, thumb]);
      expect(
        (circles(tester).first.left, circles(tester).last.right),
        (0, 320),
        reason: 'The target includes the thumbs',
      );
      expect(tester.renderObject<RenderParagraph>(find.text('Price')).text.style!.fontSize, mono.fontSize.small);
      // The higher target does not move the texts: 10 px, the band of 1.25 units, 10 px.
      expect(
        tester.getRect(find.text('100').last).top - tester.getRect(find.text('Price')).bottom,
        moreOrLessEquals(20 + thumb * 1.25, epsilon: 1),
      );
      for (var i = 0; i < 2; i++) {
        final node = tester.nodeOf(thumbs.at(i)).rect.size;
        expect((node.width, node.height), (target, target));
      }
    }
  });

  testWidgets('slider/look: the track, the fill, and the line of the thumb', (tester) async {
    await tester.pumpMono(const MonoSliderRange(label: 'Price', max: 100, initialValue: (start: 25, end: 75)));
    final mono = tester.monoAt(band);
    final track = find.descendant(
      of: band,
      matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
    );
    final width = tester.getSize(track).width;
    final [first, last] = circles(tester);
    expect(
      tester.renderObject(track),
      paints
        ..rrect(rrect: RRect.fromLTRBR(0, 20, width, 24, const Radius.circular(2)), color: mono.color.pressed)
        ..rect(rect: Rect.fromLTRB(first.center.dx, 20, last.center.dx, 24), color: mono.color.accent),
    );
    final circle = tester.widget<DecoratedBox>(knobs.first).decoration as BoxDecoration;
    expect(circle.color, mono.color.switchKnobOn);
    expect(circle.boxShadow!.last, BoxShadow(color: mono.color.fieldLine, spreadRadius: 1));
    expect(circle.boxShadow!.take(mono.shadow.thumb.length), mono.shadow.thumb);
    await tester.pumpMono(const MonoSlider(label: 'Price', max: 100, initialValue: 50));
    expect(
      tester.renderObject(track),
      paints
        ..rrect()
        ..rect(rect: Rect.fromLTRB(0, 20, circles(tester).single.center.dx, 24), color: mono.color.accent),
    );
  });

  testWidgets('slider/focus: the ring is around the thumb for the keyboard, and not for a press', (tester) async {
    final focus = <bool>[];
    await tester.pumpMono(
      Column(
        children: [
          MonoSliderRange(label: 'Price', max: 100, onFocusChange: focus.add),
          const MonoSwitch(label: 'Alerts'),
        ],
      ),
    );
    await tester.tapAt(at(tester, 0), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(focused(tester), 'Price Minimum');
    expect(ring(tester), isFalse);
    await tester.tab();
    expect(focused(tester), 'Price Maximum');
    expect(ring(tester), isTrue);
    expect(tester.getSize(find.byType(FocusRing).first), circles(tester).first.size);
    expect(focus, [true], reason: 'From one thumb to the other, the focus stays in the slider');
    await tester.tab();
    expect(focus, [true, false]);
  });

  testWidgets('slider/direction: the minimum is at the right, and the left arrow key increases the value', (
    tester,
  ) async {
    await tester.pumpMono(
      const MonoSlider(label: 'Distance', max: 100, initialValue: 20, step: 10, format: _km, showLimits: true),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(place(tester, circles(tester).single), closeTo(0.8, 0.001));
    final track = find.descendant(
      of: band,
      matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
    );
    final center = circles(tester).single.center.dx;
    expect(
      tester.renderObject(track),
      paints
        ..rrect()
        ..rect(rect: Rect.fromLTRB(center, 20, 390, 24)),
    );
    expect(tester.getRect(find.text('0 km')).right, moreOrLessEquals(390, epsilon: 0.5));
    expect(tester.renderObject<RenderParagraph>(find.text('100 km')).textDirection, TextDirection.ltr);
    expect(find.text('\u206820 km\u2069'), findsOneWidget, reason: 'The value keeps its sequence');
    await tester.tab();
    for (final (keyboardKey, value) in [
      (LogicalKeyboardKey.arrowLeft, '30 km'),
      (LogicalKeyboardKey.arrowUp, '40 km'),
      (LogicalKeyboardKey.arrowRight, '30 km'),
      (LogicalKeyboardKey.arrowDown, '20 km'),
    ]) {
      await key(tester, keyboardKey);
      expect(values(tester), [value]);
    }
    await tester.dragFrom(at(tester, 0.8), Offset(at(tester, 0.4).dx - at(tester, 0.8).dx - 8, 0));
    await tester.pumpAndSettle();
    expect(values(tester).single, anyOf('50 km', '60 km'));
  });

  testWidgets('slider/disabled: the value and the track are dim, the cause is readable, and nothing changes', (
    tester,
  ) async {
    final changes = <double>[];
    final moments = await tester.pumpMono(
      MonoSlider(
        label: 'Delivery distance',
        initialValue: 20,
        max: 50,
        format: _km,
        showLimits: true,
        help: 'Help',
        enabled: false,
        disabledReason: 'Turn on delivery to change the distance.',
        onChanged: changes.add,
        onChangeEnd: changes.add,
      ),
    );
    double opacityOf(Finder finder) => tester
        .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
        .fold(1, (all, widget) => all * widget.opacity);
    final dim = tester.monoAt(band).opacity.disabled;
    expect([opacityOf(band), opacityOf(find.text('50 km')), opacityOf(find.textContaining('20 km'))], [dim, dim, dim]);
    expect(opacityOf(find.text('Delivery distance')), 1);
    expect(opacityOf(find.text('Turn on delivery to change the distance.')), 1);
    expect(find.text('Help'), findsNothing);
    expect(
      tester.nodeOf(thumbs),
      isSemantics(
        label: 'Delivery distance',
        hint: 'Turn on delivery to change the distance.',
        value: '20 km',
        isSlider: true,
        isFocusable: true,
        hasEnabledState: true,
      ),
    );
    await tester.tapAt(at(tester, 0.9));
    await tester.dragFrom(at(tester, 0.4), const Offset(100, 0));
    await tester.tab();
    await key(tester, LogicalKeyboardKey.arrowRight);
    await key(tester, LogicalKeyboardKey.end);
    expect(changes, isEmpty);
    expect(moments, isEmpty);
  });

  testWidgets(
    'slider/disabled-focus: the thumb keeps the focus when the app disables the slider at the end of a press',
    (tester) async {
      var enabled = true;
      late StateSetter update;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MonoSliderRange(
              label: 'Price',
              max: 100,
              step: 10,
              enabled: enabled,
              onChangeEnd: (_) => setState(() => enabled = false),
            );
          },
        ),
      );
      await tester.tapAt(at(tester, 0.8), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(values(tester), ['0', '80']);
      expect(focused(tester), 'Price Maximum');
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(values(tester), ['0', '80']);
      expect(focused(tester), 'Price Maximum');
      update(() => enabled = true);
      await tester.pump();
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(values(tester), ['0', '70']);
    },
  );

  testWidgets('slider/disabled-focus: a drag stops to change the value when the app disables the slider', (
    tester,
  ) async {
    final changes = <double>[];
    Widget sample({required bool enabled}) =>
        MonoSlider(label: 'Volume', max: 100, initialValue: 50, enabled: enabled, onChanged: changes.add);
    final moments = await tester.pumpMono(sample(enabled: true));
    final finger = await tester.startGesture(at(tester, 0.5));
    await finger.moveBy(const Offset(40, 0));
    await finger.moveBy(const Offset(40, 0));
    final count = changes.length;
    expect(count, greaterThan(0));
    await tester.pumpMono(sample(enabled: false), moments: moments);
    await finger.moveBy(const Offset(40, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(changes, hasLength(count));
    expect(tester.takeException(), isNull);
  });

  testWidgets('slider/form: the form gets the values that show, also between two steps', (tester) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    Widget sample({bool enabled = true}) => FormScope(
      registry: form,
      child: Column(
        children: [
          MonoSlider(label: 'Size', name: 'size', initialValue: 700, max: 95, step: 10, enabled: enabled),
          MonoSliderRange(
            label: 'Price',
            max: 100,
            name: 'price',
            initialValue: (start: 45, end: 12.5),
            step: 10,
            enabled: enabled,
          ),
        ],
      ),
    );
    await tester.pumpMono(sample());
    expect(form.data, {
      'size': 95.0,
      'price': [12.5, 45.0],
    });
    await tester.pumpMono(sample(enabled: false));
    expect(form.data, isEmpty);
    await tester.pumpMono(sample());
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(form.sends, 1);
  });

  testWidgets('slider/reset: the first value comes back on the screen, in the form, and in the app, with no moment', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    final changes = <double>[];
    final moments = await tester.pumpMono(
      FormScope(
        registry: form,
        child: MonoSlider(
          label: 'Price',
          max: 100,
          name: 'price',
          initialValue: 40,
          step: 10,
          stepped: true,
          onChanged: changes.add,
        ),
      ),
    );
    await tester.tapAt(at(tester, 0.8));
    await tester.pumpAndSettle();
    expect(form.data, {'price': 80.0});
    moments.clear();
    form.reset();
    await tester.pumpAndSettle();
    expect(form.data, {'price': 40.0});
    expect(values(tester), ['40']);
    expect(find.textContaining('40'), findsOneWidget);
    expect(place(tester, circles(tester).single), closeTo(0.4, 0.001));
    expect(changes, [80, 40]);
    expect(moments, isEmpty);
  });

  testWidgets('slider/reset: a value that the app gives at its own reset stays, also at the next reset', (
    tester,
  ) async {
    final form = ChoiceForm();
    addTearDown(form.dispose);
    double value = 100;
    late StateSetter update;
    await tester.pumpMono(
      FormScope(
        registry: form,
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MonoSlider(
              label: 'Price',
              name: 'price',
              value: value,
              max: 500,
              onChanged: (next) => setState(() => value = next),
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(at(tester, 0.9));
      await tester.pumpAndSettle();
      expect(value, greaterThan(400));
      form.reset();
      update(() => value = 200);
      await tester.pumpAndSettle();
      expect(values(tester), ['200']);
      expect(form.data, {'price': 200.0});
    }
  });

  testWidgets('slider/motion: a press and the app use spring.control, a key uses spring.quick, a drag has no easing', (
    tester,
  ) async {
    double now() => place(tester, circles(tester).single);

    /// The part of the distance after 60 ms.
    Future<double> part(double from, double to, Future<void> Function() change) async {
      await change();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final part = (now() - from) / (to - from);
      await tester.pumpAndSettle();
      expect(now(), closeTo(to, 0.001));
      return part;
    }

    await tester.pumpMono(const MonoSlider(label: 'Volume', max: 100, initialValue: 20, step: 10));
    final press = await part(0.2, 0.8, () => tester.tapAt(at(tester, 0.8)));
    await tester.tab();
    final byKey = await part(0.8, 0, () => tester.sendKeyEvent(LogicalKeyboardKey.home));
    expect(press, inExclusiveRange(0.05, 0.95));
    expect(byKey, inExclusiveRange(press, 1));
    final value = ValueNotifier(20.0);
    addTearDown(value.dispose);
    await tester.pumpMono(
      ValueListenableBuilder(
        key: const Key('app'),
        valueListenable: value,
        builder: (context, value, _) => MonoSlider(label: 'Volume', max: 100, value: value, step: 10),
      ),
    );
    final byApp = await part(0.2, 0.8, () async => value.value = 80);
    expect(byApp, closeTo(press, 0.001));

    await tester.pumpMono(const MonoSlider(key: Key('drag'), label: 'Volume', max: 100, initialValue: 20, step: 10));
    final finger = await tester.startGesture(at(tester, 0.2));
    await finger.moveTo(at(tester, 0.25));
    await finger.moveTo(at(tester, 0.78));
    await tester.pump();
    expect(now(), closeTo(0.8, 0.001), reason: 'In the same frame');
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('slider/motion slider/moment: steps that the user can feel move with a spring, each with one snap', (
    tester,
  ) async {
    final moments = await tester.pumpMono(
      const MonoSlider(label: 'Text size', initialValue: 2, min: 1, max: 5, stepped: true),
    );
    final finger = await tester.startGesture(at(tester, 0.25));
    await finger.moveTo(at(tester, 0.3));
    expect(moments, [dragStart]);
    await finger.moveTo(at(tester, 0.6));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(place(tester, circles(tester).single), inExclusiveRange(0.26, 0.49));
    expect(moments, [dragStart, snap]);
    await finger.moveTo(at(tester, 0.61));
    await finger.moveTo(at(tester, 0.85));
    await finger.up();
    await tester.pumpAndSettle();
    expect(values(tester), ['4']);
    expect(moments, [dragStart, snap, snap]);
    await tester.tab();
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(moments, [dragStart, snap, snap, snap]);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(moments, hasLength(4), reason: 'At the maximum, no step changes');
  });

  testWidgets('slider/motion-reduced: the thumb goes to each value at once, and the drag stays', (tester) async {
    await tester.pumpMono(
      const MonoSlider(label: 'Text size', initialValue: 1, min: 1, max: 5, stepped: true),
      around: const Around(reducedMotion: true),
    );
    await tester.tapAt(at(tester, 0.5));
    await tester.pump();
    expect(place(tester, circles(tester).single), closeTo(0.5, 0.001));
    final finger = await tester.startGesture(at(tester, 0.5));
    await finger.moveTo(at(tester, 0.55));
    await finger.moveTo(at(tester, 0.8));
    await tester.pump();
    expect(place(tester, circles(tester).single), closeTo(0.75, 0.001));
    await finger.up();
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(place(tester, circles(tester).single), closeTo(0, 0.001));
  });

  testWidgets('slider/no-direct-feedback: the slider calls no service of the platform', (tester) async {
    await tester.pumpMono(const MonoSlider(label: 'Text size', min: 1, max: 5, stepped: true));
    await expectNoPlatformFeedback(tester, () => tester.dragFrom(at(tester, 0), const Offset(200, 0)));
  });

  testWidgets('a slider with no distance, with new limits, and with a node of the app has no error', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(MonoSlider(label: 'Price', initialValue: 5, max: 0, focusNode: node, showLimits: true));
    expect(values(tester), ['0']);
    await tester.tapAt(tester.getCenter(band));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(focused(tester), 'Price');
    await key(tester, LogicalKeyboardKey.pageUp);
    expect(values(tester), ['0']);
    await tester.pumpMono(MonoSlider(label: 'Price', initialValue: 5, max: 20, focusNode: node, showLimits: true));
    expect(values(tester), ['5'], reason: 'The value comes back with the limits');
    await tester.tapAt(at(tester, 1));
    await tester.pump(const Duration(milliseconds: 30));
    final finger = await tester.startGesture(at(tester, 0.5));
    await finger.moveBy(const Offset(40, 0));
    await tester.pumpMono(const SizedBox());
    await finger.moveBy(const Offset(40, 0));
    await finger.up();
    expect(tester.takeException(), isNull);
  });

  // n/a slider/forced-colors: a phone and a desktop with Flutter have no forced colors.
  // n/a slider/tv: this package has no TV.
  // n/a slider/watch: this package has no watch.
  // n/a slider/xr: this package has no headset.

  group('a range as a field', () => fieldTests(rangeCase));

  Widget sample({bool enabled = true}) => Column(
    children: [
      MonoSlider(
        label: 'The maximum price for each night in the full period',
        initialValue: 240,
        max: 500,
        step: 10,
        format: (value) => '\u20ac${value.round()} for each night and each guest',
        minText: 'A small amount for a room',
        maxText: 'A large amount for a full house',
        help: 'Only the places that are not more expensive show in the list',
        enabled: enabled,
        disabledReason: 'Select the days of the trip before you select a price',
      ),
      MonoSliderRange(
        label: 'Price',
        initialValue: (start: 100, end: 400),
        max: 500,
        format: _euro,
        showLimits: true,
        enabled: enabled,
      ),
    ],
  );
  final samples = <String, WidgetBuilder>{'long texts': (_) => sample()};
  sizeTests('slider', {...samples, 'disabled': (_) => sample(enabled: false)});
  targetTests('slider', samples);
  contrastTests('slider', samples);

  testWidgets('slider/minus: the sign of a value and of a limit is on the line of its number', (tester) async {
    String loss(double value) => '${value < 0 ? '\u2212' : ''}\$${value.abs().round()}.00';
    for (var width = 220.0; width < 390; width += 4) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: MonoSliderRange(
            label: 'Result',
            initialValue: (start: -3000, end: -200),
            min: -3000,
            max: 5000,
            format: loss,
            minText: 'Not less than ${loss(-3000)}',
            maxText: 'Not less than ${loss(-200)}',
          ),
        ),
        around: const Around(textSize: 1.5),
        settle: false,
      );
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
  });

  test('slider/name: an empty label gives an assertion with a clear text', () {
    final isNameless = throwsA(isA<AssertionError>().having((error) => '${error.message}', 'text', contains('label')));
    const empty = String.fromEnvironment('nothing');
    expect(() => MonoSlider(label: empty.trim(), max: 100), isNameless);
    expect(() => MonoSliderRange(label: empty.trim(), max: 100), isNameless);
  });
}
