import 'dart:ui' show TextRange;

import 'package:flutter/widgets.dart' show StringCharacters;

import 'fold_data.dart';

/// [text] with no case, no accents, and no strokes, for a comparison. "Lodz" gives the same result as the Polish name with its strokes
/// and accents, and a wide letter is the same as the usual letter.
///
/// A mark that is a letter stays, for example a vowel sign of Hindi or of Thai: with no marks, two different words are the same text. The
/// characters that a reader cannot see go away.
String foldText(String text) {
  final result = StringBuffer();
  for (final rune in text.runes) {
    _fold(rune, result);
  }
  return result.toString();
}

/// The words of a query, in the form of [foldText] and with no apostrophe.
List<String> queryWords(String query) => [
  for (final word in searchForm(query).split(_spaces))
    if (word.isNotEmpty) word,
];

/// The form of a text for a search: "obrien" finds each name with an apostrophe, and so does each sign that people use for it.
String searchForm(String text) =>
    foldText(String.fromCharCodes(text.runes.where((rune) => !_apostrophes.contains(rune))));

/// The apostrophe, the quotation marks and the accents that people type in its place, the prime, and the letters that look like it.
const Set<int> _apostrophes = {
  ...{0x27, 0x60, 0xb4, 0x2b9, 0x2bb, 0x2bc, 0x5f3},
  ...{0x2018, 0x2019, 0x201b, 0x2032, 0xff07},
};

/// The quality of a match. The best one is first, thus the index gives the sequence of the results.
enum TextMatchRank {
  /// The query is the full name, or one of the names that do not show.
  full,

  /// The name starts with the query.
  start,

  /// Each word of the query is the start of a word of the name.
  wordStart,

  /// The name contains the first word of the query.
  inside,

  /// Only a different text has the first word of the query, for example the detail of an option.
  other,
}

/// The result of [matchText].
class TextMatch {
  /// Makes the result of a search.
  const TextMatch(this.rank, [this.ranges = const []]);

  /// The quality of the match.
  final TextMatchRank rank;

  /// The parts of the original text that match, in the sequence of the text. The parts have no contact.
  final List<TextRange> ranges;
}

/// Finds each word of [query] in [text]. Null: a word is not there.
///
/// Case, accents, strokes, and apostrophes do not change the result. [others] are the texts that belong to the name and that the
/// search also reads, for example the detail of an option. [names] are other names, for example "UK": they count as the full name when
/// they are equal to the query. The ranges mark only [text]. An empty query finds each text and marks nothing.
TextMatch? matchText(
  String text,
  String query, {
  Iterable<String> others = const [],
  Iterable<String> names = const [],
}) {
  final words = queryWords(query);
  if (words.isEmpty) return const TextMatch(TextMatchRank.inside);
  final folded = _FoldedText(text);
  final more = [for (final other in others) searchForm(other), for (final name in names) searchForm(name)];
  bool isIn(String word) => folded.text.contains(word) || more.any((other) => other.contains(word));
  if (!words.every(isIn)) return null;
  return TextMatch(
    names.any((name) => _isEqual(queryWords(name), words)) ? TextMatchRank.full : _rank(text, folded.text, words),
    folded.ranges(words),
  );
}

/// The parts of [text] to mark for the [words] of [queryWords], or for other texts in the form of [foldText].
List<TextRange> matchRanges(String text, Iterable<String> words) => _FoldedText(text).ranges(words.map(searchForm));

/// The items that match, in the sequence of their ranks. The items with the same rank keep their sequence.
List<(T, TextMatch)> rankedMatches<T>(Iterable<T> items, TextMatch? Function(T item) match) {
  final byRank = [for (final _ in TextMatchRank.values) <(T, TextMatch)>[]];
  for (final item in items) {
    final found = match(item);
    if (found != null) byRank[found.rank.index].add((item, found));
  }
  return [for (final items in byRank) ...items];
}

TextMatchRank _rank(String text, String folded, List<String> query) {
  final words = [
    for (final word in folded.split(_spaces))
      if (word.isNotEmpty) word,
  ];
  if (_isEqual(words, query)) return TextMatchRank.full;
  if (words.join(' ').startsWith(query.join(' '))) return TextMatchRank.start;
  if (!folded.contains(query.first)) return TextMatchRank.other;
  // A word can start after a sign, for example "brien" in "O'Brien". The query can also have the sign: "co-op".
  final starts = [
    for (final word in foldText(text).split(_wordEnds))
      if (word.isNotEmpty) word,
  ];
  bool isStart(String word) => starts.any((one) => one.startsWith(word)) || words.any((one) => one.startsWith(word));
  return query.every(isStart) ? TextMatchRank.wordStart : TextMatchRank.inside;
}

