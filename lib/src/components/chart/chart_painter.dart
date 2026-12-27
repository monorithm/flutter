// The drawing of the plot in three layers: the axes and the grid, the marks (they scroll in a plot with many bars), and the
// texts above the marks.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'chart_data.dart';
import 'chart_layout.dart';
import 'chart_look.dart';
import 'chart_marks.dart';
import 'chart_model.dart';
import 'chart_motion.dart';

/// Makes the mirror image of a place for a right-to-left layout. The text of a label stays as it is.
extension type Mirror._(double? width) {
  /// The mirror of a box of [width].
  Mirror(ChartLook look, double width) : this._(look.isRtl ? width : null);

  /// The place along the axis.
  double x(double x) => width == null ? x : width! - x;

  /// The point.
  Offset point(Offset at) => Offset(x(at.dx), at.dy);

  /// The box.
  Rect rect(Rect box) =>
      width == null ? box : Rect.fromLTRB(width! - box.right, box.top, width! - box.left, box.bottom);

  /// Draws a text at its place.
  void draw(Canvas canvas, PlacedText label) => label.text.paint(canvas, rect(label.rect).topLeft);
}

/// The legend, the title of the axis, the value axis, the grid, and the line of the goal.
class AxisPainter extends CustomPainter {
  /// Draws the axes of [layout].
  const AxisPainter(this.layout);

  /// The layout.
  final PlotLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    final PlotLayout(:look, :model, :plot) = layout;
    final color = look.mono.color;
    final mirror = Mirror(look, size.width);
    for (final item in layout.legend) {
      final key = mirror.rect(item.key);
      if (model.bars) {
        drawFill(canvas, look, RRect.fromRectAndRadius(key, Radius.circular(look.mono.radius.xs)), item.slot);
      } else {
        drawMarker(canvas, look, key.center, key.width, item.slot);
      }
      mirror.draw(canvas, item.name);
    }
    if (layout.axisTitle case final title?) mirror.draw(canvas, title);
    for (final label in layout.ticks) {
      mirror.draw(canvas, label);
    }
    void line(double y, Color color) => canvas.drawRect(
      mirror.rect(Rect.fromLTWH(plot.left, plot.top + y / 100 * plot.height, plot.width, look.geometry.gridWidth)),
      Paint()..color = color,
    );
    for (final tick in model.scale.ticks) {
      line(model.scale.positionOf(tick), tick == 0 ? color.lineStrong : color.lineSubtle);
    }
    if (model.goal case final goal?) line(goal.y, color.fgMuted);
  }

  @override
  bool shouldRepaint(AxisPainter oldDelegate) => oldDelegate.layout != layout;
}

/// The point that the user looks at, and the change of its marker.
@immutable
class PointState {
  /// Makes the state.
  const PointState({this.active, this.before, this.selected, this.ring, this.focused});

  /// The point with the value label.
  final PointAt? active;

  /// The active point before [active]: its marker becomes small again.
  final PointAt? before;

  /// The selected point.
  final PointAt? selected;

  /// The point with the focus ring.
  final PointAt? ring;

  /// The point with the focus, for a screen reader.
  final PointAt? focused;

  @override
  bool operator ==(Object other) =>
      other is PointState &&
      other.active == active &&
      other.before == before &&
      other.selected == selected &&
      other.ring == ring &&
      other.focused == focused;

  @override
  int get hashCode => Object.hash(active, before, selected, ring, focused);
}

/// The lines, the bars, the markers, and the labels of the categories. Each point is a button for a screen reader.
class MarksPainter extends CustomPainter {
  /// Draws the marks of [layout].
  MarksPainter({
    required this.layout,
    required this.motion,
    required this.grow,
    required this.state,
    required this.onPressed,
  }) : super(repaint: Listenable.merge([motion.clock, grow]));

  /// The layout.
  final PlotLayout layout;

  /// The positions in this frame.
  final ChartMotion motion;

  /// The size of the active marker, from 0 for the usual size to 1.
  final Animation<double> grow;

  /// The active point and the selected point.
  final PointState state;

  /// A press of a screen reader on a point.
  final ValueChanged<PointAt> onPressed;

  /// The size of the drawing: the marks with a space around them, and the labels below them.
  static Size sizeOf(PlotLayout layout) =>
      Size(layout.contentWidth + 2 * layout.margin, layout.margin + layout.height - layout.plot.top);

  ChartModel get _model => layout.model;
  ChartLook get _look => layout.look;

