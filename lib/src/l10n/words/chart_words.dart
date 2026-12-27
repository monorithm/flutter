import 'common_words.dart';

/// The words of the chart.
mixin ChartWords on CommonWords {
  /// The name of the view switch.
  String get chartView => 'View';

  /// The view with the marks.
  String get chartChart => 'Chart';

  /// The view with the table.
  String get chartTable => 'Table';

  /// The name of the series that has the sixth and later series.
  String get chartOther => 'Other';

  /// The total of the parts, for stacked bars.
  String get chartTotal => 'Total';

  /// The name of a series that is in Other. The default gives "Ferry (Other)".
  String chartPart(String series, String other) => '$series ($other)';

  /// The label of the projected values.
  String get chartProjected => 'Projected';

  /// A missing value.
  String get chartNoValue => commonNoValue;

  /// The name of the legend.
  String get chartLegend => 'Series';

  /// The activity while the data loads.
  String get chartLoading => 'Loading the chart';

  /// The text of a chart with no data.
  String get chartEmpty => 'No data at this time';

  /// The problem when the data does not load.
  String get chartError => 'Cannot load the chart';

  /// The next step when the data does not load.
  String get chartErrorHelp => 'Examine the connection, and try again.';

  /// The action that loads the data again.
  String get chartRetry => commonRetry;

  /// A value with its unit. The default gives "56,000 trips".
  String chartValue(String value, String unit) => '$value $unit';

  /// The name of a point. The default gives "Bus, October 2026, 56,000 trips". A null part does not
  /// show.
  String chartPoint({String? series, required String category, required String value, String? projected}) =>
      [?series, category, value, ?projected].join(', ');

  /// The change from the previous value. The default gives "+8,000 from September 2026".
  String chartChange(String change, String previous) => '$change from $previous';

  /// The place of a value in the summary: its series, its category, and if it is projected.
  String chartPlace({String? series, required String category, bool projected = false}) =>
      [?series, category, if (projected) 'projected'].join(', ');

  /// The summary of values that are all equal.
  String chartEachValue(String value) => 'Each value is $value.';

  /// The summary of totals that are all equal.
  String chartEachTotal(String value) => 'Each total is $value.';

  /// The highest value in the summary.
  String chartHighestValue(String value, String place) => 'The highest value is $value: $place.';

  /// The lowest value in the summary.
  String chartLowestValue(String value, String place) => 'The lowest value is $value: $place.';

  /// The highest total in the summary.
  String chartHighestTotal(String value, String place) => 'The highest total is $value: $place.';

  /// The lowest total in the summary.
  String chartLowestTotal(String value, String place) => 'The lowest total is $value: $place.';

  /// The name of the total as the subject of the trend.
  String get chartTheTotal => 'The total';

  /// The trend of a series that goes up, from the first value to the last value.
  String chartIncreased(
    String series, {
    required String from,
    required String start,
    required String to,
    required String end,
  }) => '$series increased from $from ($start) to $to ($end).';

  /// The trend of a series that goes down, from the first value to the last value.
  String chartDecreased(
    String series, {
    required String from,
    required String start,
    required String to,
    required String end,
  }) => '$series decreased from $from ($start) to $to ($end).';

  /// The trend of a series with the same first value and last value.
  String chartUnchanged(String series, {required String value, required String start, required String end}) =>
      '$series is $value at the start ($start) and at the end ($end).';

  /// The goal in the summary. The default gives "Goal: 60,000 trips."
  String chartGoal(String label, String value) => '$label: $value.';
}
