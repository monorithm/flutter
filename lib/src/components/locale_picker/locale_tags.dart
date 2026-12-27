import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../l10n/language_data.dart';
import '../../l10n/text_match.dart';
import '../../l10n/text_script.dart';
import '../combobox/combobox_option.dart';
import '../combobox/option_search.dart';

final RegExp _tag = RegExp(r'^([a-z]{2,3})(?:-([a-z]{4}))?(?:-([a-z]{2}|\d{3}))?(?:-[a-z\d]+)*$');
final RegExp _afterTag = RegExp(r'[^A-Za-z\d-].*$', dotAll: true);
final RegExp _region = RegExp(r'^([A-Z]{2}|\d{3})$');

/// True for a region code: two capital letters, or three digits.
bool isRegionCode(String code) => _region.hasMatch(code);

/// The locale of a tag, or null when the text is not a tag. A system can add a part that is not in BCP 47, for example
/// "en_US.UTF-8" and "en-US@posix": that part has no effect. A language has two or three letters: "hello" is a word and no tag.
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

/// The languages with two codes, for example Norwegian. A device can have the one code, and an app the other.
const Map<String, String> _otherCodes = {'nb': 'no', 'tl': 'fil'};

String _languageCodeOf(Locale locale) => _otherCodes[locale.languageCode] ?? locale.languageCode;

/// True: the two locales have the same language in the same script. The region has no effect, but it can tell the script.
bool isSameLanguage(Locale one, Locale other) =>
    _languageCodeOf(one) == _languageCodeOf(other) && scriptCodeOf(one) == scriptCodeOf(other);

/// The one of [languages] that is the language of [locale], or null. The same code comes before the other code of the language.
Locale? findLanguage(Iterable<Locale> languages, Locale locale) {
  final same = languages.where((language) => isSameLanguage(language, locale));
  return same.where((language) => language.languageCode == locale.languageCode).firstOrNull ?? same.firstOrNull;
}

/// The languages of an app with no region, each one time. zh and zh-Hans are one language: the tag with the script stays, because
/// its name tells more next to the name of zh-Hant.
List<Locale> languagesOf(Iterable<Locale> locales) {
  final languages = <Locale>[];
  for (final language in locales.map(languageOf)) {
    final same = findLanguage(languages, language);
    if (same == null || same.languageCode != language.languageCode) {
      languages.add(language);
    } else if (_codeOf(same.scriptCode) == null) {
      languages[languages.indexOf(same)] = language;
    }
  }
  return languages;
}

/// The language of [locale] with no region. A script that comes from the region stays: zh-Hant for zh-TW.
Locale languageOf(Locale locale) {
  final script = scriptCodeOf(locale);
  final isUsual = script == languageData[locale.languageCode]?.script;
  return Locale.fromSubtags(
    languageCode: locale.languageCode,
    scriptCode: _codeOf(locale.scriptCode) ?? (isUsual ? null : script),
  );
}

/// The usual region of a language, for example DE for de. Null: it is not known, or the language has no region, for example
/// Esperanto.
String? usualRegionOf(Locale locale) {
  final data = languageData['${locale.languageCode}-${scriptCodeOf(locale)}'] ?? languageData[locale.languageCode];
  return data?.region == '001' ? null : data?.region;
}

/// [language] with a region. The language keeps its form. But people in the region can write the language in a different script:
/// then the tag also has the script, for example zh-Hans-HK for zh with HK.
Locale withRegion(Locale language, String region) {
  Locale tagOf(String? script) =>
      Locale.fromSubtags(languageCode: language.languageCode, scriptCode: script, countryCode: region);
  final tag = tagOf(_codeOf(language.scriptCode));
  return isSameLanguage(tag, language) ? tag : tagOf(scriptCodeOf(language));
}

/// The name of [language] from [nameOf], which gets a tag. A script that is the usual one is not part of the name.
String? languageNameOf(Locale language, String? Function(String tag) nameOf) {
  final name = nameOf(language.toLanguageTag());
  final isUsual = scriptCodeOf(language) == languageData[language.languageCode]?.script;
  return name ?? (isUsual ? nameOf(language.languageCode) : null);
}

/// The languages that match a query: the own name, the name in the language of the app, and the start of the code.
///
/// A full code comes first, then the start of a code, and a full name comes before a longer name. A query with no word, for
/// example an apostrophe, finds no language.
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
  final match = queryWords(query).isEmpty ? null : matchText(label, query, others: [?path]);
  final tag = value.toLanguageTag().toLowerCase();
  if (tag.startsWith(code)) {
    return (tag == code || value.languageCode == code ? -2 : -1, match?.ranges ?? const []);
  }
  if (match == null) return null;
  final byPath = path == null ? null : matchText(path, query);
  return (math.min(match.rank.index, (byPath ?? match).rank.index), match.ranges);
}