  /// The points in the reading order: the categories, and in each category the series.
  Iterable<PointAt> get _points sync* {
    for (var index = 0; index < _model.count; index++) {
      for (var series = 0; series < _model.series.length; series++) {
        if (_model.series[series].values[index] != null) yield (series: series, index: index);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final positions = motion.positions;
    final mirror = Mirror(_look, layout.contentWidth);
    canvas
      ..save()
      ..translate(layout.margin, layout.margin);
    if (_model.bars) {
      _paintBars(canvas, mirror, positions);
    } else {
      _paintLeaders(canvas, mirror, positions);
      _paintLines(canvas, mirror, positions);
      _paintMarkers(canvas, mirror, positions);
    }
    canvas.translate(0, layout.plot.height);
    for (final label in layout.categories) {
      mirror.draw(canvas, label);
    }
    canvas.restore();
  }

  Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width;

  /// The thin lines from the end of a line to its name, when the name is not at the end of the line. A line stops 4 px
  /// before the name.
  void _paintLeaders(Canvas canvas, Mirror mirror, Positions positions) {
    final paint = _line(_look.mono.color.lineStrong, _look.geometry.gridWidth);
    for (final place in layout.namesAt(positions)) {
      if (place == null || !place.moved) continue;
      canvas.drawLine(
        mirror.point(place.end),
        mirror.point(Offset(layout.contentWidth - _look.mono.space.x1, place.y)),
        paint,
      );
    }
  }

  Offset _at(LinePoint point) => Offset(layout.xOf(point.index), point.y / 100 * layout.plot.height);

  void _paintLines(Canvas canvas, Mirror mirror, Positions positions) {
    final geometry = _look.geometry;
    Path path(List<LinePoint> points) => Path()..addPolygon([for (final p in points) mirror.point(_at(p))], false);
    final lines = [for (final ys in positions.series) linesOf(ys, _model.projectedFrom)];
    if (_model.variant == MonoChartVariant.area && lines.isNotEmpty) {
      // The fill is below the first line only, and not below projected values.
      final base = positions.base / 100 * layout.plot.height;
      for (final points in lines.first.actual) {
        canvas.drawPath(
          path(points)
            ..lineTo(mirror.x(layout.xOf(points.last.index)), base)
            ..lineTo(mirror.x(layout.xOf(points.first.index)), base)
            ..close(),
          Paint()..color = _look.mono.color.accentSoft,
        );
      }
    }
    for (final (s, (:actual, :projected)) in lines.indexed) {
      final color = _look.series(_model.series[s].slot);
      for (final points in actual) {
        canvas.drawPath(path(points), _line(color, geometry.lineWidth)..strokeCap = StrokeCap.round);
      }
      for (final points in projected) {
        canvas.drawPath(
          dashed(path(points), geometry.projectedDash, geometry.projectedSpace),
          _line(color, geometry.lineWidth),
        );
      }
    }
    if (state.active case final active?) {
      final x = mirror.x(layout.xOf(active.index));
      canvas.drawPath(
        dashed(
          Path()
            ..moveTo(x, 0)
            ..lineTo(x, layout.plot.height),
          geometry.guideDash,
          geometry.guideDash,
        ),
        _line(_look.mono.color.fgMuted, geometry.gridWidth),
      );
    }
  }

  /// True when the marker of a point shows. With more than eight categories, and when the points are too near to each other,
  /// a marker shows only for the active point, the selected point, the last actual value, the end of a line, and a point
  /// between two gaps.
  bool showsMarker(PointAt at) {
    final geometry = _look.geometry;
    final values = _model.series[at.series].values;
    final isDense = _model.count > 8 || layout.distance < 2 * (geometry.markerSize + geometry.markerRing);
    return !isDense ||
        at == state.active ||
        at == state.selected ||
        at.index == lastIndexOf(values) ||
        at.index == lastIndexOf(values, _model.projectedFrom) ||
        (at.index == 0 || values[at.index - 1] == null) &&
            (at.index == values.length - 1 || values[at.index + 1] == null);
  }

  /// The diameter of the marker of a point.
  double markerSizeOf(PointAt at) {
    final (small, large) = (_look.geometry.markerSize, _look.geometry.markerActiveSize);
    if (at == state.selected) return large;
    if (at == state.active) return small + (large - small) * grow.value;
    return at == state.before ? large - (large - small) * grow.value : small;
  }

  void _paintMarkers(Canvas canvas, Mirror mirror, Positions positions) {
    final active = state.active;
    // One series has its value and its category at the last actual point. This point is a ring.
    final now = _model.lastActual;
    void marker(PointAt at) {
      if (!showsMarker(at)) return;
      final y = positions.series[at.series][at.index]! / 100 * layout.plot.height;
      final center = mirror.point(Offset(layout.xOf(at.index), y));
      final size = markerSizeOf(at);
      drawMarker(canvas, _look, center, size, _model.series[at.series].slot, hole: at.index == now);
      _paintRings(
        canvas,
        RRect.fromRectAndRadius(Rect.fromCircle(center: center, radius: size / 2), Radius.circular(size / 2)),
        at,
        isRound: true,
      );
    }

    for (final at in _points) {
      if (at != active) marker(at);
    }
    if (active != null) marker(active);
  }

  /// The space between a mark and its focus ring. The ring of the selected point is between them.
  double _focusSpace(PointAt at) =>
      _look.mono.focus.ringOffset +
      switch (at) {
        _ when at == state.selected => 2 * _look.geometry.markerRing,
        _ when at == state.active && _model.bars => _look.geometry.markerRing,
        _ => 0,
      };

  /// The ring of the selected point, with 2 px of the surface before it, and the focus ring.
  void _paintRings(Canvas canvas, RRect mark, PointAt at, {bool isRound = false}) {
    final width = _look.geometry.markerRing;
    if (at == state.selected) {
      final ring = mark.outerRect.inflate(1.5 * width);
      canvas.drawRRect(
        isRound
            ? mark.inflate(1.5 * width)
            : RRect.fromRectAndRadius(ring, Radius.circular(_look.mono.radius.sm - width / 2)),
        _line(_look.mono.color.fgStrong, width),
      );
    }
    if (at == state.ring) {
      final focus = _look.mono.focus;
      canvas.drawRRect(
        mark.inflate(_focusSpace(at) + focus.ringWidth / 2),
        _line(_look.mono.color.ring, focus.ringWidth),
      );
    }
  }

  void _paintBars(Canvas canvas, Mirror mirror, Positions positions) {
    final active = state.active, selected = state.selected;
    final parts = _model.stacked ? stackOf(positions) : null;
    void bar(PointAt at) {
      if (_model.valueAt(at) == null) return;
      final box = parts == null ? _barOf(at, positions) : _partOf(at, positions, parts);
      if (box == null) {
        // A value of zero has no bar. The two rings still show its place.
        final y = (parts == null ? positions.base : parts[at.series][at.index].to) / 100 * layout.plot.height;
        final column = layout.columnOf(at);
        final place = mirror.rect(Rect.fromLTRB(column.left, y, column.right, y));
        _paintRings(canvas, RRect.fromRectAndCorners(place), at);
        return;
      }
      final rect = mirror.rect(box.rect);
      final corner = Radius.circular(_look.mono.radius.xs);
      RRect shape(Rect rect) => RRect.fromRectAndCorners(
        rect,
        topLeft: box.isEnd && !box.down ? corner : Radius.zero,
        topRight: box.isEnd && !box.down ? corner : Radius.zero,
        bottomLeft: box.isEnd && box.down ? corner : Radius.zero,
        bottomRight: box.isEnd && box.down ? corner : Radius.zero,
      );
      final isActive = at == active && at != selected;
      if (parts != null && (at == active || at == selected)) {
        // The surface color around the part. Thus a ring is not on the color of a different part.
        final space = at == state.ring
            ? _focusSpace(at) + _look.mono.focus.ringWidth + _look.geometry.markerRing
            : 2 * _look.geometry.markerRing;
        canvas.drawRect(rect.inflate(space), Paint()..color = _look.mono.color.surface);
      }
      drawFill(
        canvas,
        _look,
        // The active bar is 2 px larger at each side.
        shape(isActive ? rect.inflate(_look.geometry.markerRing) : rect),
        _model.series[at.series].slot,
        projected: at.index >= _model.projectedFrom,
        down: box.down,
        thin: layout.isThin,
        low: parts != null && _isLow(at),
      );
      _paintRings(canvas, shape(rect), at);
    }

    for (final at in _points) {
      if (at != active && at != selected) bar(at);
    }
    if (selected != null && selected != active) bar(selected);
    if (active != null) bar(active);
  }

  /// A part with less than 4 px has no space for a pattern. Its final height counts, not its height in the motion.
  bool _isLow(PointAt at) => layout.targetOf(at).height < layout.smallest;

  /// The box of a bar. Null: the bar has no height, because its value is zero.
  ({Rect rect, bool down, bool isEnd})? _barOf(PointAt at, Positions positions) {
    final px = layout.plot.height / 100;
    final y = positions.series[at.series][at.index]! * px, base = positions.base * px;
    if (y == base) return null;
    final down = y > base;
    // An outline is higher than a very small value: it then goes in the direction of the value.
    final slot = _model.series[at.series].slot;
    final isPlain = layout.isThin || (slot == 0 || slot == maxSeries) && at.index < _model.projectedFrom;
    final height = math.max((y - base).abs(), isPlain ? 1.0 : 2 * _look.geometry.barOutline);
    final column = layout.columnOf(at);
    final rect = Rect.fromLTWH(column.left, down ? base : base - height, column.width, height);
    return (rect: rect, down: down, isEnd: true);
  }

  /// The box of a part of a stacked bar, with a space of 2 px to the part before it and a height of 1 px or more.
  ({Rect rect, bool down, bool isEnd})? _partOf(PointAt at, Positions positions, List<List<PartPlace>> parts) {
    final px = layout.plot.height / 100;
    final (from: start, to: stop) = parts[at.series][at.index];
    if (start == stop) return null;
    final down = stop > start;
    final (from, to) = (start * px, stop * px);
    final full = (to - from).abs();
    final gap = start == positions.base ? 0.0 : math.min(_look.geometry.stackGap, math.max(full - 1, 0));
    final height = math.max(full - gap, 1.0);
    final column = layout.columnOf(at);
    final rect = Rect.fromLTWH(column.left, down ? to - height : to, column.width, height);
    final isEnd = !parts
        .skip(at.series + 1)
        .any(
          (other) => other[at.index].to != other[at.index].from && (other[at.index].to > other[at.index].from) == down,
        );
    return (rect: rect, down: down, isEnd: isEnd);
  }

  @override
  bool shouldRepaint(MarksPainter oldDelegate) => oldDelegate.layout != layout || oldDelegate.state != state;

  @override
  bool shouldRebuildSemantics(MarksPainter oldDelegate) => shouldRepaint(oldDelegate);

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final mirror = Mirror(_look, layout.contentWidth);
    final shift = Offset(layout.margin, layout.margin);
    return [
      for (final (order, at) in _points.indexed)
        CustomPainterSemantics(
          key: ValueKey(at),
          rect: _semanticsOf(mirror.rect(layout.targetOf(at))).shift(shift),
          properties: SemanticsProperties(
            label: _model.nameOf(at),
            // The value label tells the change and the total. They are the description of the active point.
            hint: at == state.active ? _descriptionOf(at) : null,
            button: true,
            enabled: true,
            selected: at == state.selected,
            focused: at == state.focused,
            textDirection: _look.direction,
            sortKey: OrdinalSortKey(order.toDouble()),
            onTap: () => onPressed(at),
          ),
        ),
    ];
  };

  /// A part with the value zero has no height. A screen reader does not find a point with an empty box.
  static Rect _semanticsOf(Rect target) =>
      target.height >= 1 ? target : Rect.fromCenter(center: target.center, width: target.width, height: 1);

  String? _descriptionOf(PointAt at) {
    final total = _model.totals?[at.index];
    final parts = [?_model.changeOf(at), if (total != null) '${_model.texts.total} ${_model.text(total)}'];
    return parts.isEmpty ? null : parts.reduce(_model.texts.words.commonJoin);
  }
}

/// The texts above the marks: the goal, the last actual value, the label of the projected values, and the names of the
/// lines. In a plot that scrolls, they stay in the part that shows.
class TextsPainter extends CustomPainter {
  /// Draws the texts of [layout].
  TextsPainter({required this.layout, required this.motion, required this.scroll, required this.showsLast})
    : super(repaint: Listenable.merge([motion.clock, scroll]));

