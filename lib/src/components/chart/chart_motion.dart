// The motion of the marks. They start from the baseline one time. When the data changes, each mark moves from its previous
// position to its new position. One clock moves the lines, the markers, the bars, and the names together.
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';

import '../../base/motion.dart';
import '../../tokens/tokens.g.dart';
import 'chart_data.dart';

/// The positions of the marks at this time.
class ChartMotion {
  /// Makes the motion. With [entrance], the marks start at the baseline at the next [start].
  ChartMotion({required TickerProvider vsync, required this._goal, required this._isStacked, required bool entrance})
    : _from = entrance ? _atBase(_goal) : _goal,
      _controller = AnimationController(vsync: vsync, value: 1, animationBehavior: AnimationBehavior.preserve);

  final AnimationController _controller;
  Positions _goal;
  Positions _from;
  bool _isStacked;
  Curve _curve = Curves.linear;
  Duration? _last;

  /// The clock, for the paint.
  Animation<double> get clock => _controller;

  /// The positions in this frame.
  Positions get positions {
    if (_controller.value >= 1) return _goal;
    final part = _curve.transform(_controller.value);
    return _goal.moved([
      for (final (s, ys) in _goal.series.indexed)
        [
          for (final (i, y) in ys.indexed)
            if (y == null) null else _from.series[s][i]! + (y - _from.series[s][i]!) * part,
        ],
    ], base: _from.base + (_goal.base - _from.base) * part);
  }

  /// Starts the entrance. [height] is the height of the plot.
  void start({required double height, required MonoTokens mono, required bool reduced}) =>
      _go(_from, height: height, mono: mono, still: reduced);

  /// Goes to [goal]. The same values are not a change of the data.
  ///
  /// The marks show at their values with no movement when the motion is [reduced], when the last change was less than one
  /// second ago, and when the chart changes to stacked bars, or from stacked bars: on top of each other, the heights of
  /// single bars are higher than the plot.
  void goTo(
    Positions goal, {
    required bool stacked,
    required double height,
    required MonoTokens mono,
    required bool reduced,
  }) {
    final isOther = stacked != _isStacked;
    if (!isOther && _isEqual(goal, _goal)) {
      // The names can be different.
      _goal = goal;
      return;
    }
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    // ignore-rule: the contract tells one second (chart/motion-reduced)
    final isFrequent = _last != null && now - _last! < const Duration(seconds: 1);
    final from = _fit(positions, goal);
    _isStacked = stacked;
    _goal = goal;
    _go(from, height: height, mono: mono, still: reduced || isOther || isFrequent);
  }

  void _go(Positions from, {required double height, required MonoTokens mono, required bool still}) {
    _last = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final travel = _isStacked ? _travel(_ends(from), _ends(_goal)) : _travel(from, _goal);
    _from = from;
    if (still || travel == 0) return stop();
    _curve = mono.easing.easeOut;
    _controller
      ..duration = travelTime(mono, travel / 100 * height)
      ..forward(from: 0);
  }

  /// Shows the marks at their values.
  void stop() {
    _controller.value = 1;
  }

  /// Frees the clock.
  void dispose() => _controller.dispose();

  /// Each mark at the baseline: the start of the entrance.
  static Positions _atBase(Positions goal) => goal.moved([
    for (final ys in goal.series) [for (final y in ys) y == null ? null : goal.base],
  ]);

  /// The marks of the goal at their last positions. A mark is the same one when it has the same series and the same category.
  /// A mark that is new starts at the baseline.
  static Positions _fit(Positions from, Positions goal) {
    final lines = _placesOf(goal.ids, from.ids), columns = _placesOf(goal.categories, from.categories);
    double? last(int series, int index) => switch ((lines[series], columns[index])) {
      (final s?, final i?) => from.series[s][i],
      _ => null,
    };
    return goal.moved([
      for (final (s, ys) in goal.series.indexed)
        [for (final (i, y) in ys.indexed) y == null ? null : last(s, i) ?? from.base],
    ], base: from.base);
  }

  /// The indexes in [before] of the names [now], or null for a new name. When all the names are new, for example the months
  /// of the next year, each one takes the index of the name that it replaces.
  static List<int?> _placesOf(List<Object?> now, List<Object?> before) {
    final places = <Object?, int>{};
    for (final (i, name) in before.indexed) {
      places.putIfAbsent(name, () => i);
    }
    final found = [for (final (i, name) in now.indexed) i < before.length && before[i] == name ? i : places[name]];
    final areNew = found.every((place) => place == null);
    return areNew && now.length == before.length ? [for (var i = 0; i < now.length; i++) i] : found;
  }

  /// The travel of the mark that moves the most, in percent of the plot.
  static double _travel(Positions a, Positions b) {
    var most = (a.base - b.base).abs();
    for (final (s, ys) in b.series.indexed) {
      for (final (i, y) in ys.indexed) {
        if (y != null) most = math.max(most, (y - a.series[s][i]!).abs());
      }
    }
    return most;
  }

  /// The ends of the parts of stacked bars. A part also moves when a part before it changes.
  static Positions _ends(Positions positions) => positions.moved([
    for (final parts in stackOf(positions)) [for (final part in parts) part.to],
  ]);

  static bool _isEqual(Positions a, Positions b) {
    if (a.base != b.base || a.series.length != b.series.length) return false;
    for (final (s, ys) in a.series.indexed) {
      if (ys.length != b.series[s].length) return false;
      for (final (i, y) in ys.indexed) {
        if (y != b.series[s][i]) return false;
      }
    }
    return true;
  }
}
