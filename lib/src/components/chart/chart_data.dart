// The data of the chart: the series and the group Other, the sums of stacked bars, the round steps of the value axis, and
// the lines with their gaps. The functions are pure. A position is in percent of the plot, from its top edge.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The categories of a chart: dates or names.
@immutable
sealed class MonoChartCategories {
  const MonoChartCategories();

  /// Dates in the order of time. The locale of the user writes them.
  ///
  /// [format] writes a date in the name of a point and in the table. [axisFormat] writes the short form at the axis. The
  /// defaults come from the time between two dates: a year, a month, a day, or a time.
  const factory MonoChartCategories.dates(
    List<DateTime> dates, {
    String Function(DateTime date)? format,
    String Function(DateTime date)? axisFormat,
  }) = ChartDates;

  /// Names, for example of products.
  ///
  /// Names with a number, for example "Week 1", are a sequence: in a small space, some of them have no label.
  const factory MonoChartCategories.names(List<String> names) = ChartNames;

  /// The number of categories.
  int get length;
}

/// The categories of [MonoChartCategories.dates].
final class ChartDates extends MonoChartCategories {
  /// Makes the categories.
  const ChartDates(this.dates, {this.format, this.axisFormat});

  /// The dates.
  final List<DateTime> dates;

  /// The form for a name and for the table.
  final String Function(DateTime date)? format;

  /// The short form at the axis.
  final String Function(DateTime date)? axisFormat;

  @override
  int get length => dates.length;
}

/// The categories of [MonoChartCategories.names].
final class ChartNames extends MonoChartCategories {
  /// Makes the categories.
  const ChartNames(this.names);

  /// The names.
  final List<String> names;

  @override
  int get length => names.length;
}

/// One series of a chart.
@immutable
class MonoChartSeries {
  /// Makes a series with one value for each category, in the same order.
  const MonoChartSeries({required this.label, this.id, required this.values});

  /// The name, for example "Bus". Each series of a chart has a different name, or a different [id].
  final String label;

  /// The id for the selection and for the motion, when the name can change, for example with the language. The default is
  /// the name.
  final String? id;

  /// The values. Null is a missing value: the line has a gap. The values that are not there at the end are missing values
  /// too. There are never more values than categories.
  final List<double?> values;
}

/// A goal or a limit of a chart: one horizontal line with its name and its value.
@immutable
class MonoChartGoal {
  /// Makes a goal.
  const MonoChartGoal({required this.label, required this.value});

  /// The name, for example "Goal".
  final String label;

  /// The value.
  final double value;
}

/// The categories and the series of the app at one time. The app can change its lists in place, thus the chart keeps a copy of
/// them and finds the change in its next build.
final class ChartData {
  /// Copies the lists.
  ChartData(MonoChartCategories categories, List<MonoChartSeries> series)
    : categories = switch (categories) {
        ChartDates(:final dates, :final format, :final axisFormat) => ChartDates(
          List.of(dates),
          format: format,
          axisFormat: axisFormat,
        ),
        ChartNames(:final names) => ChartNames(List.of(names)),
      },
      series = [for (final s in series) MonoChartSeries(label: s.label, id: s.id, values: List.of(s.values))];

  /// The categories.
  final MonoChartCategories categories;

  /// The series.
  final List<MonoChartSeries> series;

  /// True when the lists of the app have the same content.
  bool isSame(MonoChartCategories categories, List<MonoChartSeries> series) =>
      switch ((this.categories, categories)) {
        (final ChartDates now, final ChartDates next) =>
          listEquals(now.dates, next.dates) && now.format == next.format && now.axisFormat == next.axisFormat,
        (final ChartNames now, final ChartNames next) => listEquals(now.names, next.names),
        _ => false,
      } &&
      _isSameList(this.series, series, _isSameSeries);

  static bool _isSameSeries(MonoChartSeries a, MonoChartSeries b) =>
      a.label == b.label && a.id == b.id && _isSameList(a.values, b.values, _isSameValue);

  /// A value that is not a number is not equal to itself.
  static bool _isSameValue(double? a, double? b) => a == b || (a != null && b != null && a.isNaN && b.isNaN);

