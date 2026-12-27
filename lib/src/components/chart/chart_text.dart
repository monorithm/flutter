// The texts of the chart: those of the app, or those of the locale.
import 'package:flutter/foundation.dart';

import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import 'chart_data.dart';
import 'chart_format.dart';

/// The texts of a `MonoChart`. A null text is the one of `MonoLocalizations`.
///
/// The names and the values that [part] and [change] get have marks that keep their direction. Thus a name in Hebrew does not
/// move the number next to it.
@immutable
class MonoChartMessages {
  /// Makes the texts.
  const MonoChartMessages({
    this.view,
    this.chart,
    this.table,
    this.other,
    this.total,
    this.part,
    this.projected,
    this.noValue,
    this.legend,
    this.loading,
    this.empty,
    this.error,
    this.errorHelp,
    this.retry,
    this.value,
    this.point,
    this.change,
  });

  /// The name of the view switch.
  final String? view;

  /// The view with the marks.
  final String? chart;

  /// The view with the table.
  final String? table;

  /// The name of the series that has the sixth and later series.
  final String? other;

  /// The total of the parts, for stacked bars: a column of the table, and a line of the value label.
  final String? total;

  /// The header of a series that is in Other: "Ferry (Other)".
  final String Function(String series, String other)? part;

  /// The label of the projected values.
  final String? projected;

  /// A missing value, for a screen reader.
  final String? noValue;

  /// The name of the legend, for a screen reader.
  final String? legend;

  /// The activity while the data loads.
  final String? loading;

  /// The text of a chart with no data.
  final String? empty;

  /// The problem when the data does not load.
  final String? error;

  /// The next step when the data does not load.
  final String? errorHelp;

  /// The action that loads the data again.
  final String? retry;

  /// A value with its unit: "56,000 trips".
  final String Function(String value, String unit)? value;

  /// The name of a point: "Bus, October 2026, 56,000 trips".
  final String Function({required String series, required String category, required String value, String? projected})?
  point;

  /// The change from the previous value: "+8,000 from September 2026".
  final String Function(String change, String previous)? change;
}

/// The texts of one chart.
class ChartTexts {
  /// Takes each text of [own], or else the one of [words].
  const ChartTexts(this.words, this.own);

  /// The texts of the locale.
  final MonoLocalizations words;

  /// The texts of the app.
  final MonoChartMessages? own;

  /// The name of the view switch.
  String get view => own?.view ?? words.chartView;

  /// The first view.
  String get chart => own?.chart ?? words.chartChart;

  /// The second view.
  String get table => own?.table ?? words.chartTable;

  /// The name of the group.
  String get other => own?.other ?? words.chartOther;

  /// The name of the total.
  String get total => own?.total ?? words.chartTotal;

  /// The header of a series in Other.
  String part(String series) => (own?.part ?? words.chartPart)(isolate(series), isolate(other));

  /// The label of the projected values.
  String get projected => own?.projected ?? words.chartProjected;

  /// A missing value.
  String get noValue => own?.noValue ?? words.chartNoValue;

  /// The name of the legend.
  String get legend => own?.legend ?? words.chartLegend;

  /// The activity.
  String get loading => own?.loading ?? words.chartLoading;

  /// No data.
  String get empty => own?.empty ?? words.chartEmpty;

  /// The problem.
  String get error => own?.error ?? words.chartError;

  /// The next step.
  String get errorHelp => own?.errorHelp ?? words.chartErrorHelp;

  /// The action.
  String get retry => own?.retry ?? words.chartRetry;

  /// A value with its unit.
  String value(String value, String? unit) =>
      unit == null || unit.isEmpty ? value : (own?.value ?? words.chartValue)(value, unit);

  /// The name of a point.
  String point({required String series, required String category, required String value, bool isProjected = false}) =>
      (own?.point ?? words.chartPoint)(
        series: series,
        category: category,
        value: value,
        projected: isProjected ? projected : null,
      );

  /// The name of a point for an element that has the name of the series. A sentence of the app always has the series.
  String place({required String series, required String category, required String value, bool isProjected = false}) =>
      own?.point == null
      ? words.chartPoint(category: category, value: value, projected: isProjected ? projected : null)
      : point(series: series, category: category, value: value, isProjected: isProjected);

  /// The change from the previous value.
  String change(String change, String previous) =>
      (own?.change ?? words.chartChange)(isolate(change), isolate(previous));
}

/// [text] without the marks for the direction of its parts: for a screen reader, and for a copy.
String withoutMarks(String text) => text.replaceAll(RegExp('[\u2066-\u2069]'), '');

/// What the default summary tells.
typedef SummaryFacts = ({
  List<PlotSeries> series,
  List<double?>? totals,
  List<PlotCategory> categories,
  bool isTime,
  int projectedFrom,
  String Function(double value) value,
  ({String label, String value})? goal,
});

typedef _Point = ({String series, double value, int index});

/// The default summary: the highest value and the lowest value, for dates also the trend of the first series, and the goal.
/// For stacked bars, it tells these facts of the total. Each name and each value keeps its own direction.
String summaryOf(SummaryFacts facts, MonoLocalizations words) {
  final totals = facts.totals;
  final lines = totals == null
      ? [for (final s in facts.series) (series: isolate(s.label), values: s.values)]
      : [(series: words.chartTheTotal, values: totals)];
  final points = <_Point>[
    for (final line in lines)
      for (final (index, value) in line.values.indexed)
        if (value != null) (series: line.series, value: value, index: index),
  ];
  return [
    if (points.isNotEmpty) ..._sentences(points, facts, words, one: lines.length == 1),
    if (facts.goal case (:final label, :final value)) words.chartGoal(isolate(label), isolate(value)),
  ].join(' ');
}

Iterable<String> _sentences(
  List<_Point> points,
  SummaryFacts facts,
  MonoLocalizations words, {
  required bool one,
}) sync* {
  final isTotal = facts.totals != null;
  final high = points.reduce((a, b) => b.value > a.value ? b : a);
  final low = points.reduce((a, b) => b.value < a.value ? b : a);
  String text(_Point point) => isolate(facts.value(point.value));
  if (high.value == low.value) {
    yield (isTotal ? words.chartEachTotal : words.chartEachValue)(text(high));
    return;
  }
  String name(_Point point) => isolate(facts.categories[point.index].name);
  String place(_Point point) => words.chartPlace(
    series: one ? null : point.series,
    category: name(point),
    projected: point.index >= facts.projectedFrom,
  );
  // A trend needs a time: two actual values or more of the first series.
  final line = [
    for (final point in points)
      if (point.series == points.first.series && point.index < facts.projectedFrom) point,
  ];
  if (facts.isTime && line.length > 1) {
    final start = line.first, end = line.last;
    yield end.value == start.value
        ? words.chartUnchanged(start.series, value: text(end), start: name(start), end: name(end))
        : (end.value > start.value ? words.chartIncreased : words.chartDecreased)(
            start.series,
            from: text(start),
            start: name(start),
            to: text(end),
            end: name(end),
          );
  }
  final (highest, lowest) = isTotal
      ? (words.chartHighestTotal, words.chartLowestTotal)
      : (words.chartHighestValue, words.chartLowestValue);
  yield highest(text(high), place(high));
  yield lowest(text(low), place(low));
}
