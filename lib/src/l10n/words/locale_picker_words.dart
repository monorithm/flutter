import '../language_data.dart';
import 'common_words.dart';

/// The words of the locale picker.
mixin LocalePickerWords on CommonWords {
  /// The name of a language in the language of the app, for example "German" for de. [tag] can have a script: zh-Hant. Null: the name
  /// is not known.
  String? localePickerLanguageName(String tag) => languageData[tag]?.english;

  /// The number of the results.
  /// English: `No languages`, `$count language`, or `$count languages`.
  String localePickerCount(String count, int amount) => switch (amount) {
    0 => 'No languages',
    1 => '$count language',
    _ => '$count languages',
  };

  /// The text when no language matches.
  /// English: `No language matches. Search by the name or by the code, for example de.`
  String get localePickerEmpty => 'No language matches. Search by the name or by the code, for example de.';

  /// The label of the languages.
  /// English: `Language`.
  String get localePickerLanguage => 'Language';

  /// The placeholder of the search. The name of the search is [localePickerLanguage].
  /// English: `Search for a language`.
  String get localePickerSearch => 'Search for a language';

  /// The note of the language of the system.
  /// English: `Language of the system`.
  String get localePickerSystem => 'Language of the system';

  /// The label of the region.
  /// English: `Region of the formats`.
  String get localePickerRegion => 'Region of the formats';

  /// The help text of the region.
  /// English: `The region sets the formats. It does not change the language.`
  String get localePickerRegionHelp => 'The region sets the formats. It does not change the language.';

  /// The name of the preview.
  /// English: `Preview of the formats`.
  String get localePickerPreview => 'Preview of the formats';

  /// The row with the tag of the locale.
  /// English: `Locale tag, BCP 47`.
  String get localePickerTag => 'Locale tag, BCP 47';

  /// The row with a date.
  /// English: `Date`.
  String get localePickerDate => 'Date';

  /// The row with a time.
  /// English: `Time`.
  String get localePickerTime => 'Time';

  /// The row with a number.
  /// English: `Number`.
  String get localePickerNumber => 'Number';

  /// The row with an amount.
  /// English: `Amount in $currency`.
  String localePickerAmount(String currency) => 'Amount in $currency';

  /// The row with the first day of the week.
  /// English: `Week starts`.
  String get localePickerWeek => 'Week starts';
}
