import 'common_words.dart';

/// The words of the date range picker. The buttons of the months have the words of the date picker.
mixin DateRangePickerWords on CommonWords {
  /// The text of the trigger with no range.
  /// English: `Select the dates`.
  String get dateRangePickerPlaceholder => 'Select the dates';

  /// The name of the group of the presets.
  /// English: `Presets`.
  String get dateRangePickerPresets => 'Presets';

  /// The preset for the current day.
  /// English: `Today`.
  String get dateRangePickerToday => 'Today';

  /// The preset for the day before.
  /// English: `Yesterday`.
  String get dateRangePickerYesterday => 'Yesterday';

  /// The preset for 7 days that end today.
  /// English: `Last 7 days`.
  String get dateRangePickerLast7Days => 'Last 7 days';

  /// The preset for 30 days that end today.
  /// English: `Last 30 days`.
  String get dateRangePickerLast30Days => 'Last 30 days';

  /// The preset for the days of the current month.
  /// English: `This month`.
  String get dateRangePickerThisMonth => 'This month';

  /// The preset for the month before.
  /// English: `Last month`.
  String get dateRangePickerLastMonth => 'Last month';

  /// The preset for the days that are not from a preset.
  /// English: `Custom`.
  String get dateRangePickerCustom => 'Custom';

  /// The action that removes the range.
  /// The same as [commonClear].
  String get dateRangePickerClear => commonClear;

  /// The action that sets the range.
  /// English: `Apply`.
  String get dateRangePickerApply => 'Apply';

  /// The next step with no first day.
  /// English: `Select the first day`.
  String get dateRangePickerSelectStart => 'Select the first day';

  /// The next step with only a first day.
  /// English: `Select the end day`.
  String get dateRangePickerSelectEnd => 'Select the end day';

  /// The number of the days.
  /// English: `$count day` or `$count days`.
  String dateRangePickerDays(String count, int amount) => amount == 1 ? '$count day' : '$count days';

  /// The name of the close button of the sheet.
  /// The same as [commonClose].
  String get dateRangePickerClose => commonClose;
}
