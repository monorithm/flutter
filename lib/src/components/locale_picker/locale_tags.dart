import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../l10n/language_data.dart';
import '../../l10n/text_match.dart';
import '../combobox/combobox_option.dart';
import '../combobox/option_search.dart';

final RegExp _tag = RegExp(r'^([a-z]{2,3}|[a-z]{5,8})(?:-([a-z]{4}))?(?:-([a-z]{2}|\d{3}))?(?:-[a-z\d]+)*$');
final RegExp _afterTag = RegExp(r'[^A-Za-z\d-].*$', dotAll: true);

/// The locale of a tag, or null when the text is not a tag. A system can add a part that is not in BCP 47, for example
/// "en_US.UTF-8" and "en-US@posix": that part has no effect.
Locale? parseLocale(String tag) {
  final match = _tag.firstMatch(tag.replaceAll('_', '-').replaceFirst(_afterTag, '').toLowerCase());
  if (match == null) return null;
  final script = match[2];
  return Locale.fromSubtags(
    languageCode: match[1]!,
    scriptCode: script == null ? null : script[0].toUpperCase() + script.substring(1),
    countryCode: match[3]?.toUpperCase(),
  );
}

String? _codeOf(String? code) => code == null || code.isEmpty ? null : code;

/// The region of [locale], or null.
String? regionOf(Locale locale) => _codeOf(locale.countryCode);

/// The script of the texts, for example Hant for zh-TW. Null: it is not known.
String? _scriptOf(Locale locale) {
  final region = regionOf(locale);
  final script = _codeOf(locale.scriptCode);
  if (script != null) return script;
  final special = regionScripts[locale.languageCode]?.entries
      .where((entry) => entry.value.contains(region))
      .firstOrNull;
  return special?.key ?? languageData[locale.languageCode]?.script;
}

/// True: the two locales have the same language in the same script. The region has no effect, but it can tell the script.
bool isSameLanguage(Locale one, Locale other) =>
    one.languageCode == other.languageCode && _scriptOf(one) == _scriptOf(other);

/// The language of [locale] with no region. A script that comes from the region stays: zh-Hant for zh-TW.
Locale languageOf(Locale locale) {
  final script = _scriptOf(locale);
  final isUsual = script == languageData[locale.languageCode]?.script;
  return Locale.fromSubtags(
    languageCode: locale.languageCode,
    scriptCode: _codeOf(locale.scriptCode) ?? (isUsual ? null : script),
  );
}

/// The usual region of a language, for example DE for de. Null: it is not known.
String? usualRegionOf(Locale locale) =>
    languageData['${locale.languageCode}-${_scriptOf(locale)}']?.region ?? languageData[locale.languageCode]?.region;

/// [language] with a region. The language keeps its form.
Locale withRegion(Locale language, String region) => Locale.fromSubtags(
  languageCode: language.languageCode,
  scriptCode: _codeOf(language.scriptCode),
  countryCode: region,
);

/// The name of [language] from [nameOf], which gets a tag. A script that is the usual one is not part of the name.
String? languageNameOf(Locale language, String? Function(String tag) nameOf) {
  final name = nameOf(language.toLanguageTag());
  final isUsual = _scriptOf(language) == languageData[language.languageCode]?.script;
  return name ?? (isUsual ? nameOf(language.languageCode) : null);
}

/// The languages that match a query: the own name, the name in the language of the app, and the start of the code.
///
/// The start of a code comes first, and a full name comes before a longer name.
List<FoundOption<Locale>> findLanguages(List<MonoComboboxOption<Locale>> options, String query) {
  final code = query.trim().toLowerCase();
  final found = <(int, FoundOption<Locale>)>[
    for (final option in options)
      if (_rankOf(option, query, code) case (final rank, final marks)) (rank, (option: option, marks: marks)),
  ];
  final ranks = {for (final (rank, _) in found) rank}.toList()..sort();
  return [
    for (final rank in ranks)
      for (final (own, one) in found)
        if (own == rank) one,
  ];
}

(int, List<TextRange>)? _rankOf(MonoComboboxOption<Locale> option, String query, String code) {
  final MonoComboboxOption(:value, :label, :path) = option;
  final match = matchText(label, query, others: [?path]);
  if (value.toLanguageTag().toLowerCase().startsWith(code)) return (-1, match?.ranges ?? const []);
  if (match == null) return null;
  final byPath = path == null ? null : matchText(path, query);
  return (math.min(match.rank.index, (byPath ?? match).rank.index), match.ranges);
}
