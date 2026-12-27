import 'common_words.dart';

/// The words of the meter.
mixin MeterWords on CommonWords {
  /// The value and the goal. The default gives "8,420 of 10,000".
  String meterValue(String value, String goal) => '$value of $goal';
}
