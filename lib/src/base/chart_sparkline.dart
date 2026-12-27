import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';

/// A small line with no axis, next to a value: it shows only the trend.
///
/// A screen reader reads it as one image with the name [label]. Thus the exact values are in the text next to it, or in a
/// table. The default size is 104 x 32 px. In a smaller space, the line becomes shorter. For a different size, put it in a
/// `SizedBox`.
///
/// ```dart
/// MonoChartSparkline(
///   label: 'Visits increased from 610 to 820 in the last 30 days',
///   values: [610, 640, null, 700, 690, 820],
/// )
/// ```
class MonoChartSparkline extends StatelessWidget {
  /// Makes the line of [values].
  const MonoChartSparkline({super.key, required this.label, required this.values});

  /// The summary of the trend, for example "Visits increased from 610 to 820 in the last 30 days".
  final String label;

  /// The values in the order of time. Null is a missing value: the line has a gap. With no value, the place stays empty.
  final List<double?> values;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    return Semantics(
      container: true,
      image: true,
      label: label,
      child: CustomPaint(
        size: Size(geometry.sparklineWidth, geometry.sparklineHeight),
        painter: SparklinePainter(
          values: values,
          color: mono.color.chartC1,
          lineWidth: geometry.lineWidth,
          dot: geometry.sparklineDot,
          direction: Directionality.of(context),
        ),
      ),
    );
  }
}

/// The drawing of a [MonoChartSparkline].
class SparklinePainter extends CustomPainter {
  /// Draws [values].
  SparklinePainter({
    required List<double?> values,
    required this.color,
    required this.lineWidth,
    required this.dot,
    required this.direction,
  }) : values = [for (final value in values) value != null && value.isFinite ? value : null];

  /// The values. A value that is not a number is a missing value.
  final List<double?> values;

  /// The color of the line.
  final Color color;

  /// The width of the line. It does not change with the size of the box.
  final double lineWidth;

  /// The diameter of the point at the last value.
  final double dot;

  /// The time goes in this direction.
  final TextDirection direction;

  /// The place of each value in a box of [size]. No part of the drawing is out of the box.
  List<Offset?> pointsIn(Size size) {
    final box = (Offset.zero & size).deflate(dot / 2);
    double? low, high;
    for (final value in values.nonNulls) {
      if (low == null || value < low) low = value;
      if (high == null || value > high) high = value;
    }
    // Two divisions: the difference of two very large values is infinite.
    double part(double value) => high! > low! ? (high / 2 - value / 2) / (high / 2 - low / 2) : 0.5;
    return [
      for (final (index, value) in values.indexed)
        if (value == null)
          null
        else
          Offset(
            // One value is the last value, thus it is at the end.
            switch ((values.length > 1 ? index / (values.length - 1) : 1.0, direction)) {
              (final at, TextDirection.ltr) => box.left + at * box.width,
              (final at, TextDirection.rtl) => box.right - at * box.width,
            },
            box.top + part(value) * box.height,
          ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < dot || size.height < dot) return;
    final points = pointsIn(size);
    final last = points.nonNulls.lastOrNull;
    if (last == null) return;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    final line = Path();
    for (final (index, point) in points.indexed) {
      if (point == null) continue;
      final before = index > 0 ? points[index - 1] : null;
      final after = index + 1 < points.length ? points[index + 1] : null;
      if (before != null) {
        line.lineTo(point.dx, point.dy);
      } else if (after != null) {
        line.moveTo(point.dx, point.dy);
      } else if (point != last) {
        // A value between two gaps has no line. Its point has two times the width of the line.
        canvas.drawCircle(point, lineWidth, fill);
      }
    }
    canvas
      ..drawPath(line, stroke)
      ..drawCircle(last, dot / 2, fill);
  }

  @override
  bool shouldRepaint(SparklinePainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      oldDelegate.color != color ||
      oldDelegate.lineWidth != lineWidth ||
      oldDelegate.dot != dot ||
      oldDelegate.direction != direction;
}
