import 'dart:ui' show Locale;

import 'data_locale.dart';
import 'word_data.dart';

/// The items as one text, with the words of [locale] between them: "A, B, and C", or with [or] "A, B, or C".
String localeList(Locale locale, List<String> items, {required bool or}) {
  if (items.length < 2) return items.join();
  final texts = localeValue(locale, (name) => _lists[name])!;
  final [two, middle, last] = texts.sublist(or ? 3 : 0, or ? 6 : 3);
  final before = _beforeItem(items.length == 2 ? two : last, items.last, locale.languageCode);
  final first = items.sublist(0, items.length - 1).join(middle);
  return '$first$before${items.last}';
}

/// In two languages, the word before the last item changes with the sound or with the script of the item.
String _beforeItem(String text, String item, String language) => switch (text) {
  ' y ' when language == 'es' && _soundsAsY.hasMatch(item) => ' e ',
  ' o ' when language == 'es' && _soundsAsO.hasMatch(item) => ' u ',
  ' \u05d5-' when _hebrewAtStart.hasMatch(item) => ' \u05d5',
  _ => text,
};

/// In Spanish, a word such as "Isabel" or "hijo", but not "hierro".
final RegExp _soundsAsY = RegExp(r'^(?:i|hi(?![ae]))', caseSensitive: false);

/// In Spanish, a word such as "Osa", "hoy", "8", or "11".
final RegExp _soundsAsO = RegExp(r'^(?:h?o|8|11(?:$|\s))', caseSensitive: false);
final RegExp _hebrewAtStart = RegExp('^[\u0590-\u05ff\ufb1d-\ufb4f]');

/// The size of a file, with `#` for the number: "# MB". [unit] is 1 for KB, 2 for MB, 3 for GB, and 4 for TB.
String localeByteUnit(Locale locale, int unit) {
  final own = localeValue(locale, (name) => _units[name]);
  return own?[unit - 1] ?? '# ${const ['KB', 'MB', 'GB', 'TB'][unit - 1]}';
}

final Map<String, List<String>> _lists = _byName(listTexts);
final Map<String, List<String>> _units = _byName(byteUnits);

/// A table whose keys are lists of names, as a table with one name in each key.
Map<String, List<String>> _byName(Map<String, String> table) => {
  for (final MapEntry(key: names, value: texts) in table.entries)
    for (final name in names.split(' ')) name: texts.split('|'),
};
