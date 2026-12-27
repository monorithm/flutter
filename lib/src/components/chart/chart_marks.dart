// The marks of the chart: the marker and the fill of each series. A shape and a fill are a sign of the series that is not a
// color. The numbers are the drawing of the shapes on a grid of 14.
import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';

import 'chart_data.dart';
import 'chart_look.dart';

final List<Path> _shapes = [
  // The circle, also with a hole for Other.
  Path()..addOval(const Rect.fromLTWH(0, 0, 14, 14)),
  // The square.
  Path()..addRRect(RRect.fromLTRBR(0.8, 0.8, 13.2, 13.2, const Radius.circular(2))),
  // The triangle.
  Path()..addPolygon(const [Offset(7, -1.5), Offset(15, 12.5), Offset(-1, 12.5)], true),
  // The diamond.
  Path()..addPolygon(const [Offset(7, -1.5), Offset(15.5, 7), Offset(7, 15.5), Offset(-1.5, 7)], true),
  // The cross.
  (Path()..addPolygon(const [
        Offset(5, -0.5),
        Offset(9, -0.5),
        Offset(9, 5),
        Offset(14.5, 5),
        Offset(14.5, 9),
        Offset(9, 9),
        Offset(9, 14.5),
        Offset(5, 14.5),
        Offset(5, 9),
        Offset(-0.5, 9),
        Offset(-0.5, 5),
        Offset(5, 5),
      ], true))
      .transform(
        (Matrix4.translationValues(7, 7, 0)
              ..rotateZ(math.pi / 4)
              ..translateByDouble(-7, -7, 0, 1))
            .storage,
      ),
];

/// Draws the marker of a series: its shape in its color, with a ring of the surface color. A marker with a [hole] is for
/// Other, and for the last actual point before a projection.
void drawMarker(Canvas canvas, ChartLook look, Offset center, double size, int slot, {bool hole = false}) {
  final color = look.mono.color;
  final scale = size / 14;
  final shape = _shapes[slot == maxSeries ? 0 : slot].transform(
    (Matrix4.translationValues(
      center.dx - size / 2,
      center.dy - size / 2,
      0,
    )..scaleByDouble(scale, scale, 1, 1)).storage,
  );
  canvas
    // Half of the line is below the fill. The other half is the ring.
    ..drawPath(
      shape,
      Paint()
        ..color = color.surface
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2 * look.geometry.markerRing,
    )
    ..drawPath(shape, Paint()..color = look.series(slot));
  if (hole || slot == maxSeries) canvas.drawCircle(center, 3 * scale, Paint()..color = color.surface);
}

/// Draws the fill of a bar, of a part of a bar, or of a key of the legend in [box].
///
/// The first series and Other are solid. The other series have a hatch, dots, the opposite hatch, and a cross hatch, with an
/// outline. A [projected] bar has a dashed outline and no fill. A [thin] bar or a [low] part has no space for an outline and
/// a pattern: its color fills it, or it is one dashed line.
void drawFill(
  Canvas canvas,
  ChartLook look,
  RRect box,
  int slot, {
  bool projected = false,
  bool down = false,
  bool thin = false,
  bool low = false,
}) {
  final geometry = look.geometry;
  final color = look.series(slot);
  if (projected && (thin || low)) {
    final rect = box.outerRect;
    // The first dash is at the value, thus the end of the bar always shows.
    final line = Path();
    if (low) {
      line
        ..moveTo(rect.left, rect.center.dy)
        ..lineTo(rect.right, rect.center.dy);
    } else {
      line
        ..moveTo(rect.center.dx, down ? rect.bottom : rect.top)
        ..lineTo(rect.center.dx, down ? rect.top : rect.bottom);
    }
    canvas
      ..save()
      ..clipRRect(box)
      ..drawPath(
        dashed(line, geometry.projectedDash, geometry.projectedSpace),
        _stroke(color, low ? geometry.lineWidth : 2 * geometry.barMinWidth),
      )
      ..restore();
    return;
  }
  final width = geometry.barOutline;
  if (projected) {
    final outline = Path()..addRRect(box.deflate(width / 2));
    canvas.drawPath(dashed(outline, geometry.projectedDash, geometry.projectedSpace), _stroke(color, width));
    return;
  }
  if (slot == 0 || slot == maxSeries || thin || low) {
    canvas.drawRRect(box, Paint()..color = color);
    return;
  }
  final inner = box.deflate(width);
  canvas
    ..save()
    ..clipRRect(inner);
  _drawPattern(canvas, inner.outerRect, slot, color);
  canvas
    ..restore()
    ..drawRRect(box.deflate(width / 2), _stroke(color, width));
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width;

void _drawPattern(Canvas canvas, Rect box, int slot, Color color) {
  if (box.isEmpty) return;
  canvas.translate(box.left, box.top);
  final (width, height) = (box.width, box.height);
  if (slot == 2) {
    canvas.drawPoints(PointMode.points, [
      for (var y = 3.0; y < height + 1.5; y += 6)
        for (var x = 3.0; x < width + 1.5; x += 6) Offset(x, y),
    ], _stroke(color, 3)..strokeCap = StrokeCap.round);
    return;
  }
  // The lines go through the box at 45 degrees. In the turned axes, the box is between these limits.
  final turn = slot == 3 ? -1 : 1;
  canvas.rotate(turn * math.pi / 4);
  final half = math.sqrt1_2;
  final across = turn > 0 ? (0.0, (width + height) * half) : (-height * half, width * half);
  final along = turn > 0 ? (-width * half, height * half) : (0.0, (width + height) * half);
  final line = slot == 4 ? 2.5 : 5.0;
  List<Offset> lines((double, double) from, (double, double) to, {required bool upright}) => [
    for (var at = (from.$1 / 8).floor() * 8.0 + line / 2; at - line / 2 < from.$2; at += 8) ...[
      upright ? Offset(at, to.$1) : Offset(to.$1, at),
      upright ? Offset(at, to.$2) : Offset(to.$2, at),
    ],
  ];
  canvas.drawPoints(PointMode.lines, [
    ...lines(across, along, upright: true),
    if (slot == 4) ...lines(along, across, upright: false),
  ], _stroke(color, line));
}

/// [path] as dashes of [dash] with a space of [space].
Path dashed(Path path, double dash, double space) {
  final result = Path();
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + space) {
      result.addPath(metric.extractPath(at, math.min(at + dash, metric.length)), Offset.zero);
    }
  }
  return result;
}
