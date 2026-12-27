// The places of the two texts in the plot: the text of the goal, and the text of the last actual value. When the usual
// places are not free, the two get the places with the most space. The functions are pure.
import 'dart:math' as math;
import 'dart:ui';

import 'chart_data.dart';
import 'chart_layout.dart';

/// The text of the goal: above or below its line, at the start side or at the end side.
typedef _Goal = ({bool above, bool atEnd});

/// The side of the last actual point: the text ends at the point, has its center there, or starts there.
enum _Side { before, after, center }

/// The text of the last actual value: above or below its point, at one of the sides.
typedef _Last = ({bool above, _Side side});

/// The vertical part that a line or a text has in the width of a box.
typedef _Part = ({double top, double bottom});

/// The cost of a text with a line through it. The text goes nearly always to a place that is farther from its point.
const double crossedCost = 300;

/// The places of the two texts, from the start and from the top edge of the plot, and their cost: zero for the usual places,
/// and [crossedCost] or more when a line goes through a text, or when a text goes out of the plot.
({Rect? goal, Rect? last, double cost}) placesOf(PlotLayout layout) {
  final PlotLayout(:model, :look) = layout;
  final space = look.mono.space;
  final size = layout.plot.size;
  final (goal, index) = (model.goal, model.lastActual);
  final near = space.x1, reach = look.geometry.markerActiveSize / 2 + near;
  final (goalSize, lastSize) = (layout.goalText?.size, layout.lastText?.size);
  if (size.isEmpty) return (goal: null, last: null, cost: 0);
  final px = size.height / 100;
  final goalY = goal == null ? null : goal.y * px;
  final point = index < 0 ? Offset.zero : Offset(layout.xOf(index), model.positions.series.first[index]! * px);
  final lines = model.bars
      ? const <List<Offset>>[]
      : [
          for (final ys in model.positions.series)
            for (final line in linesOf(ys, ys.length).actual)
              [for (final p in line) Offset(layout.xOf(p.index), p.y * px)],
        ];
  // The space between a text and the center of a line. A line with a marker at each point needs more.
  final room = (layout.isDense ? look.geometry.lineWidth : look.geometry.markerSize) / 2 + space.x05;

  Rect? goalBox(_Goal? place) {
    if (place == null || goalSize == null || goalY == null) return null;
    final top = place.above ? goalY - near - goalSize.height : goalY + near;
    return Offset(place.atEnd ? size.width - goalSize.width : 0, top) & goalSize;
  }

  Rect? lastBox(_Last? place) {
    if (place == null || lastSize == null) return null;
    final top = place.above ? point.dy - reach - lastSize.height : point.dy + reach;
    final left =
        point.dx -
        switch (place.side) {
          _Side.before => lastSize.width,
          _Side.center => lastSize.width / 2,
          _Side.after => 0,
        };
    return Offset(left.clamp(0, math.max(size.width - lastSize.width, 0)).toDouble(), top) & lastSize;
  }

  /// The lines of the values in the width of [box], with the space around them.
  List<_Part> linesAt(Rect? box) => [
    if (box != null)
      for (final points in lines)
        if (_partOf(points, box.left - room, box.right + room) case final part?)
          (top: part.top - room, bottom: part.bottom + room),
  ];

  /// The text of the goal with a space around it, when it is in the width of [box].
  List<_Part> goalAt(Rect? box, Rect? goal) => [
    if (box != null && goal != null && box.left < goal.right + near && goal.left < box.right + near)
      (top: goal.top - near, bottom: goal.bottom + near),
  ];
  // The line of the goal goes through the full width of the plot.
  final goalLine = [if (goalY != null) (top: goalY, bottom: goalY)];

  double outOf(Rect? box) => box == null ? 0 : math.max(-box.top, 0) + math.max(box.bottom - size.height, 0);

  final usualGoal = goalSize == null ? null : _usualGoal(layout);
  final usualLast = lastSize == null ? null : _usualLast(layout, index);
  final a = goalBox(usualGoal), b = lastBox(usualLast);
  final isOn = _isOn(a, linesAt(a)) || _isOn(b, [...linesAt(b), ...goalLine, ...goalAt(b, a)]);
  if (!isOn && outOf(a) == 0 && outOf(b) == 0) return (goal: a, last: b, cost: 0);

  /// The places of the last value next to the text of the goal at [goal], with their costs.
  Iterable<({Rect? box, double cost})> lastPlaces(Rect? goal) sync* {
    if (usualLast == null) {
      yield (box: null, cost: 0);
      return;
    }
    for (final above in [true, false]) {
      for (final side in _Side.values) {
        final start = lastBox((above: above, side: side))!;
        final texts = goalAt(start, goal), all = [...texts, ...goalLine, ...linesAt(start)];
        // The text moves away from its point until it is free. With no space there, it only leaves the text of the goal.
        for (final parts in [all, texts]) {
          final box = _pushed(start, parts, above: above);
          final cost = (box.top - start.top).abs() + 1000 * outOf(box) + (_isOn(box, all) ? crossedCost : 0);
          yield (box: box, cost: cost + (above == usualLast.above ? 0 : 4) + (side == usualLast.side ? 0 : 1));
        }
      }
    }
  }

  // A text out of the plot costs the most, then a line through a text, then a text that is far from its point. Between equal
  // pairs, the usual place stays.
  var best = (goal: a, last: b, cost: double.infinity);
  for (final place in <_Goal?>[
    if (usualGoal == null)
      null
    else
      for (final above in [true, false])
        for (final atEnd in [true, false]) (above: above, atEnd: atEnd),
  ]) {
    final box = goalBox(place);
    var own = 1000 * outOf(box) + (_isOn(box, linesAt(box)) ? crossedCost : 0);
    if (place != null && usualGoal != null) {
      own += (place.above == usualGoal.above ? 0 : 2) + (place.atEnd == usualGoal.atEnd ? 0 : 3);
    }
    for (final last in lastPlaces(box)) {
      if (own + last.cost < best.cost) best = (goal: box, last: last.box, cost: own + last.cost);
    }
  }
  return best;
}

