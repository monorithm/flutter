import 'package:flutter/foundation.dart';

/// Different texts of one `MonoLocalePicker`. Null gives the text of `MonoLocalizations`. The label of the languages is a parameter of
/// the picker.
///
/// ```dart
/// MonoLocalePicker(
///   languages: MyLocalizations.supportedLocales,
///   regions: const ['DE', 'GH', 'US'],
///   messages: const MonoLocalePickerMessages(region: 'Region of the prices'),
/// )
/// ```
@immutable
final class MonoLocalePickerMessages {
  /// Makes the texts.
  const MonoLocalePickerMessages({
    this.count,
    this.empty,
    this.search,
    this.system,
    this.region,
    this.regionHelp,
    this.preview,
    this.tag,
    this.date,
    this.time,
    this.number,
    this.amount,
    this.week,
  });

  /// The number of the languages, above the list. The text has the digits of the language, and the second value is for the plural.
  final String Function(String count, int amount)? count;

  /// The text when no language matches. Tell the next step.
  final String? empty;

  /// The placeholder of the search.
  final String? search;

  /// The note of the language of the system.
  final String? system;

  /// The label of the region.
  final String? region;

  /// The help text of the region. Tell that the region does not change the language.
  final String? regionHelp;

  /// The name of the preview for a screen reader.
  final String? preview;

  /// The row with the tag of the locale.
  final String? tag;

  /// The row with a date.
  final String? date;

  /// The row with a time.
  final String? time;

  /// The row with a number.
  final String? number;

  /// The row with an amount.
  final String Function(String currency)? amount;

  /// The row with the first day of the week.
  final String? week;
}