  static bool _isSameList<T>(List<T> a, List<T> b, bool Function(T a, T b) isSame) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!isSame(a[i], b[i])) return false;
    }
    return true;
  }
}

/// The maximum number of colored series.
const int maxSeries = 5;

/// A series on the plot.
@immutable
class PlotSeries {
  /// Makes a series.
  const PlotSeries({required this.id, required this.label, required this.slot, required this.values});

  /// The id of a series of the app. Null is the group of the sixth and later series.
  final String? id;

  /// The name.
  final String label;

  /// The place in the sequence of the colors, the markers, and the fills: 0 to 4, or 5 for Other.
  final int slot;

  /// One value for each category.
  final List<double?> values;
}

/// The lowest value, or infinity.
double lowest(Iterable<double> values) => values.fold(double.infinity, math.min);

/// The highest value, or minus infinity.
double highest(Iterable<double> values) => values.fold(double.negativeInfinity, math.max);

/// The largest size of a value. With larger numbers, a sum or a step of the axis can be infinite.
const double _largest = 1e300;

/// The value, or null for a missing value: null, not a number, or too large for a calculation.
double? clean(double? value) => value != null && value.abs() <= _largest ? value : null;

/// The logarithm with no noise of the calculation: the result for 1000 is 3.
double _log10(double value) {
  final log = math.log(value) / math.ln10;
  final whole = log.roundToDouble();
  return (log - whole).abs() < 1e-12 * math.max(1, whole.abs()) ? whole : log;
}

/// [value] with [digits] decimals, and with no sign for zero.
double _fixed(double value, int digits) {
  final text = digits <= 20 ? value.toStringAsFixed(math.max(digits, 0)) : value.toStringAsPrecision(15);
  return double.parse(text) + 0;
}

/// The sum, with no noise of the calculation: 10.1 + 20.2 is 30.3, and 0.3 - 0.1 - 0.2 is 0, not a very small number below
/// zero. The sum has 15 digits, counted from the first digit of the sizes of the values.
double sumOf(Iterable<double> values) {
  var total = 0.0, size = 0.0;
  for (final value in values) {
    total += value;
    size += value.abs();
  }
  if (size == 0) return 0;
  final digits = 14 - _log10(size).floor();
  return digits > 0 ? _fixed(total, digits) : total + 0;
}

/// The series of the plot, and the series that go into Other.
///
/// The first five series keep their order and get the five colors. The other series go into one series, the last. When the
/// app has a series with the same name, it goes into Other too.
({List<PlotSeries> series, List<PlotSeries> rest}) plotSeries(
  List<MonoChartSeries> series,
  int count,
  String other,
  double Function(List<double> values)? otherValue,
) {
  final all = [
    for (final s in series)
      (
        id: s.id ?? s.label,
        label: s.label,
        values: [for (var i = 0; i < count; i++) i < s.values.length ? clean(s.values[i]) : null],
      ),
  ];
  final first = (all.length > maxSeries ? all.where((s) => s.label != other) : all).take(maxSeries).toList();
  final colored = [
    for (final (slot, s) in first.indexed) PlotSeries(id: s.id, label: s.label, slot: slot, values: s.values),
  ];
  final rest = [
    for (final s in all)
      if (!first.contains(s)) PlotSeries(id: s.id, label: s.label, slot: maxSeries, values: s.values),
  ];
  if (rest.isEmpty) return (series: colored, rest: rest);
  final values = [
    for (var i = 0; i < count; i++)
      if ([for (final s in rest) ?s.values[i]] case final present when present.isNotEmpty)
        clean((otherValue ?? sumOf)(present))
      else
        null,
  ];
  return (
    series: [
      ...colored,
      PlotSeries(id: null, label: other, slot: maxSeries, values: values),
    ],
    rest: rest,
  );
}

/// The sums of stacked bars. The ends are the values of the axis where a bar ends, above and below zero. The total of a
/// category is the sum of its values, or null when it has no value.
({List<double> ends, List<double?> totals}) sumsOf(List<PlotSeries> series, int count) {
  final ends = <double>[], totals = <double?>[];
  for (var i = 0; i < count; i++) {
    final values = [for (final s in series) ?s.values[i]];
    ends
      ..add(sumOf(values.where((v) => v > 0)))
      ..add(sumOf(values.where((v) => v < 0)));
    totals.add(values.isEmpty ? null : sumOf(values));
  }
  return (ends: ends, totals: totals);
}

