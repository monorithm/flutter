import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/text_match.dart';

typedef _Option = ({String name, String path, List<String> names});

_Option _option(String name, [String path = '', List<String> names = const []]) =>
    (name: name, path: path, names: names);

/// The names of the options that match, in the sequence of the list.
List<String> _find(List<_Option> options, String query) => [
  for (final (option, _) in rankedMatches(
    options,
    (option) => matchText(option.name, query, others: [option.path], names: option.names),
  ))
    option.name,
];

/// The parts of [text] that the list marks.
List<String> _marked(String text, String query) => [
  for (final range in matchText(text, query)?.ranges ?? const <TextRange>[]) range.textInside(text),
];

void main() {
  test('a text has no case, no accents, and no strokes', () {
    const texts = {
      'Caf\u00e9': 'cafe',
      '\u0141\u00f3d\u017a': 'lodz',
      'S\u00f8rby': 'sorby',
      'Stra\u00dfe': 'strasse',
      '\u0130zmir': 'izmir',
      '\u1ec6': 'e',
      '\uff29\uff4e': 'in',
      '\u{1d400}\u{1d7d9}': 'a1',
      'Co\u200cop': 'coop',
      '\u041c\u043e\u0441\u043a\u0432\u0430': '\u043c\u043e\u0441\u043a\u0432\u0430',
    };
    expect(texts.keys.map(foldText), texts.values);
    expect(queryWords('  Caf\u00e9  \u0141\u00f3d\u017a '), ['cafe', 'lodz']);
  });

  test('each letter that Unicode does not separate matches its plain letters', () {
    const plain = {
      ...{'\u00df': 'ss', '\u00e6': 'ae', '\u0153': 'oe', '\u00f0': 'd', '\u00fe': 'th', '\u00f8': 'o', '\u0111': 'd'},
      ...{'\u0127': 'h', '\u0131': 'i', '\u0142': 'l', '\u014b': 'n', '\u0167': 't', '\u0253': 'b', '\u0254': 'o'},
      ...{'\u0256': 'd', '\u0257': 'd', '\u025b': 'e', '\u0263': 'g', '\u0272': 'n', '\u028b': 'v', '\u0192': 'f'},
      ...{'\u0199': 'k', '\u01b4': 'y'},
    };
    for (final MapEntry(key: letter, value: text) in plain.entries) {
      expect(matchText('x${letter}x', 'x${text}x')?.rank, TextMatchRank.full, reason: text);
    }
  });

  test('each word must be in the name or in a different text of the option, and a match in the name comes first', () {
    final options = [
      _option('Shopping totes', 'Luggage and bags'),
      _option('Backpacks', 'Luggage and bags'),
      _option('Handbags', 'Clothing > Accessories'),
      _option('Dresses', 'Clothing'),
      _option('Caf\u00e9 tables', 'Furniture'),
    ];
    expect(_find(options, 'BAG'), ['Handbags', 'Shopping totes', 'Backpacks']);
    expect(_find(options, 'luggage tote'), ['Shopping totes']);
    expect(_find(options, 'cafe'), ['Caf\u00e9 tables']);
    expect(_find(options, 'caf\u00e9'), ['Caf\u00e9 tables']);
    expect(_find(options, 'luggage dress'), isEmpty);
    expect(_find(options, '  '), options.map((option) => option.name));
  });

  test('the full name comes first, then the start of the name, the start of a word, and a part of a word', () {
    final options = [
      _option('British Indian Ocean Territory'),
      _option('Ukraine'),
      _option('Indiana'),
      _option('India'),
      _option('United Kingdom', '', ['GB', 'UK']),
    ];
    expect(_find(options, 'india'), ['India', 'Indiana', 'British Indian Ocean Territory']);
    expect(_find(options, 'ind'), ['Indiana', 'India', 'British Indian Ocean Territory']);
    // A name that does not show comes first only when it is the full query.
    expect(
      [_find(options, 'uk'), _find(options, 'u'), _find(options, 'gb')],
      [
        ['United Kingdom', 'Ukraine'],
        ['Ukraine', 'United Kingdom'],
        ['United Kingdom'],
      ],
    );
    TextMatchRank? rank(String query) => matchText("O'Brien Field School", query, others: ['Accra'])?.rank;
    expect(
      ["o'brien field school", "o'bri", 'fie sch', "o'brien school", 'rien', 'ield', 'accra', 'market'].map(rank),
      [
        ...[TextMatchRank.full, TextMatchRank.start, TextMatchRank.wordStart, TextMatchRank.wordStart],
        ...[TextMatchRank.inside, TextMatchRank.inside, TextMatchRank.other, null],
      ],
    );
  });

  test('an apostrophe changes nothing, in each of its forms', () {
    const ivory = 'C\u00f4te d\u2019Ivoire';
    for (final query in ['cote divoire', "cote d'ivoire", 'c\u00f4te d\u2019ivoire', 'cote d\u00b4ivoire']) {
      expect(matchText(ivory, query)?.rank, TextMatchRank.full, reason: query);
      expect(_marked(ivory, query), ['C\u00f4te', 'd\u2019Ivoire'], reason: query);
    }
    // The part after the apostrophe is also the start of a word.
    expect(matchText(ivory, 'ivoire')?.rank, TextMatchRank.wordStart);
    expect(_marked(ivory, 'ivoire'), ['Ivoire']);
    final options = [_option('Sorbrien'), _option('Alex Obrien'), _option("Sam O'Brien"), _option('Kim', "O'Brien")];
    expect(_find(options, 'obrien'), ['Alex Obrien', "Sam O'Brien", 'Kim']);
    expect(_find(options, 'brien'), ["Sam O'Brien", 'Sorbrien', 'Alex Obrien', 'Kim']);
    expect(_find(options, "'"), options.map((option) => option.name));
    // The words can also come from a different search, with their apostrophe.
    expect(matchRanges("O'Brien", [foldText('O\u2019Br')]).map((range) => (range.start, range.end)), [(0, 4)]);
  });

  test('a sign that does not show, and a wide letter, change nothing', () {
    final (hong, kong) = ('\u0647\u0646\u06af', '\u06a9\u0646\u06af');
    final options = [_option('$hong\u200c$kong'), _option('India')];
    expect([_find(options, '$hong\u200c$kong'), _find(options, hong + kong)], List.filled(2, ['$hong\u200c$kong']));
    expect(
      [_find(options, '\u200eIndia\u200f'), _find(options, '\uff29\uff4e\uff44\uff49\uff41')],
      [
        ['India'],
        ['India'],
      ],
    );
    expect(_marked('Co\u200cop', 'coop'), ['Co\u200cop']);
  });

  test('marks each word of the query in the original text', () {
    expect(_marked('Caf\u00e9 \u0141\u00f3d\u017a', 'lod'), ['\u0141\u00f3d']);
    expect(_marked('Green Field School', 'school green'), ['Green', 'School']);
    expect(_marked('Shopping totes', 'to sho'), ['Sho', 'to']);
    expect(_marked('Troms\u00f8 harbor', 'tromso'), ['Troms\u00f8']);
    // One letter of the name gives two letters: it has a mark also when the query has only the first one.
    expect(_marked('Stra\u00dfe', 'stras'), ['Stra\u00df']);
    expect(_marked('Stra\u00dfe', 'strasse'), ['Stra\u00dfe']);
    // The accent is a separate character in this name.
    expect(_marked('Cafe\u0301 bar', 'cafe'), ['Cafe\u0301']);
    // Two words that have contact are one part.
    expect(_marked('Backpacks', 'back pack'), ['Backpack']);
    expect(_marked('\u{1f600} Ama', 'ama'), ['Ama']);
    expect(matchText('Green', '')?.ranges, isEmpty);
    expect(matchRanges('Green Field School', ['green field']).map((range) => (range.start, range.end)), [(0, 11)]);
  });

  test('a mark that is a letter changes the name', () {
    const names = {
      'Hindi, black and banana': ('\u0915\u093e\u0932\u093e', '\u0915\u0947\u0932\u093e'),
      'Thai, forest and aunt': ('\u0e1b\u0e48\u0e32', '\u0e1b\u0e49\u0e32'),
      'Tamil, stone and leg': ('\u0b95\u0bb2\u0bcd', '\u0b95\u0bbe\u0bb2\u0bcd'),
      'Japanese, pa and ba': ('\u30d1\u30ea', '\u30d0\u30ea'),
    };
    for (final MapEntry(key: language, value: (first, second)) in names.entries) {
      expect(_find([_option(first), _option(second)], second), [second], reason: language);
    }
    // A vowel sign stays with its letter.
    expect(_marked('\u0915\u093e\u0932\u093e', '\u0915'), ['\u0915\u093e']);
  });

  test('an accent of Greek, a point of Hebrew, and a vowel sign of Arabic change nothing, and Greek has one sigma', () {
    const names = {
      '\u03b1\u03b8\u03b7\u03bd\u03b1': '\u0391\u03b8\u03ae\u03bd\u03b1',
      '\u05e9\u05dc\u05d5\u05dd': '\u05e9\u05c1\u05b8\u05dc\u05d5\u05b9\u05dd',
      '\u0631\u062d\u0645\u0646': '\u0631\u064e\u062d\u0652\u0645\u0670\u0646',
      '\u0398\u0395\u03a3': '\u0398\u03b5\u03c3\u03c3\u03b1\u03bb\u03af\u03ba\u03b7',
    };
    final options = [for (final name in names.values) _option(name)];
    for (final MapEntry(key: query, value: name) in names.entries) {
      expect(_find(options, query), [name]);
    }
  });

  test('the first letters of a Korean syllable find it while the user writes it', () {
    const seoul = '\uc11c\uc6b8';
    for (final query in ['\uc11c', '\uc11c\uc6b0', seoul]) {
      expect(matchText(seoul, query), isNotNull);
    }
    expect(_marked(seoul, '\uc11c'), ['\uc11c']);
    expect(matchText(seoul, '\ubd80'), isNull);
  });
}
