import 'common_words.dart';

/// The words of the meter.
mixin MeterWords on CommonWords {
  /// The value and the goal. The default gives "8,420 of 10,000".
  String meterValue(String value, String goal) => '$value of $goal';

  /// The value with a minimum that is not 0, for a screen reader: "36.5 of 42, minimum 35".
  /// English: `$value, minimum $minimum`.
  String meterFrom(String value, String minimum) => '$value, minimum $minimum';
}
