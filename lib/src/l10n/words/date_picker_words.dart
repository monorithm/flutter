import 'common_words.dart';

/// The words of the date picker and of the calendar.
mixin DatePickerWords on CommonWords {
  /// The name of the button that opens the calendar.
  /// English: `Open the calendar`.
  String get datePickerOpen => 'Open the calendar';

  /// The name of the button for the month before.
  /// English: `Previous month`.
  String get datePickerPreviousMonth => 'Previous month';

  /// The name of the button for the month after.
  /// English: `Next month`.
  String get datePickerNextMonth => 'Next month';

  /// The name of the current day. The default gives "27 October 2026, today".
  String datePickerToday(String date) => '$date, today';

  /// The name of a selected day, after a key moves to it. The default gives "27 October 2026, selected".
  String datePickerDaySelected(String date) => '$date, selected';

  /// The name of a day that is not permitted, after a key moves to it. The default gives "27 October 2026, not available".
  String datePickerDayNotAvailable(String date) => '$date, not available';

  /// The letters of the day in the sequence of a date.
  /// English: `DD`.
  String get datePickerDayLetters => 'DD';

  /// The letters of the month in the sequence of a date.
  /// English: `MM`.
  String get datePickerMonthLetters => 'MM';

  /// The letters of the year in the sequence of a date.
  /// English: `YYYY`.
  String get datePickerYearLetters => 'YYYY';

  /// The error of a text that is not a date.
  /// English: `Type the date as $sequence`.
  String datePickerNotDate(String sequence) => 'Type the date as $sequence';

  /// The error of a date before the first permitted day.
  /// English: `Select $first or a later date`.
  String datePickerTooEarly(String first) => 'Select $first or a later date';

  /// The error of a date after the last permitted day.
  /// English: `Select $last or an earlier date`.
  String datePickerTooLate(String last) => 'Select $last or an earlier date';

  /// The error of a day that is not available.
  /// English: `This date is not available. Select a different date`.
  String get datePickerNotAvailable => 'This date is not available. Select a different date';
}
