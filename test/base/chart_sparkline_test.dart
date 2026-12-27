import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/chart_sparkline.dart';

import '../common/common_tests.dart';

void main() {
  const label = 'Visits increased from 610 to 820';
  final line = find.byType(MonoChartSparkline);
  final drawing = find.descendant(of: line, matching: find.byType(CustomPaint));
  SparklinePainter painter(WidgetTester tester) => tester.widget<CustomPaint>(drawing).painter! as SparklinePainter;
  List<Offset?> points(WidgetTester tester) => painter(tester).pointsIn(tester.getSize(drawing));

  testWidgets('chart/sparkline: a line of 2 px in the first color, with a point of 8 px at the last value', (
    tester,
  ) async {
    await tester.pumpMono(const MonoChartSparkline(label: label, values: [610, 640, 600, 700, 690, 820]));
    expect(tester.getSize(line), const Size(104, 32));
    final color = tester.monoAt(line).color.chartC1;
    expect(
      tester.renderObject(drawing),
      paints
        ..path(color: color, strokeWidth: 2, style: PaintingStyle.stroke)
        ..circle(x: 100, y: 4, radius: 4, color: color),
    );
    // The height goes from the lowest value to the highest value.
    expect(points(tester).map((point) => point!.dy), [
      closeTo(26.9, 0.1),
      closeTo(23.6, 0.1),
      28,
      isNotNull,
      isNotNull,
      4,
    ]);
    expect(find.descendant(of: line, matching: find.byType(Text)), findsNothing);
  });

  testWidgets(
    'chart/sparkline: equal values are at the center, one value is only the point, and no value keeps the size',
    (tester) async {
      await tester.pumpMono(const MonoChartSparkline(label: label, values: [400, 400, 400]));
      expect(points(tester).map((point) => point!.dy), everyElement(16));
      await tester.pumpMono(const MonoChartSparkline(label: label, values: [400]));
      expect(points(tester), [const Offset(100, 16)]);
      expect(tester.renderObject(drawing), paintsExactlyCountTimes(#drawCircle, 1));
      for (final values in [
        <double?>[],
        <double?>[null, null],
        <double?>[double.nan, double.infinity],
      ]) {
        await tester.pumpMono(MonoChartSparkline(label: label, values: values));
        expect(tester.getSize(line), const Size(104, 32));
        expect(tester.renderObject(drawing), paintsNothing);
      }
    },
  );

  testWidgets('chart/sparkline: a missing value makes a gap, and a value between two gaps is a point', (tester) async {
    await tester.pumpMono(const MonoChartSparkline(label: label, values: [1, 2, null, 3, null, 2, 4]));
    final [_, _, gap, alone, ...] = points(tester);
    expect(gap, isNull);
    expect(
      tester.renderObject(drawing),
      paints
        ..circle(x: alone!.dx, y: alone.dy, radius: 2)
        ..path(style: PaintingStyle.stroke)
        ..circle(radius: 4),
    );
  });

  testWidgets('chart/sparkline: a small space makes the line shorter, and very large values give a line', (
    tester,
  ) async {
    await tester.pumpMono(
      const SizedBox(
        width: 60,
        child: MonoChartSparkline(label: label, values: [-1.7e308, 0, 1.7e308]),
      ),
    );
    expect(tester.getSize(line).width, 60);
    expect(points(tester), [const Offset(4, 28), const Offset(30, 16), const Offset(56, 4)]);
    expect(tester.renderObject(drawing), paints..path(strokeWidth: 2));
  });

  testWidgets('chart/direction: in a right-to-left layout, the time goes to the left', (tester) async {
    await tester.pumpMono(
      const MonoChartSparkline(label: label, values: [1, 2]),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(points(tester), [const Offset(100, 28), const Offset(4, 4)]);
  });

  testWidgets('chart/sparkline-name: a screen reader gets one image with the name, and there is no focus stop', (
    tester,
  ) async {
    await tester.pumpMono(const MonoChartSparkline(label: label, values: [1, 2, 3]));
    expect(tester.getSemantics(line), isSemantics(label: label, isImage: true, isFocusable: false));
    expect(tester.spoken(), [label]);
    expect(find.descendant(of: line, matching: find.byType(Focus)), findsNothing);
  });
}
