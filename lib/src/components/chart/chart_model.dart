// The model of the chart: the data, the scale, the positions, and the texts of each point. The plot, the table, and the
// summary read the same model. Thus they always show the same values.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../l10n/formats.dart';
import 'chart_data.dart';
import 'chart_format.dart';
import 'chart_text.dart';

/// The form of the marks of a chart.
enum MonoChartVariant {
  /// A change over time. For categories with no order, use bars.
  line,

  /// A comparison of amounts in categories. On a phone, use 12 bars or less. For hundreds of categories, use a line or an
  /// area.
  bar,

  /// The parts of a total in each category. The first series is at the baseline. To compare the parts, use bars.
  stackedBar,

  /// One total over time. The fill is below the first line only.
  area,
}

/// A point of the plot: the index of its series and the index of its category.
typedef PointAt = ({int series, int index});

/// The model of one chart.
@immutable
class ChartModel {
  const ChartModel._({
    required this.variant,
    required this.categories,
    required this.isTime,
    required this.series,
    required this.rest,
    required this.projectedFrom,
    required this.goal,
    required this.scale,
    required this.positions,
    required this.ends,
    required this.totals,
    required this.texts,
    required this.unit,
    required this._format,
  });

  /// Makes the model.
  factory ChartModel({
    required MonoChartVariant variant,
    required MonoChartCategories categories,
    required List<MonoChartSeries> series,
    required ChartTexts texts,
    required MonoFormats formats,
    int? projectedFrom,
    MonoChartGoal? goal,
    String? unit,
    MonoChartFormat? format,
    MonoChartFormat? axisFormat,
    bool startsAtZero = true,
    double Function(List<double> values)? otherValue,
    LabelRange labels = usualLabels,
  }) {
    final names = plotCategories(categories, formats);
    final count = names.length;
    final (series: shown, :rest) = plotSeries(series, count, texts.other, otherValue);
    final stacked = variant == MonoChartVariant.stackedBar;
    // The axis of stacked bars comes from the sums. Each axis includes the goal.
    final sums = stacked ? sumsOf(shown, count) : null;
    final limit = clean(goal?.value);
    final scale = scaleOf(
      [if (sums != null) ...sums.ends else ...shown.expand((s) => s.values.nonNulls), ?limit],
      // Bars and an area start at zero. Only the axis of a line can start at a different value.
      zero: variant != MonoChartVariant.line || startsAtZero,
      range: labels,
    );
    final base = scale.baseline;
    final positions = Positions(
      base: base,
      series: [
        for (final s in shown)
          [
            for (final value in s.values)
              if (value != null) scale.positionOf(value) else if (stacked) base else null,
          ],
      ],
      ids: [for (final s in shown) s.id],
      categories: switch (categories) {
        ChartDates(:final dates) => dates,
        ChartNames(:final names) => names,
      },
    );
    final values = ValueTexts(formats, scale, format, axisFormat);
    return ChartModel._(
      variant: variant,
      categories: names,
      isTime: categories is ChartDates && count > 0,
      series: shown,
      rest: rest,
      projectedFrom: math.min(math.max(projectedFrom ?? count, 0), count),
      goal: goal == null || limit == null
          ? null
          : (label: goal.label, value: texts.value(values.value(limit), unit), y: scale.positionOf(limit)),
      scale: scale,
      positions: positions,
      ends: stacked ? stackOf(positions) : null,
      totals: sums?.totals,
      texts: texts,
      unit: unit,
      format: values,
    );
  }

  /// The form of the marks.
  final MonoChartVariant variant;

  /// The categories.
  final List<PlotCategory> categories;

  /// The categories are dates.
  final bool isTime;

  /// The series of the plot: five colored series or less, and Other.
  final List<PlotSeries> series;

  /// The series that are in Other. The table shows them too.
  final List<PlotSeries> rest;

  /// The index of the first projected value, or the number of categories when each value is actual.
  final int projectedFrom;

  /// The goal: its name, the text of its value, and its place on the plot.
  final ({String label, String value, double y})? goal;

