// The points of the chart: the nearest point to a place, and the next point for a key. The functions are pure.
import 'package:flutter/services.dart';

import 'chart_data.dart';
import 'chart_layout.dart';
import 'chart_model.dart';

/// The point that is nearest to [place], from the start of the marks and the top edge of the plot: first along the axis,
/// then at the value. In a stacked bar, the distance is the one from the edge of a part. Thus a place in a high part never
/// selects its low neighbor, and the space above a bar belongs to its highest part.
PointAt? nearestPoint(PlotLayout layout, Offset place) {
  final model = layout.model;
  final points = <({PointAt at, double x, double y, double height})>[];
  for (var index = 0; index < model.count; index++) {
    for (var series = 0; series < model.series.length; series++) {
      final at = (series: series, index: index);
      if (model.valueAt(at) == null) continue;
      final box = layout.targetOf(at);
      final y = (box.center.dy - place.dy).abs();
      points.add((
        at: at,
        x: (box.center.dx - place.dx).abs(),
        y: model.stacked ? (y - box.height / 2).clamp(0, double.infinity).toDouble() : y,
        height: box.height,
      ));
    }
  }
  if (points.isEmpty) return null;
  // The points of one category have the same place along the axis.
  final x = lowest(points.map((point) => point.x)) + 0.5;
  final near = points.where((point) => point.x <= x);
  final y = lowest(near.map((point) => point.y)) + (model.stacked ? 0.5 : 0);
  // A part with the value zero has no height. At an edge, the part with the largest height is the result.
  final best = near.where((point) => point.y <= y);
  return (model.stacked ? best.reduce((a, b) => b.height > a.height ? b : a) : best.first).at;
}

/// The point, or the nearest point of its series with a value.
PointAt? pointNear(ChartModel model, PointAt? at) {
  if (at == null || at.series >= model.series.length) return null;
  int? best;
  for (final (index, value) in model.series[at.series].values.indexed) {
    if (value != null && (best == null || (index - at.index).abs() < (best - at.index).abs())) best = index;
  }
  return best == null ? null : (series: at.series, index: best);
}

/// The first point with a value.
PointAt? firstPoint(ChartModel model) {
  for (final (series, line) in model.series.indexed) {
    final index = line.values.indexWhere((value) => value != null);
    if (index >= 0) return (series: series, index: index);
  }
  return null;
}

/// The keys that move the focus.
final Set<LogicalKeyboardKey> moveKeys = {
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
};

/// The next point with a value in the series of [from], or with a [step] of -1 the previous one. Null: there is none.
PointAt? pointAfter(ChartModel model, PointAt from, int step) {
  final values = model.series[from.series].values;
  for (var i = from.index + step; i >= 0 && i < values.length; i += step) {
    if (values[i] != null) return (series: from.series, index: i);
  }
  return null;
}

/// The next point with a value for a key of [moveKeys]. The arrow keys follow the direction on the screen. Null: there is
/// no such point.
PointAt? nextPoint(ChartModel model, PointAt from, LogicalKeyboardKey key, TextDirection direction) {
  if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.arrowDown) {
    final column = _column(model, from.index);
    final to = column.indexOf(from.series) + (key == LogicalKeyboardKey.arrowUp ? -1 : 1);
    return to < 0 || to >= column.length ? null : (series: column[to], index: from.index);
  }
  if (key == LogicalKeyboardKey.home) return pointAfter(model, (series: from.series, index: -1), 1);
  if (key == LogicalKeyboardKey.end) return pointAfter(model, (series: from.series, index: model.count), -1);
  final forward = direction == TextDirection.ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;
  return pointAfter(model, from, key == forward ? 1 : -1);
}

/// The series of one category with a value, from the first to the last for the arrow keys up and down. The first part of a
/// stacked bar is at the baseline: the parts from zero up have the reverse order, and the parts below zero come after them.
List<int> _column(ChartModel model, int index) {
  double? value(int s) => model.series[s].values[index];
  final all = [
    for (var s = 0; s < model.series.length; s++)
      if (value(s) != null) s,
  ];
  if (!model.stacked) return all;
  return [...all.where((s) => value(s)! >= 0).toList().reversed, ...all.where((s) => value(s)! < 0)];
}
