import 'dart:ui' show Locale;

import 'scripts.g.dart';

export 'scripts.g.dart' show ScriptInfo;

/// The script of a text in [locale].
///
/// First, the subtag of the script decides (sr-Latn), then the language with the region (sr-ME), then the language (sr).
/// A region decides only if the locale has no subtag of a script. A language in no list has the values of Latin.
ScriptInfo scriptOf(Locale locale) => _cache[locale] ??= _find(locale);

/// The line height of a text in [script]: [lineHeight] times the scale of the script, then up to the next multiple of
/// [ScriptTable.lineHeightStep]. The scale 1 changes nothing.
double scaledLineHeight(double lineHeight, ScriptInfo script) {
  if (script.lineHeightScale == 1) return lineHeight;
  const step = ScriptTable.lineHeightStep;
  // The small number removes the error of the binary fractions, for example 20 * 1.1 = 22.000000000000004.
  return (lineHeight * script.lineHeightScale / step - 1e-9).ceilToDouble() *
      step;
}

final Map<Locale, ScriptInfo> _cache = {};

const List<ScriptInfo> _entries = [...ScriptTable.all, ScriptTable.other];

final Map<String, ScriptInfo> _byCode = {
  for (final code in ScriptTable.otherCodes) _key(code): ScriptTable.other,
  for (final script in ScriptTable.all) _key(script.code): script,
};

final Map<String, ScriptInfo> _byTag = {
  for (final script in _entries)
    for (final tag in script.tags) _key(tag): script,
};

final Map<String, ScriptInfo> _byLanguage = {
  for (final script in _entries)
    for (final language in script.languages) _key(language): script,
};

/// A subtag has the same meaning with each case of its letters.
String _key(String subtag) => subtag.toLowerCase();

ScriptInfo _find(Locale locale) {
  final language = locale.languageCode;
  final code = locale.scriptCode ?? '';
  final region = locale.countryCode ?? '';
  final script = code.isEmpty
      ? _byTag[_key('$language-$region')]
      : _byCode[_key(code)];
  return script ?? _byLanguage[_key(language)] ?? ScriptTable.latin;
}