  /// The value axis.
  final ChartScale scale;

  /// The positions of the marks.
  final Positions positions;

  /// The parts of stacked bars.
  final List<List<PartPlace>>? ends;

  /// The total of each category of stacked bars. Null: the category has no value.
  final List<double?>? totals;

  /// The texts.
  final ChartTexts texts;

  /// The unit after a value.
  final String? unit;

  final ValueTexts _format;

  /// The number of categories.
  int get count => categories.length;

  /// The bars are the parts of a total.
  bool get stacked => variant == MonoChartVariant.stackedBar;

  /// Each category has its slot with bars: side by side, or stacked.
  bool get bars => stacked || variant == MonoChartVariant.bar;

  /// The number of bars side by side in one category.
  int get beside => stacked ? 1 : math.max(series.length, 1);

  /// True when the points go from edge to edge, for a line on a time axis. False when each category has an equal slot.
  bool get edge => !bars && isTime;

  /// No value is there.
  bool get isEmpty => series.every((s) => s.values.every((value) => value == null));

  /// The place of a category along the axis, from 0 to 1.
  double x(int index) => edge ? (count > 1 ? index / (count - 1) : 0.5) : (index + 0.5) / count;

  /// The value of a point, or null.
  double? valueAt(PointAt at) =>
      at.series < series.length && at.index >= 0 && at.index < count ? series[at.series].values[at.index] : null;

  /// The points in the reading order: the categories, and in each category the series.
  Iterable<PointAt> get points sync* {
    for (var index = 0; index < count; index++) {
      for (final (s, line) in series.indexed) {
        if (line.values[index] != null) yield (series: s, index: index);
      }
    }
  }

  /// The end of the mark of a point: for a part of a stacked bar, the end of the part.
  double endOf(PointAt at) => ends?[at.series][at.index].to ?? positions.series[at.series][at.index]!;

  /// The text of a label of the value axis, with no unit.
  String axis(double value) => _format.axis(value);

  /// The text of a value in a cell of the table.
  String cell(double value) => _format.value(value);

  /// The text of a value with its unit.
  String text(double value) => texts.value(_format.value(value), unit);

  /// The name of a point for a screen reader.
  String nameOf(PointAt at) => texts.point(
    series: series[at.series].label,
    category: categories[at.index].name,
    value: text(series[at.series].values[at.index]!),
    isProjected: at.index >= projectedFrom,
  );

  /// The name of a point without its series, for a screen reader.
  String placeOf(PointAt at) => texts.place(
    series: series[at.series].label,
    category: categories[at.index].name,
    value: text(series[at.series].values[at.index]!),
    isProjected: at.index >= projectedFrom,
  );

  /// The description of a point for a screen reader: its change, and the total of a stacked bar. The value label has the same
  /// facts.
  String? descriptionOf(PointAt at) {
    final total = totals?[at.index];
    final parts = [?changeOf(at), if (total != null) '${texts.total} ${text(total)}'];
    return parts.isEmpty ? null : withoutMarks(parts.reduce(texts.words.commonJoin));
  }

  /// The change from the previous value, on a time axis only.
  String? changeOf(PointAt at) {
    final values = series[at.series].values;
    final now = values[at.index], before = at.index > 0 ? values[at.index - 1] : null;
    if (now == null || before == null || !isTime) return null;
    return texts.change(_format.change(sumOf([now, -before])), categories[at.index - 1].name);
  }

  /// The default summary.
  String get summary => summaryOf((
    series: series,
    totals: totals,
    categories: categories,
    isTime: isTime,
    projectedFrom: projectedFrom,
    value: text,
    goal: goal == null ? null : (label: goal!.label, value: goal!.value),
  ), texts.words);

  /// The point of the last actual value, before a projection of one series. The plot shows its value and its category. -1:
  /// there is no such point.
  int get lastActual =>
      !bars && series.length == 1 && projectedFrom < count ? lastIndexOf(series.first.values, projectedFrom) : -1;
}