  /// The layout.
  final PlotLayout layout;

  /// The positions in this frame.
  final ChartMotion motion;

  /// The scroll position of the plot.
  final ScrollController scroll;

  /// The text of the last actual value shows until a point is active.
  final bool showsLast;

  @override
  void paint(Canvas canvas, Size size) {
    final PlotLayout(:look, :plot, :names) = layout;
    final mirror = Mirror(look, size.width);
    if (layout.projected case final label?) {
      if (layout.projectedAt(offsetOf(scroll)) case final place?) {
        mirror.draw(canvas, (text: label, rect: place.shift(Offset(plot.left, 0))));
      }
    }
    if (layout.goalText case final text?) {
      final place = layout.goalRect!.shift(plot.topLeft);
      if (layout.model.bars) canvas.drawRect(mirror.rect(place), Paint()..color = look.mono.color.surface);
      mirror.draw(canvas, (text: text, rect: place));
    }
    if (layout.lastText case final text? when showsLast) {
      mirror.draw(canvas, (text: text, rect: layout.lastRect!.shift(plot.topLeft)));
    }
    final places = layout.namesAt(motion.positions);
    for (final (s, name) in names.indexed) {
      final y = places[s]?.y;
      if (y == null) continue;
      mirror.draw(canvas, (text: name, rect: Offset(plot.right, plot.top + y - name.height / 2) & name.size));
    }
  }

  @override
  bool shouldRepaint(TextsPainter oldDelegate) =>
      oldDelegate.layout != layout || oldDelegate.scroll != scroll || oldDelegate.showsLast != showsLast;
}

/// The distance that the plot scrolled from its start.
double offsetOf(ScrollController scroll) =>
    scroll.hasClients && scroll.position.hasPixels ? math.max(scroll.offset, 0) : 0;
