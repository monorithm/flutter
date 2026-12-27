import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/value_track.dart';
import 'package:monorithm_ui/src/components/meter/meter.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';

void main() {
  testWidgets('meter: the minus sign stays on the line of its number', (tester) async {
    const text = 'The refund of the order is \u2212\$300.00 today';
    for (var width = 200.0; width < 390; width += 5) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: const MonoMeter(label: text, value: 3, max: 10),
        ),
        settle: false,
      );
      expect(find.text(text), findsWidgets);
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
  });

  // n/a meter/forced-colors: Flutter has no forced colors.
  // n/a meter/print: Flutter does not print widgets.
  // n/a meter/watch: a watch is out of the scope of this package.

  Finder meter() => find.byType(MonoMeter);
  Finder track() => find.byType(ValueTrack);

  ({double start, double end, Color fill, Color track}) look(WidgetTester tester) {
    final canvas = _Canvas();
    final box = tester.renderObject<RenderCustomPaint>(
      find.descendant(of: track(), matching: find.byType(CustomPaint)),
    );
    box.painter!.paint(canvas, box.size);
    final (rect, paint) = canvas.shapes.last;
    return (
      start: rect.left / box.size.width,
      end: rect.right / box.size.width,
      fill: paint.color,
      track: canvas.shapes.first.$2.color,
    );
  }

  testWidgets('meter/role meter/name meter/value-text: one node with the name and the value in words', (tester) async {
    await tester.pumpMono(
      const MonoMeter(label: 'Steps today', value: 8420, max: 10000, valueText: '8,420 of 10,000 steps'),
    );
    final data = tester.semanticsOf(meter());
    expect((data.label, data.value), ('Steps today', '8,420 of 10,000 steps'));
    expect(data.role, SemanticsRole.none);
    expect(find.text('8,420 of 10,000 steps'), findsOneWidget);
    await tester.pumpMono(const MonoMeter(label: 'Steps today', value: 8420, max: 10000));
    expect(tester.semanticsOf(meter()).value, '8,420 of 10,000');
  });

  testWidgets('meter/role: a minimum that is not 0 is in the words for a screen reader', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Temperature', value: 36.5, min: 35, max: 42));
    expect(tester.semanticsOf(meter()).value, '36.5 of 42, minimum 35');
    expect(find.text('36.5 of 42'), findsOneWidget);
    expect(look(tester).end, closeTo(1.5 / 7, 0.001));
  });

  testWidgets('meter/minus: a true minus sign, and none for zero', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Balance', value: -120, min: -200, max: 500));
    expect(find.text('\u2212120 of 500'), findsOneWidget);
    expect(tester.semanticsOf(meter()).value, '\u2212120 of 500, minimum \u2212200');
    for (final zero in [-0.0, -0.0001]) {
      await tester.pumpMono(MonoMeter(label: 'Balance', value: zero, max: 500));
      expect(find.text('0 of 500'), findsOneWidget, reason: '$zero');
    }
    await tester.pumpMono(MonoMeter(label: 'Balance', value: -1, max: 5, format: (value) => '- $value'));
    expect(find.text('- -1.0 of - 5.0'), findsOneWidget);
  });

  testWidgets('meter/bar meter/label meter/density: the sizes and the colors', (tester) async {
    for (final density in MonoDensity.values) {
      await tester.pumpMono(
        const MonoMeter(label: 'Steps today', value: 5000, max: 10000),
        around: Around(density: density),
      );
      final mono = tester.monoAt(meter());
      final label = tester.getRect(find.text('Steps today'));
      final value = tester.getRect(find.text('5,000 of 10,000'));
      final line = tester.getRect(track());
      expect(line.height, 6);
      expect(line.top - label.bottom, 8);
      expect((label.left, value.right), (line.left, line.right));
      TextStyle style(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
      for (final text in ['Steps today', '5,000 of 10,000']) {
        expect(style(text).fontSize, density == MonoDensity.pointer ? 13 : 14);
      }
      expect(style('5,000 of 10,000').fontFeatures, const [FontFeature.tabularFigures()]);
      expect(look(tester).fill, isSameColorAs(mono.color.accent));
      expect(look(tester).track, isSameColorAs(mono.color.selected));
    }
  });

  testWidgets('meter/label: the value goes to the next line, and no text is cut', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        const MonoMeter(
          label: 'Steps of the last seven days',
          value: 84200,
          max: 100000,
          valueText: '84,200 of 100,000 steps',
        ),
        around: Around(textSize: 2, direction: direction),
      );
      final label = tester.getRect(find.text('Steps of the last seven days'));
      final value = tester.getRect(find.text('84,200 of 100,000 steps'));
      expect(value.top, greaterThanOrEqualTo(label.bottom));
      final line = tester.getRect(track());
      expect(line.top, greaterThan(value.bottom));
      expect(direction == TextDirection.ltr ? value.left - line.left : line.right - value.right, 0);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('meter/width: the full width, the free width in a row, and never a width of 0', (tester) async {
    for (final variant in MonoMeterVariant.values) {
      final one = MonoMeter(label: 'Steps', value: 5, max: 10, variant: variant);
      await tester.pumpMono(Column(mainAxisSize: MainAxisSize.min, children: [one]));
      expect(tester.getSize(track()).width, 390);
      await tester.pumpMono(
        Row(
          children: [
            const SizedBox(width: 90),
            Expanded(child: one),
          ],
        ),
      );
      expect(tester.getSize(track()).width, 300);
      await tester.pumpMono(Row(children: [const SizedBox(width: 90), one]));
      expect(tester.getSize(track()).width, greaterThan(100));
      await tester.pumpMono(
        Center(
          child: IntrinsicHeight(child: SizedBox(width: 200, child: one)),
        ),
      );
      expect(tester.getSize(track()).width, 200);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('meter/value-sign meter/above-goal: the fill has the part of the goal, and stays in the track', (
    tester,
  ) async {
    for (final (value, end, text) in [
      (6400.0, 0.64, '6,400 of 10,000'),
      (12000.0, 1.0, '12,000 of 10,000'),
      (-50.0, 0.0, '\u221250 of 10,000'),
    ]) {
      await tester.pumpMono(MonoMeter(label: 'Steps', value: value, max: 10000));
      expect(find.text(text), findsOneWidget);
      if (end == 0) {
        expect(look(tester).end, lessThanOrEqualTo(0.001));
      } else {
        expect(look(tester).end, closeTo(end, 0.001));
      }
    }
  });

  testWidgets('meter/no-goal: with no correct goal, only the label and the value', (tester) async {
    for (final max in [null, 0.0, -5.0, double.nan, double.infinity]) {
      await tester.pumpMono(
        MonoMeter(
          label: 'Steps on Sunday',
          value: 3120,
          max: max,
          valueText: max == null ? '3,120 steps' : '3,120 of 0 steps',
        ),
      );
      expect(track(), findsNothing);
      expect(find.text(max == null ? '3,120 steps' : '3,120'), findsOneWidget, reason: '$max');
      await tester.pumpMono(MonoMeter(label: 'Steps on Sunday', value: 3120, max: max));
      expect(find.text('3,120'), findsOneWidget, reason: '$max');
      final data = tester.semanticsOf(meter());
      expect((data.label, data.value), ('Steps on Sunday', '3,120'));
      await tester.pumpMono(MonoMeter(label: 'Steps', value: 3120, max: max, variant: MonoMeterVariant.bar));
      expect(tester.spoken(), isEmpty);
      expect(tester.getSize(meter()).height, 0);
    }
  });

  testWidgets('meter/no-value: a value that is not a number shows only the label', (tester) async {
    for (final value in [double.nan, double.infinity, double.negativeInfinity]) {
      await tester.pumpMono(MonoMeter(label: 'Heart rate', value: value, max: 200));
      expect(track(), findsNothing);
      expect(tester.widgetList<Text>(find.byType(Text)).map((text) => text.data), ['Heart rate']);
      expect(tester.spoken(), ['Heart rate']);
      await tester.pumpMono(MonoMeter(label: 'Heart rate', value: value, max: 200, variant: MonoMeterVariant.bar));
      expect(tester.spoken(), isEmpty);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('meter/only-bar: no text shows, and a screen reader gets the three', (tester) async {
    await tester.pumpMono(
      const MonoMeter(
        label: 'Steps today',
        value: 8420,
        max: 10000,
        valueText: '8,420 of 10,000 steps',
        variant: MonoMeterVariant.bar,
      ),
    );
    expect(find.byType(Text), findsNothing);
    expect(tester.getSize(meter()).height, 6);
    final data = tester.semanticsOf(meter());
    expect((data.label, data.value), ('Steps today', '8,420 of 10,000 steps'));
  });

  testWidgets('meter/locale: the digits and the separators of the locale', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Steps', value: 8420, max: 10000, locale: Locale('de')));
    expect(find.text('8.420 of 10.000'), findsOneWidget);
    await tester.pumpMono(
      const MonoMeter(label: 'Steps', value: 8420, max: 10000),
      around: const Around(locale: Locale('ar', 'EG'), direction: TextDirection.rtl),
    );
    expect(find.textContaining('\u0668'), findsOneWidget);
  });

  testWidgets('meter/direction: from right to left, the fill and the label start at the right', (tester) async {
    await tester.pumpMono(
      const MonoMeter(label: 'Steps', value: 2500, max: 10000),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(look(tester).start, closeTo(0.75, 0.001));
    expect(look(tester).end, 1);
    expect(tester.getRect(find.text('Steps')).right, tester.getRect(track()).right);
    expect(tester.getRect(find.text('2,500 of 10,000')).left, tester.getRect(track()).left);
  });

  testWidgets('meter/motion: the fill moves to a larger and to a smaller value; reduced motion sets it', (
    tester,
  ) async {
    Future<void> show(double value, {bool reduced = false}) => tester.pumpMono(
      MonoMeter(label: 'Steps', value: value, max: 100),
      around: Around(reducedMotion: reduced),
      settle: false,
    );
    await show(20);
    for (final (from, to) in [(0.2, 80.0), (0.8, 30.0)]) {
      await show(to);
      final size = tester.getSize(meter());
      await tester.pump(const Duration(milliseconds: 60));
      final (low, high) = from < to / 100 ? (from, to / 100) : (to / 100, from);
      expect(look(tester).end, inExclusiveRange(low, high));
      expect(tester.getSize(meter()), size);
      await tester.pumpAndSettle();
      expect(look(tester).end, closeTo(to / 100, 0.001));
    }
    await show(90, reduced: true);
    expect(look(tester).end, closeTo(0.9, 0.001));
  });

  testWidgets('meter/static meter/quiet meter/no-direct-feedback: no focus, no action, no live region, no moment', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final value in [10.0, 60.0]) {
      final moments = await tester.pumpMono(MonoMeter(label: 'Steps', value: value, max: 100));
      await tester.tap(meter());
      await tester.tab();
      expect(FocusManager.instance.primaryFocus is FocusScopeNode, isTrue);
      expect(moments, isEmpty);
      final data = tester.semanticsOf(meter());
      expect(data.flagsCollection.isLiveRegion, isFalse);
      expect(data.actions, 0);
    }
    expect(calls.where((call) => call.startsWith('Haptic') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('it goes away in the middle of a motion', (tester) async {
    await tester.pumpMono(const MonoMeter(label: 'Steps', value: 10, max: 100));
    await tester.pumpMono(const MonoMeter(label: 'Steps', value: 90, max: 100), settle: false);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpMono(const MonoMeter(label: 'Steps', value: 90));
    expect(tester.takeException(), isNull);
  });

  final samples = <String, WidgetBuilder>{
    'full': (context) => const MonoMeter(
      label: 'Steps of the last seven days',
      value: 84200,
      max: 100000,
      valueText: '84,200 of 100,000 steps',
    ),
    'bar': (context) => const MonoMeter(label: 'Steps', value: 84, max: 100, variant: MonoMeterVariant.bar),
    'no goal': (context) => const MonoMeter(label: 'Steps on Sunday', value: 3120),
  };
  sizeTests('meter', samples);
  contrastTests('meter', samples);
}

/// Keeps the shapes that a painter draws.
class _Canvas extends Fake implements Canvas {
  final List<(RRect, Paint)> shapes = [];

  @override
  void save() {}
  @override
  void restore() {}
  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) {}
  @override
  void drawRect(Rect rect, Paint paint) => shapes.add((RRect.fromRectAndRadius(rect, Radius.zero), Paint.from(paint)));
  @override
  void drawRRect(RRect rrect, Paint paint) => shapes.add((rrect, Paint.from(paint)));
}
