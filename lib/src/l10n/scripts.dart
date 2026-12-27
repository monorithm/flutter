import 'dart:ui' show Locale, TextDirection;

import 'scripts.g.dart';

export 'scripts.g.dart' show ScriptInfo;

/// The script of a text in [locale].
///
/// First, the subtag of the script decides (sr-Latn), then the language with the region (sr-ME), then the language (sr).
/// A region decides only if the locale has no subtag of a script. A language in no list has the values of Latin.
ScriptInfo scriptOf(Locale locale) => _cache[locale] ??= _find(locale);

/// The direction of the layout for a user of [locale]: from right to left for Arabic, Hebrew, and the other scripts of that
/// direction. For the direction of one text, use `directionOf`.
TextDirection localeDirection(Locale locale) {
  final script = scriptOf(locale);
  // The design has no values for some of these scripts, thus the locale or the language tells them.
  final code = script.code.isEmpty ? locale.scriptCode ?? '' : script.code;
  final isRtl = code.isEmpty ? _rtlLanguages.contains(_key(locale.languageCode)) : _rtlScripts.contains(_key(code));
  return isRtl ? TextDirection.rtl : TextDirection.ltr;
}

const Set<String> _rtlScripts = {'adlm', 'arab', 'aran', 'hebr', 'mand', 'nkoo', 'rohg', 'samr', 'syrc', 'thaa'};

/// The languages of [ScriptTable.other] that usually use one of [_rtlScripts].
const Set<String> _rtlLanguages = {'aii', 'arc', 'dv', 'mid', 'nqo', 'rhg', 'sam', 'smp', 'syr'};

/// The line height of a text in [script]: [lineHeight] times the scale of the script, then up to the next multiple of
/// [ScriptTable.lineHeightStep]. The scale 1 changes nothing.
double scaledLineHeight(double lineHeight, ScriptInfo script) {
  if (script.lineHeightScale == 1) return lineHeight;
  const step = ScriptTable.lineHeightStep;
  // The small number removes the error of the binary fractions, for example 20 * 1.1 = 22.000000000000004.
  return (lineHeight * script.lineHeightScale / step - 1e-9).ceilToDouble() * step;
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
  final script = code.isEmpty ? _byTag[_key('$language-$region')] : _byCode[_key(code)];
  return script ?? _byLanguage[_key(language)] ?? ScriptTable.latin;
}
