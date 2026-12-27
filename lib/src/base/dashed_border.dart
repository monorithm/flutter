import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

/// Paints a dashed border with round corners, because the borders of Flutter have only a solid style.
///
/// A dash is 3 times the width of the line, and a gap is 2 times. The dashes fit the edge exactly, thus there is no
/// half dash at the start.
class DashedBorderPainter extends CustomPainter {
  /// Paints a line of [width] on the inner side of the edge.
  const DashedBorderPainter({required this.color, required this.width, required this.radius});

  /// The color.
  final Color color;

  /// The width of the line.
  final double width;

  /// The radius of the outer edge.
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(width / 2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final PathMetric line in (Path()..addRRect(edge)).computeMetrics()) {
      final count = math.max(1, (line.length / (5 * width)).round());
      final step = line.length / count;
      for (var i = 0; i < count; i++) {
        canvas.drawPath(line.extractPath(i * step, i * step + step * 3 / 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.width != width || oldDelegate.radius != radius;
}
