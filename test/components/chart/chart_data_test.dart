import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/src/components/chart/chart_data.dart';
import 'package:monorithm_ui/src/components/chart/chart_motion.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/mono_tester.dart';
import 'chart_samples.dart';

void main() {
  group('chart/value-axis: round steps and the start', () {
    for (final (name, values, zero, ticks) in [
      ('bars start at zero', [32000.0, 56000.0], true, [0, 20000, 40000, 60000]),
      ('a line can start at its lowest value', [22.0, 31.0], false, [22, 24, 26, 28, 30, 32]),
      ('values below zero', [-900.0, 1600.0], true, [-1000, 0, 1000, 2000]),
      ('small values', [0.004, 0.031], true, [0, 0.01, 0.02, 0.03, 0.04]),
    ]) {
      test(name, () {
        final scale = scaleOf(values, zero: zero, range: usualLabels);
        expect(scale.ticks.length, inInclusiveRange(4, 6));
        expect(scale.ticks.map((tick) => (tick * 1e6).round()), ticks.map((tick) => (tick * 1e6).round()));
        final digit = double.parse(scale.step.toStringAsExponential(6).split('e').first);
        expect([1, 2, 5], contains(digit.round()));
        expect(digit, closeTo(digit.roundToDouble(), 1e-6));
      });
    }

    test('each range has the number of labels', () {
      for (final range in [usualLabels, phoneLabels]) {
        for (var high = 0.0011; high < 1e7; high *= 1.37) {
          for (final low in [0.0, -high / 3, -high * 2]) {
            final scale = scaleOf([low, high], zero: true, range: range);
            expect(scale.ticks.length, inInclusiveRange(range.least, range.most), reason: '$low $high $range');
            expect(scale.min, lessThanOrEqualTo(low + scale.step / 1e6));
            expect(scale.max, greaterThanOrEqualTo(high - scale.step / 1e6));
          }
        }
      }
    });
  });

  test('chart/stacked-total: equal sums are equal totals, and zero has no sign', () {
    expect(sumOf([10.10, 20.20]), sumOf([30.30, 0]));
    final zero = sumOf([0.30, -0.10, -0.20]);
    expect(zero, 0);
    expect(zero.isNegative, isFalse);
  });

  test('chart/missing: a value that is not a number is a missing value', () {
    expect(clean(double.nan), isNull);
    expect(clean(double.infinity), isNull);
    expect(clean(1e301), isNull);
    expect(clean(4), 4);
  });

  test('chart/stacked-negative: the parts do not hide each other', () {
    const positions = Positions(
      base: 50,
      series: [
        [30.0],
        [60.0],
        [40.0],
        [null],
        [55.0],
      ],
      ids: ['a', 'b', 'c', 'd', 'e'],
      categories: ['January'],
    );
    final parts = stackOf(positions).map((part) => part.single).toList();
    expect((parts[0].from, parts[0].to), (50, 30));
    expect((parts[1].from, parts[1].to), (50, 60));
    expect((parts[2].from, parts[2].to), (30, 20));
    expect((parts[4].from, parts[4].to), (60, 65));
  });

  test('chart/labels: the names at the ends of the lines do not overlap', () {
    for (final wanted in <List<double>>[
      [100, 101, 102],
      [0, 0, 0, 0],
      [299, 300, 298],
      [10, 10, 290, 291],
    ]) {
      final heights = [for (final _ in wanted) 16.0];
      final places = spread(wanted, heights, 300);
      final shown = [...places]..sort();
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i] - shown[i - 1], greaterThanOrEqualTo(15.99), reason: '$wanted $places');
      }
    }
  });

  group('chart/motion: the positions in each frame', () {
    Positions stack(double? first) => Positions(
      base: 100,
      series: [
        [first],
        [60.0],
        [80.0],
      ],
      ids: const ['a', 'b', 'c'],
      categories: const ['January'],
    );
    const mono = MonoTokens();

    testWidgets('no part hides a different part while a part comes', (tester) async {
      final motion = ChartMotion(vsync: tester, goal: stack(null), isStacked: true, entrance: false);
      addTearDown(motion.dispose);
      await tester.pump(const Duration(seconds: 2));
      motion.goTo(stack(90), stacked: true, height: 300, mono: mono, reduced: false);
      for (final passed in [0, 16, 84, 100]) {
        await tester.pump(Duration(milliseconds: passed));
        final parts = stackOf(motion.positions).map((part) => part.single).toList();
        expect(parts[1].from, parts[0].to);
        expect(parts[2].from, parts[1].to);
      }
      await tester.pumpAndSettle();
      expect(motion.positions.series.first.single, 90);
    });

    testWidgets('chart/motion-reduced: data that changes each half second has no motion', (tester) async {
      final motion = ChartMotion(vsync: tester, goal: stack(50), isStacked: true, entrance: false);
      addTearDown(motion.dispose);
      // The time of a change is the time of its frame, thus the test needs a frame also when it runs alone.
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(seconds: 2));
      motion.goTo(stack(90), stacked: true, height: 300, mono: mono, reduced: false);
      expect(motion.clock.isAnimating, isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      motion.goTo(stack(20), stacked: true, height: 300, mono: mono, reduced: false);
      expect(motion.clock.isAnimating, isFalse);
      expect(motion.positions.series.first.single, 20);
    });

    testWidgets('a change to stacked bars has no motion', (tester) async {
      final motion = ChartMotion(vsync: tester, goal: stack(50), isStacked: false, entrance: false);
      addTearDown(motion.dispose);
      await tester.pump(const Duration(seconds: 2));
      motion.goTo(stack(90), stacked: true, height: 300, mono: mono, reduced: false);
      expect(motion.clock.isAnimating, isFalse);
    });
  });

  testWidgets('chart/motion: the marks start at the baseline one time, in 400 ms or less', (tester) async {
    Widget chart(List<double?> values) => trips(
      variant: MonoChartVariant.bar,
      count: 3,
      series: [MonoChartSeries(label: 'Bus', values: values)],
    );
    await tester.pumpChart(chart([10, 20, 30]), settle: false);
    final start = tester.marks.motion.positions;
    expect(start.series.first, everyElement(start.base));
    await tester.pump(const Duration(milliseconds: 401));
    expect(tester.marks.motion.clock.isAnimating, isFalse);
    expect(tester.marks.motion.positions.series.first, tester.plot.model.positions.series.first);
    // A value that becomes zero moves to the baseline.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpChart(chart([0, 20, 30]), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    var last = tester.marks.motion.positions.series.first.first!;
    expect(last, lessThan(tester.plot.model.positions.base));
    while (tester.marks.motion.clock.isAnimating) {
      await tester.pump(const Duration(milliseconds: 16));
      final next = tester.marks.motion.positions.series.first.first!;
      expect(next, greaterThanOrEqualTo(last));
      last = next;
    }
    await tester.pumpAndSettle();
    expect(tester.marks.motion.positions.series.first.first, tester.plot.model.positions.base);
    // The same values in a new list do not stop a movement.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpChart(chart([30, 20, 30]), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpChart(chart([30, 20, 30]), settle: false);
    expect(tester.marks.motion.clock.isAnimating, isTrue);
    await tester.pumpAndSettle();
    // The view changes, and the marks do not start at the baseline again.
    await tester.tap(viewButton('Table'));
    await tester.pumpAndSettle();
    await tester.tap(viewButton('Chart'));
    await tester.pump();
    expect(tester.marks.motion.clock.isAnimating, isFalse);
  });

  group('chart/motion: a mark starts at its previous value', () {
    testWidgets('when a different series goes away or comes', (tester) async {
      await tester.pumpChart(trips());
      final place = tester.marks.motion.positions.series[1].first!;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpChart(trips(series: const [train]), settle: false);
      expect(tester.marks.motion.positions.series.single.first, closeTo(place, 0.01));
      await tester.pump(const Duration(seconds: 2));
      final before = tester.marks.motion.positions.series.single.first!;
      await tester.pumpChart(trips(), settle: false);
      final now = tester.marks.motion.positions;
      expect(now.series[1].first, closeTo(before, 0.01));
      // A new mark starts at the baseline.
      expect(now.series[0], everyElement(now.base));
    });

    testWidgets('when the first category goes away and a new one comes', (tester) async {
      Widget chart(int from, {bool hasNames = false}) => trips(
        categories: hasNames
            ? MonoChartCategories.names([for (var i = from; i < from + 6; i++) 'Week $i'])
            : MonoChartCategories.dates(days(12).sublist(from, from + 6)),
        series: [
          MonoChartSeries(label: 'Bus', values: [for (var i = from; i < from + 6; i++) 10.0 + 7 * i % 20]),
        ],
      );
      for (final hasNames in [false, true]) {
        await tester.pumpChart(chart(0, hasNames: hasNames));
        await tester.pump(const Duration(seconds: 2));
        final before = tester.marks.motion.positions.series.single;
        await tester.pumpChart(chart(1, hasNames: hasNames), settle: false);
        final now = tester.marks.motion.positions;
        for (var i = 0; i < 5; i++) {
          expect(now.series.single[i], closeTo(before[i + 1]!, 0.01), reason: '$i');
        }
        expect(now.series.single.last, now.base);
        await tester.pump(const Duration(seconds: 2));
      }
    });

    testWidgets('when each category is different, for example in the next year', (tester) async {
      Widget chart(int year, List<double> values) => trips(
        categories: MonoChartCategories.dates([for (var i = 1; i <= 3; i++) DateTime(year, i)]),
        series: [MonoChartSeries(label: 'Bus', values: values)],
      );
      await tester.pumpChart(chart(2025, [10, 20, 30]));
      await tester.pump(const Duration(seconds: 2));
      final before = tester.marks.motion.positions.series.single;
      await tester.pumpChart(chart(2026, [30, 10, 20]), settle: false);
      expect(tester.marks.motion.positions.series.single, before);
    });

    testWidgets('after a change of the names with the same values', (tester) async {
      Widget chart(List<MonoChartSeries> series) => trips(count: 3, series: series);
      const values = [10.0, 20.0, 30.0], others = [30.0, 5.0, 10.0];
      await tester.pumpChart(
        chart(const [MonoChartSeries(label: 'Bus', values: values), MonoChartSeries(label: 'Train', values: others)]),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpChart(
        chart(const [MonoChartSeries(label: 'Train', values: values), MonoChartSeries(label: 'Bus', values: others)]),
      );
      await tester.pump(const Duration(seconds: 2));
      final bus = tester.marks.motion.positions.series[1];
      await tester.pumpChart(chart(const [MonoChartSeries(label: 'Bus', values: values)]), settle: false);
      expect(tester.marks.motion.positions.series.single, bus);
    });
  });

  testWidgets('chart/motion-reduced: the marks show at their values at once', (tester) async {
    const around = Around(reducedMotion: true);
    await tester.pumpChart(trips(), around: around, settle: false);
    expect(tester.marks.motion.clock.isAnimating, isFalse);
    expect(tester.marks.motion.positions.series, tester.plot.model.positions.series);
    await tester.tab(times: 3);
    await tester.type(LogicalKeyboardKey.arrowRight);
    expect(tester.marks.grow.value, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('chart/motion: the chart goes away in the middle of a movement', (tester) async {
    await tester.pumpChart(trips(), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
