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

/// The text of the last actual value. It moves away from its point by [push], when the text of the goal has no other place.
typedef _Last = ({bool above, _Side side, double push});

/// The places of the two texts, from the start and from the top edge of the plot.
({Rect? goal, Rect? last}) placesOf(PlotLayout layout) {
  final model = layout.model;
  final space = layout.look.mono.space;
  final size = layout.plot.size;
  final (goal, index) = (model.goal, model.lastActual);
  final near = space.x1, reach = layout.look.geometry.markerActiveSize / 2 + near;
  final (goalSize, lastSize) = (layout.goalText?.size, layout.lastText?.size);
  if (size.isEmpty) return (goal: null, last: null);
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

  Rect? goalBox(_Goal? place) {
    if (place == null || goalSize == null || goalY == null) return null;
    final top = place.above ? goalY - near - goalSize.height : goalY + near;
    return Offset(place.atEnd ? size.width - goalSize.width : 0, top) & goalSize;
  }

  Rect? lastBox(_Last? place) {
    if (place == null || lastSize == null) return null;
    final top = place.above ? point.dy - reach - place.push - lastSize.height : point.dy + reach + place.push;
    final left =
        point.dx -
        switch (place.side) {
          _Side.before => lastSize.width,
          _Side.center => lastSize.width / 2,
          _Side.after => 0,
        };
    return Offset(left.clamp(0, math.max(size.width - lastSize.width, 0)).toDouble(), top) & lastSize;
  }

  /// The distance that the last value moves, to be out of the text of the goal.
  double pushOf(Rect? goal, Rect? last, {required bool above}) =>
      goal != null &&
          last != null &&
          last.left < goal.right + near &&
          goal.left < last.right + near &&
          last.top < goal.bottom &&
          goal.top < last.bottom
      ? (above ? last.bottom - goal.top : goal.bottom - last.top)
      : 0;
  double outOf(Rect? box) => box == null ? 0 : math.max(-box.top, 0) + math.max(box.bottom - size.height, 0);
  bool isStruck(Rect? box) => box != null && goalY != null && box.top < goalY && box.bottom > goalY;

  final usualGoal = goalSize == null ? null : _usualGoal(layout);
  final usualLast = lastSize == null ? null : _usualLast(layout, index);
  final a = goalBox(usualGoal), b = lastBox(usualLast);
  if (pushOf(a, b, above: true) == 0 && outOf(a) == 0 && outOf(b) == 0 && !isStruck(b)) return (goal: a, last: b);

  // Each pair of places has a cost. A text out of the plot costs the most, then a line through a text, then a text that is
  // far from its point. Between equal pairs, the usual place stays.
  var best = (goal: a, last: b);
  var least = double.infinity;
  for (final goalPlace in <_Goal?>[
    if (usualGoal == null)
      null
    else
      for (final above in [true, false])
        for (final atEnd in [true, false]) (above: above, atEnd: atEnd),
  ]) {
    final box = goalBox(goalPlace);
    var own = 1000 * outOf(box) + (box != null && _isCrossed(box, lines) ? 100 : 0);
    if (goalPlace != null && usualGoal != null) {
      own += (goalPlace.above == usualGoal.above ? 0 : 2) + (goalPlace.atEnd == usualGoal.atEnd ? 0 : 3);
    }
    for (final free in <_Last?>[
      if (usualLast == null)
        null
      else
        for (final above in [true, false])
          for (final side in _Side.values) (above: above, side: side, push: 0),
    ]) {
      final push = free == null ? 0.0 : pushOf(box, lastBox(free), above: free.above);
      final text = lastBox(free == null ? null : (above: free.above, side: free.side, push: push));
      var cost = own + 1000 * outOf(text) + (text != null && _isCrossed(text, lines) ? 100 : 0);
      if (isStruck(text)) cost += 100;
      if (free != null && usualLast != null) {
        cost += push + (free.above == usualLast.above ? 0 : 4) + (free.side == usualLast.side ? 0 : 1);
      }
      if (cost < least) {
        best = (goal: box, last: text);
        least = cost;
      }
    }
  }
  return best;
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
    push: 0,
  );
}

/// True when a line goes through the box.
bool _isCrossed(Rect box, List<List<Offset>> lines) {
  for (final points in lines) {
    for (var i = 0; i < points.length; i++) {
      final to = points[i], from = i > 0 ? points[i - 1] : to;
      if (to.dx < box.left || from.dx > box.right) continue;
      // The heights of the line at the two sides of the box.
      double at(double side) => to.dx == from.dx
          ? to.dy
          : from.dy + (to.dy - from.dy) * (side.clamp(from.dx, to.dx) - from.dx) / (to.dx - from.dx);
      final a = at(box.left), b = at(box.right);
      if (math.max(a, b) > box.top && math.min(a, b) < box.bottom) return true;
    }
  }
  return false;
}
