import 'common_words.dart';

/// The words of the date picker and of the calendar.
mixin DatePickerWords on CommonWords {
  /// The name of the button that opens the calendar.
  String get datePickerOpen => 'Open the calendar';

  /// The name of the button for the month before.
  String get datePickerPreviousMonth => 'Previous month';

  /// The name of the button for the month after.
  String get datePickerNextMonth => 'Next month';

  /// The name of the current day. The default gives "27 October 2026, today".
  String datePickerToday(String date) => '$date, today';

  /// The letters of the day in the sequence of a date.
  String get datePickerDayLetters => 'DD';

  /// The letters of the month in the sequence of a date.
  String get datePickerMonthLetters => 'MM';

  /// The letters of the year in the sequence of a date.
  String get datePickerYearLetters => 'YYYY';

  /// The error of a text that is not a date.
  String datePickerNotDate(String sequence) => 'Type the date as $sequence';

  /// The error of a date before the first permitted day.
  String datePickerTooEarly(String first) => 'Select $first or a later date';

  /// The error of a date after the last permitted day.
  String datePickerTooLate(String last) => 'Select $last or an earlier date';

  /// The error of a day that is not available.
  String get datePickerNotAvailable => 'This date is not available. Select a different date';
}