/// The positions of the marks, in percent of the plot from its top edge. Null is a missing value.
@immutable
class Positions {
  /// Makes the positions.
  const Positions({required this.base, required this.series, required this.ids, required this.categories});

  /// The baseline: the start of the bars and of the entrance.
  final double base;

  /// One list for each series, one position for each category.
  final List<List<double?>> series;

  /// The ids of the series. They find the last position of a mark after a change of the data.
  final List<String?> ids;

  /// The names or the dates of the categories, also for the last position of a mark.
  final List<Object> categories;

  /// The same marks at different places.
  Positions moved(List<List<double?>> series, {double? base}) =>
      Positions(base: base ?? this.base, series: series, ids: ids, categories: categories);
}

/// The place of a part of a stacked bar: from the end of the part before it to its own end.
typedef PartPlace = ({double from, double to});

/// The parts of stacked bars, one list for each series.
///
/// The positions are those of the values alone: the distance from the baseline is the height of the part. The parts from
/// zero up are on top of each other, and the parts below zero go down. In a motion, this is true in each frame: when one
/// part changes, the other parts keep their heights, and no part hides a different part.
List<List<PartPlace>> stackOf(Positions positions) {
  final base = positions.base;
  final up = <int, double>{}, down = <int, double>{};
  return [
    for (final ys in positions.series)
      [
        for (final (i, y) in ys.indexed)
          () {
            final height = (y ?? base) - base;
            final side = height > 0 ? down : up;
            final from = side[i] ?? base;
            return (from: from, to: side[i] = from + height);
          }(),
      ],
  ];
}

/// The value axis.
@immutable
class ChartScale {
  /// Makes the axis.
  const ChartScale({required this.step, required this.ticks});

  /// The distance of two labels.
  final double step;

  /// The values of the labels, from the lowest to the highest.
  final List<double> ticks;

  /// The start of the axis.
  double get min => ticks.first;

  /// The end of the axis.
  double get max => ticks.last;

  /// The position of a value on the plot, in percent from the top edge.
  double positionOf(double value) => (max - value) / (max - min) * 100;

  /// The position of the baseline: zero, or the nearest end of an axis with no zero.
  double get baseline => positionOf(math.min(math.max(0, min), max));
}

/// The smallest and the largest number of labels of an axis.
typedef LabelRange = ({int least, int most});

/// The number of labels in a tablet or on a computer.
const LabelRange usualLabels = (least: 4, most: 6);

/// The number of labels on a phone.
const LabelRange phoneLabels = (least: 3, most: 5);

/// The number of digits after the decimal separator that a step needs.
int digitsOf(double step) => math.max(0, -(_log10(step) + 1e-9).floor());

/// A step of 1, 2, or 5 times a power of 10.
double _step(int k, int power) =>
    power < 0 ? const [1, 2, 5][k] / math.pow(10, -power) : const [1, 2, 5][k] * math.pow(10, power).toDouble();

/// The number of steps in a value, with no noise of the calculation: 0.3 / 0.1 is 3. A real difference stays.
double _stepsIn(double value, double step) {
  final count = value / step;
  final whole = count.roundToDouble();
  return (count - whole).abs() <= math.min(count.abs() * 1e-12, 1e-3) ? whole : count;
}