/// True when [box] is on one of [parts].
bool _isOn(Rect? box, List<_Part> parts) =>
    box != null && parts.any((part) => part.top < box.bottom - 0.01 && part.bottom > box.top + 0.01);

/// [box] after it moved up or down until it is on none of [parts].
Rect _pushed(Rect box, List<_Part> parts, {required bool above}) {
  // The nearest part is the first one: the box never comes back to a part that it passed.
  final way = [...parts]..sort((a, b) => above ? b.bottom.compareTo(a.bottom) : a.top.compareTo(b.top));
  return way.fold(
    box,
    (at, part) => _isOn(at, [part]) ? at.translate(0, above ? part.top - at.bottom : part.bottom - at.top) : at,
  );
}

/// The usual place of the text of the goal: at the end side above the line. It goes below the line when there is no space
/// above it, and to the start side when the values at the end are too near to it.
_Goal _usualGoal(PlotLayout layout) {
  final model = layout.model;
  final y = model.goal!.y;
  final above = y >= 10;
  // The center of the text, and the distance of the values from it, in percent of the plot.
  final center = above ? y - 4 : y + 4;
  final count = model.count, third = (count / 3).ceil();
  double distance(int from, int to) => lowest([
    for (final s in model.series.indexed)
      for (var i = math.max(from, 0); i < to; i++)
        if (s.$2.values[i] != null)
          if (model.endOf((series: s.$1, index: i)) case final end)
            model.bars ? math.max(end - center, 0) : (end - center).abs(),
  ]);
  final end = distance(count - third, count);
  return (above: above, atEnd: end >= 8 || distance(0, math.min(third, count)) <= end);
}

/// The usual place of the text of the last actual value: at the side of the point where the line does not go.
_Last _usualLast(PlotLayout layout, int index) {
  final model = layout.model;
  final ys = model.positions.series.first;
  final y = ys[index]!;
  bool isHigher(int i) => i >= 0 && i < ys.length && (ys[i] ?? y) < y;
  final before = isHigher(index - 1), after = isHigher(index + 1);
  final goal = model.goal;
  final nearGoal = goal != null && goal.y < y && y - goal.y < 14;
  final above = y >= 14 && !nearGoal && !(before && after);
  // Above a line that goes up, the text ends at the point. Below it, the text starts at the point.
  return (
    above: above,
    side: before == after
        ? _Side.center
        : after == above
        ? _Side.before
        : _Side.after,
  );
}

/// The highest and the lowest place of a line between [left] and [right]. Null: the line is not there.
_Part? _partOf(List<Offset> points, double left, double right) {
  var top = double.infinity, bottom = double.negativeInfinity;
  for (final (i, to) in points.indexed) {
    final from = i > 0 ? points[i - 1] : to;
    if (to.dx < left || from.dx > right) continue;
    for (final x in [math.max(left, from.dx), math.min(right, to.dx)]) {
      final y = to.dx == from.dx ? to.dy : from.dy + (to.dy - from.dy) * (x - from.dx) / (to.dx - from.dx);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
  }
  return top <= bottom ? (top: top, bottom: bottom) : null;
}
