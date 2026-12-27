import 'dart:ui' show Locale;

import 'language_data.dart';

/// The names of the scripts that have the letters of more than one script in Unicode, or that have a different name there.
const Map<String, String> _letters = {
  'Aran': 'Arab',
  'Cyrs': 'Cyrl',
  'Hanb': 'Hani Bopo',
  'Hans': 'Hani',
  'Hant': 'Hani',
  'Hrkt': 'Hira Kana',
  'Jpan': 'Hani Hira Kana',
  'Kore': 'Hang Hani',
  'Latf': 'Latn',
  'Latg': 'Latn',
  'Syre': 'Syrc',
  'Syrj': 'Syrc',
  'Syrn': 'Syrc',
};

/// The code of the script that people write [locale] in, for example Hant for zh-TW. Null: it is not known.
String? scriptCodeOf(Locale locale) {
  final script = locale.scriptCode;
  if (script != null && script.isNotEmpty) return script;
  final special = regionScripts[locale.languageCode]?.entries
      .where((entry) => entry.value.contains(locale.countryCode))
      .firstOrNull;
  return special?.key ?? languageData[locale.languageCode]?.script;
}

final Map<Locale, RegExp> _patterns = {};

RegExp _patternOf(Locale locale) {
  final code = scriptCodeOf(locale);
  if (code != null) {
    final scripts = [for (final name in (_letters[code] ?? code).split(' ')) '\\p{Script=$name}'];
    try {
      return RegExp('(?=\\p{L})[${scripts.join()}]', unicode: true);
    } on FormatException {
      // A script that the platform does not know.
    }
  }
  return RegExp(r'\p{L}', unicode: true);
}

/// True for a text with a letter of the script of [locale]. A number has none, and a text in Arabic is not in Japanese.
bool isInScriptOf(Locale locale, String text) => (_patterns[locale] ??= _patternOf(locale)).hasMatch(text);

/// [locale] for a text in its script, and null for each other text: this one has the language of the page.
Locale? localeOfText(Locale? locale, String text) => locale != null && isInScriptOf(locale, text) ? locale : null;