bool _isEqual(List<String> a, List<String> b) => a.length == b.length && a.join(' ') == b.join(' ');

final RegExp _spaces = RegExp(r'\s+');

/// The characters between two words: all characters that are not letters, marks, or digits.
final RegExp _wordEnds = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

/// A text in the form for a search, with the place in the original text for each of its characters.
class _FoldedText {
  factory _FoldedText(String original) {
    final text = StringBuffer();
    final places = <int>[];
    var place = 0;
    // The characters that a reader sees: a letter with its marks. Thus a mark is not alone on one side of the match.
    for (final character in original.characters) {
      for (final rune in character.runes) {
        if (!_apostrophes.contains(rune)) _fold(rune, text);
      }
      while (places.length < text.length) {
        places.add(place);
      }
      place += character.length;
    }
    return _FoldedText._(text.toString(), places, original.length);
  }

  _FoldedText._(this.text, this._places, this._length);

  final String text;
  final List<int> _places;
  final int _length;

  /// The first place of each word, as parts of the original text. The parts that have contact are one part.
  List<TextRange> ranges(Iterable<String> words) {
    final found = <TextRange>[];
    for (final word in words) {
      final start = word.isEmpty ? -1 : text.indexOf(word);
      if (start < 0) continue;
      // The end is the start of the next character. A character that gives two letters is a part of the match also when the query
      // has only the first one.
      final last = _places[start + word.length - 1];
      var end = start + word.length;
      while (end < _places.length && _places[end] == last) {
        end += 1;
      }
      found.add(TextRange(start: _places[start], end: end < _places.length ? _places[end] : _length));
    }
    found.sort((a, b) => a.start - b.start);
    final ranges = <TextRange>[];
    for (final range in found) {
      if (ranges.isEmpty || range.start > ranges.last.end) {
        ranges.add(range);
      } else if (range.end > ranges.last.end) {
        ranges.add(TextRange(start: ranges.removeLast().start, end: range.end));
      }
    }
    return ranges;
  }
}

/// The plain forms by code point.
final Map<int, String> _plain = {
  for (final MapEntry(key: first, value: forms) in foldRuns.entries)
    for (final (index, form) in forms.split(' ').indexed)
      if (form != '~') first + index: form.replaceAll('_', ' '),
};

/// The marks that are only accents: of Latin, Greek, and Cyrillic, the points of Hebrew, and the vowel signs of Arabic.
bool _isAccent(int rune) =>
    rune >= 0x0300 && rune <= 0x036f ||
    rune >= 0x0591 && rune <= 0x05c7 && rune != 0x05be && rune != 0x05c0 && rune != 0x05c3 && rune != 0x05c6 ||
    rune >= 0x064b && rune <= 0x065f ||
    rune == 0x0670;

final RegExp _hidden = RegExp(r'\p{Cf}', unicode: true);

/// Writes the plain form of one character.
void _fold(int rune, StringBuffer result) {
  if (rune < 0x80) {
    result.writeCharCode(rune >= 0x41 && rune <= 0x5a ? rune + 0x20 : rune);
    return;
  }
  if (_isAccent(rune)) return;
  final plain = _plain[rune];
  if (plain != null) {
    result.write(plain);
    return;
  }
  // The full-width forms of ASCII have one distance from the usual characters.
  if (rune >= 0xff01 && rune <= 0xff5e) return _fold(rune - 0xfee0, result);
  if (rune >= 0xac00 && rune <= 0xd7a3) return _foldKorean(rune, result);
  if (rune >= 0x1d400 && rune <= 0x1d7ff) return _foldMath(rune, result);
  final letter = String.fromCharCode(rune);
  if (_hidden.hasMatch(letter)) return;
  final small = letter.toLowerCase();
  if (small == letter) {
    result.write(letter);
    return;
  }
  for (final one in small.runes) {
    if (!_isAccent(one)) result.write(_plain[one] ?? String.fromCharCode(one));
  }
}

/// The two or three letters of a syllable. Thus the first letter finds the syllable while the user writes it.
void _foldKorean(int syllable, StringBuffer result) {
  final index = syllable - 0xac00;
  result
    ..writeCharCode(0x1100 + index ~/ 588)
    ..writeCharCode(0x1161 + index % 588 ~/ 28);
  if (index % 28 > 0) result.writeCharCode(0x11a7 + index % 28);
}

/// The bold, italic, and other letters of mathematics. People use them as a style in a name.
void _foldMath(int rune, StringBuffer result) {
  if (rune >= 0x1d7ce) {
    result.writeCharCode(0x30 + (rune - 0x1d7ce) % 10);
  } else if (rune < 0x1d6a4) {
    result.writeCharCode(0x61 + (rune - 0x1d400) % 26);
  } else {
    result.writeCharCode(rune);
  }
}