/// The value axis: round steps, and a number of labels in [range].
///
/// With [zero], the axis includes zero. When each value is a whole number, the step is a whole number too. The step is
/// never smaller than the precision of the values: two labels are never equal.
ChartScale scaleOf(List<double> values, {required bool zero, LabelRange range = usualLabels}) {
  var low = values.isEmpty ? 0.0 : lowest(values);
  var high = values.isEmpty ? 0.0 : highest(values);
  if (zero || values.isEmpty) {
    low = math.min(low, 0);
    high = math.max(high, 0);
  }
  // Equal values have no range. The axis then has space above and below the value.
  if (low == high) {
    final space = low == 0 ? 1 : low.abs() / 10;
    high += space;
    if (!zero && values.isNotEmpty) low -= space;
  }
  final smallest = math.max(
    values.every((v) => v == v.roundToDouble()) ? 1.0 : 0.0,
    math.max(low.abs(), high.abs()) * 2.220446049250313e-16,
  );
  double firstOf(double step) => _stepsIn(low, step).floorToDouble();
  double lastOf(double step) => _stepsIn(high, step).ceilToDouble();
  var power = _log10((high - low) / range.most).floor();
  var k = 0;
  var step = _step(k, power);
  while (lastOf(step) - firstOf(step) + 1 > range.most || step < smallest) {
    k += 1;
    if (k == 3) {
      k = 0;
      power += 1;
    }
    step = _step(k, power);
  }
  var first = firstOf(step), last = lastOf(step);
  // The axis has the smallest number of labels or more. An axis that ends at zero grows down, the other axes grow up.
  while (last - first + 1 < range.least) {
    if (last == 0 && first < 0) {
      first -= 1;
    } else {
      last += 1;
    }
  }
  final digits = digitsOf(step);
  return ChartScale(step: step, ticks: [for (var i = first; i <= last; i++) _fixed(i * step, digits)]);
}

/// One point of a line: its category and its position.
typedef LinePoint = ({int index, double y});

/// The lines of a series: the points in groups with no gap. The actual lines are solid. The projected lines are dashed, and
/// the first starts at the last actual value.
({List<List<LinePoint>> actual, List<List<LinePoint>> projected}) linesOf(List<double?> positions, int projectedFrom) {
  final groups = <List<LinePoint>>[];
  List<LinePoint>? open;
  for (final (index, y) in positions.indexed) {
    if (y == null) {
      open = null;
    } else if (open != null) {
      open.add((index: index, y: y));
    } else {
      groups.add(open = [(index: index, y: y)]);
    }
  }
  final actual = <List<LinePoint>>[], projected = <List<LinePoint>>[];
  for (final group in groups) {
    final before = [...group.where((p) => p.index < projectedFrom)];
    final after = [...group.where((p) => p.index >= projectedFrom)];
    if (before.isNotEmpty) actual.add(before);
    if (after.isNotEmpty) projected.add([?before.lastOrNull, ...after]);
  }
  return (actual: actual, projected: projected);
}

/// The centers of labels that do not overlap. Each label stays as near as possible to its wanted center, in the space from
/// 0 to [limit]. The labels keep their order.
List<double> spread(List<double> wanted, List<double> heights, double limit) {
  final order = [for (var i = 0; i < wanted.length; i++) i]
    ..sort((a, b) => wanted[a] == wanted[b] ? a - b : wanted[a].compareTo(wanted[b]));
  // The labels that touch make one block. The offset of a label is its center in a block with no space between labels.
  var total = 0.0;
  final offsets = [for (final i in order) (total += heights[i]) - heights[i] / 2];
  final blocks = <({double mean, int count})>[];
  for (final (rank, i) in order.indexed) {
    blocks.add((mean: wanted[i] - offsets[rank], count: 1));
    while (blocks.length > 1 && blocks[blocks.length - 2].mean > blocks.last.mean) {
      final b = blocks.removeLast(), a = blocks.removeLast();
      final count = a.count + b.count;
      blocks.add((mean: (a.mean * a.count + b.mean * b.count) / count, count: count));
    }
  }
  final starts = [
    for (final block in blocks)
      for (var i = 0; i < block.count; i++) block.mean,
  ];
  // The first and the last label can go half their height out of the plot, as the name of a line at the top value does.
  final (top, bottom) = order.isEmpty ? (0.0, 0.0) : (heights[order.first] / 2, heights[order.last] / 2);
  final centers = List.filled(wanted.length, 0.0);
  for (final (rank, i) in order.indexed) {
    centers[i] = math.min(math.max(starts[rank], -top), math.max(limit + bottom - total, -top)) + offsets[rank];
  }
  return centers;
}

/// The index of the last value. With [before], the last value before this index. -1: there is none.
int lastIndexOf(List<double?> values, [int? before]) {
  for (var i = math.min(before ?? values.length, values.length) - 1; i >= 0; i--) {
    if (values[i] != null) return i;
  }
  return -1;
}
