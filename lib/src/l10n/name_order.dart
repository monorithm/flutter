import 'dart:ui' show Locale;

import 'digits.dart';
import 'text_match.dart';

/// The sequence of names in a human language, for example of the countries in a list.
///
/// It is the sequence of Unicode CLDR for the letters that the languages of `package:intl` use: each language puts its special
/// letters in their own place. The names in Chinese characters are in the sequence of Unicode, because the sequence by sound or by
/// strokes needs a large table. In Burmese, some names with two consonants in one syllable are in a different place.
class NameOrder {
  NameOrder._(this._letters, this._cyrillicOrArabic, this._ownBlock, {required this.hasDotlessI});

  /// The sequence of [locale]. The function keeps it for the next call.
  static NameOrder of(Locale locale) => _known[locale.languageCode] ??= _make(locale.languageCode);

  static final Map<String, NameOrder> _known = {};

  static NameOrder _make(String language) {
    final own = _latin.entries.where((entry) => entry.key.split(' ').contains(language));
    final letters = <String, int>{
      for (final (index, unit) in _alphabet.codeUnits.indexed) String.fromCharCode(unit): index * _step,
    };
    for (final (order, first) in [(_root, _step ~/ 2), for (final entry in own) (entry.value, 1)]) {
      for (final group in order.split(' ')) {
        final [letter, ...names] = group.split('<');
        final [plain, ...same] = letter.split('=');
        final base = _alphabet.indexOf(plain) * _step;
        for (final one in same) {
          letters[one] = base;
        }
        for (final (index, name) in names.indexed) {
          for (final one in name.split('=')) {
            letters[one] = base + first + index;
          }
        }
      }
    }
    final places = <int, int>{};
    for (final order in [_cyrillicChanges[language] ?? _cyrillic, _arabicChanges[language] ?? _arabic]) {
      var place = -1;
      var isEqual = false;
      for (final rune in order.runes) {
        if (rune == 0x3d) {
          isEqual = true;
        } else {
          places[rune] = isEqual ? place : ++place;
          isEqual = false;
        }
      }
    }
    return NameOrder._(letters, places, _firstLetters[language], hasDotlessI: language == 'tr' || language == 'az');
  }

  /// The place of each Latin letter, also of two or three letters that are one letter in the language, such as "ch" in Czech.
  final Map<String, int> _letters;

  /// The place of each letter of Cyrillic and of Arabic in its script.
  final Map<int, int> _cyrillicOrArabic;

  /// The first letter of the script of the language. Its names come before the Latin names.
  final int? _ownBlock;

  /// The small letter of I has no dot in the language.
  final bool hasDotlessI;

  final Map<String, List<int>> _keys = {};
  final Map<String, List<int>> _numericKeys = {};

  /// Tells if [a] comes before [b], as a `Comparator`. With [numeric], "Unit 2" comes before "Unit 10".
  ///
  /// First the letters decide, then the accents, and then the case: a small letter comes before a capital letter.
  int compare(String a, String b, {bool numeric = false}) {
    if (a == b) return 0;
    final byLetters = _compareKeys(_key(a, numeric), _key(b, numeric));
    if (byLetters != 0) return byLetters;
    final (smallA, smallB) = (_small(a), _small(b));
    final byAccents = smallA.compareTo(smallB);
    if (byAccents != 0) return byAccents;
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] == smallA[i] ? -1 : 1;
    }
    return 0;
  }

  String _small(String text) =>
      (hasDotlessI ? text.replaceAll('I', '\u0131').replaceAll('\u0130', 'i') : text).toLowerCase();

  static int _compareKeys(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }

  List<int> _key(String text, bool numeric) {
    final keys = numeric ? _numericKeys : _keys;
    // A sort compares each name many times. The limit keeps the memory small when an app has many lists.
    if (keys.length > 2000) keys.clear();
    return keys[text] ??= _read(_small(text), numeric);
  }

  List<int> _read(String text, bool numeric) {
    final key = <int>[];
    var at = 0;
    while (at < text.length) {
      final letter = _latinAt(text, at);
      if (letter != null) {
        key.add(_latinPlace + letter.$1);
        at += letter.$2;
        continue;
      }
      var rune = _runeAt(text, at);
      at += rune > 0xffff ? 2 : 1;
      if (digitValue(rune) case final value?) {
        final digits = [value];
        while (numeric && at < text.length) {
          final next = digitValue(_runeAt(text, at));
          if (next == null) break;
          at += _runeAt(text, at) > 0xffff ? 2 : 1;
          digits.add(next);
        }
        if (numeric) {
          while (digits.length > 1 && digits.first == 0) {
            digits.removeAt(0);
          }
          key.add(_digitPlace + 10 + digits.length);
        }
        key.addAll(digits.map((digit) => _digitPlace + digit));
        continue;
      }
      // Thai and Lao write some vowels before their consonant, but the consonant decides the sequence.
      if (_isVowelBefore(rune) && at < text.length) {
        final next = _runeAt(text, at);
        if (next & 0xff80 == rune & 0xff80 && !_isVowelBefore(next)) {
          _addAsian(next, key);
          at += 1;
        }
      }
      if (rune >= 0x0900 && rune < 0x1800 && _letter.hasMatch(String.fromCharCode(rune))) {
        _addAsian(rune, key);
        continue;
      }
      if (_cyrillicOrArabic.containsKey(rune)) {
        key.add(_placeOf(rune));
        continue;
      }
      for (final plain in foldText(String.fromCharCode(rune)).runes) {
        final place = _letters[String.fromCharCode(plain)];
        key.add(place == null ? _placeOf(plain) : _latinPlace + place);
      }
    }
    return key;
  }

  /// The place and the length of the Latin letter at [at]. The longest one counts.
  (int, int)? _latinAt(String text, int at) {
    for (var length = 3; length > 0; length--) {
      if (at + length > text.length) continue;
      final place = _letters[text.substring(at, at + length)];
      if (place != null) return (place, length);
    }
    return null;
  }

  /// Adds the places of a letter of South Asia or of South-East Asia.
  void _addAsian(int rune, List<int> key) {
    final group = _groupOf(rune) + 0x40000;
    for (final place in _asian[rune] ?? [rune * _step]) {
      key.add(group + place);
    }
  }

  /// The letters of the script of the language come first.
  int _groupOf(int rune) => _ownBlock != null && _blockOf(_ownBlock) == _blockOf(rune) ? _ownPlace : _otherPlace;

  int _placeOf(int rune) {
    final sign = rune < 0x80 ? _signs.indexOf(String.fromCharCode(rune)) : -1;
    if (sign >= 0) return sign;
    final isLetter = _letter.hasMatch(String.fromCharCode(rune));
    if (!isLetter) return 0x80 + rune;
    final place = _cyrillicOrArabic[rune];
    final block = _blockOf(rune);
    final group = _groupOf(rune);
    if (rune >= 0x2000) return group + 0x100000 + rune;
    // The letters that no language of the table uses come after the letters of their script.
    return group + block * 0x1000 + (place ?? 0x100 + rune - _blocks[block]);
  }

  static int _blockOf(int rune) => rune >= 0x4e00 ? 0x4e00 : _blocks.lastIndexWhere((one) => one <= rune);
}

int _runeAt(String text, int at) {
  final unit = text.codeUnitAt(at);
  if (unit & 0xfc00 != 0xd800 || at + 1 >= text.length) return unit;
  final next = text.codeUnitAt(at + 1);
  return next & 0xfc00 == 0xdc00 ? 0x10000 + ((unit & 0x3ff) << 10) + (next & 0x3ff) : unit;
}

bool _isVowelBefore(int rune) => rune >= 0x0e40 && rune <= 0x0e44 || rune >= 0x0ec0 && rune <= 0x0ec4;

final RegExp _letter = RegExp(r'[\p{L}\p{M}]', unicode: true);

/// The sequence of the groups: the signs, the digits, the script of the language, the Latin letters, and the other scripts.
const int _digitPlace = 0x200000;
const int _ownPlace = 0x400000;
const int _latinPlace = 0x800000;
const int _otherPlace = 0xa00000;

/// The signs of ASCII, in the sequence of CLDR.
const String _signs = ' _-,;:!?.\'"()[]{}@*/\\&#%`^+<=>|~\$';

const String _alphabet = 'abcdefghijklmnopqrstuvwxyz';

/// The space between the places of two letters of the alphabet.
const int _step = 64;

/// The letters with their own place in each language. The letter before the first `<` tells the place, and `=` is the same place.
const String _root =
    'b<\u0253 d<\u0256<\u0257 e<\u0259<\u025b f<\u0192 g<\u0263 i<\u0131 k<\u0199 n<\u0272<\u014b o<\u0254 t<\u0167 v<\u028b y<\u01b4 z<\u00fe';

/// The letters that a language puts in a different place, also two letters that are one letter in the language.
const Map<String, String> _latin = {
  'az': 'c<\u00e7 e<\u0259 g<\u011f h<x<\u0131 k<q o<\u00f6 s<\u015f u<\u00fc z<w',
  'br': "c<ch<c'h<c\u2019h",
  'bs hr sh sr': 'c<\u010d<\u0107 d<d\u017e<\u0111 l<lj n<nj s<\u0161 z<\u017e',
  'ca': 'l=l\u00b7',
  'cs': 'c<\u010d h<ch r<\u0159 s<\u0161 z<\u017e',
  'cy': 'c<ch d<dd f<ff g<ng l<ll p<ph r<rh t<th',
  'da nb nn no': 'y<\u00fc=\u0171 z<\u00e6=\u00e4<\u00f8=\u00f6=\u0151=\u0153<\u00e5=aa',
  'ee': 'd<dz<\u0256 e<\u025b f<\u0192 g<gb<\u0263 k<kp n<ny<\u014b o<\u0254 t<ts v<\u028b',
  'es gl': 'n<\u00f1',
  'et': 's<\u0161<z<\u017e w<\u00f5<\u00e4<\u00f6<\u00fc',
  'fi': 'y<\u00fc z<\u00e5<\u00e4=\u00e6<\u00f6=\u00f8',
  'fil tl': 'n<\u00f1<ng',
  'ha': "b<\u0253 d<\u0257 k<\u0199 s<sh t<ts y<\u01b4='y",
  'hu': 'c<cs d<dz<dzs g<gy l<ly n<ny o<\u00f6=\u0151 s<sz t<ty u<\u00fc=\u0171 z<zs',
  'ig': 'b<ch g<gb<gh<gw i<\u1ecb k<kp<kw n<\u1e45<nw<ny o<\u1ecd s<sh u<\u1ee5',
  'is': 'a<\u00e1 d<\u00f0 e<\u00e9 i<\u00ed o<\u00f3 u<\u00fa y<\u00fd z<\u00fe<\u00e6=\u00e4<\u00f6=\u00f8<\u00e5',
  'ln': 'o=\u0254',
  'lt': 'c<\u010d i=y s<\u0161 z<\u017e',
  'lv': 'a<\u0101 c<\u010d e<\u0113 g<\u0123 i<y<\u012b k<\u0137 l<\u013c n<\u0146 o<\u014d r<\u0157 s<\u0161 u<\u016b z<\u017e',
  'mt': 'b<\u010b f<\u0121 g<g\u0127 h<\u0127 y<\u017c',
  'pl': 'a<\u0105 c<\u0107 e<\u0119 l<\u0142 n<\u0144 o<\u00f3 s<\u015b z<\u017a<\u017c',
  'ro': 'a<\u0103<\u00e2 i<\u00ee s<\u0219=\u015f t<\u021b=\u0163',
  'sk': 'a<\u00e4 c<\u010d h<ch o<\u00f4 r<\u0159 s<\u0161 z<\u017e',
  'sl': 'c<\u010d<\u0107 d<\u0111 s<\u0161 z<\u017e',
  'sq': 'c<\u00e7 d<dh e<\u00eb g<gj l<ll n<nj r<rr s<sh t<th x<xh z<zh',
  'sv': 'y<\u00fc=\u0171 z<\u00e5<\u00e4=\u00e6<\u00f6=\u00f8=\u0151=\u0153',
  'tr': 'c<\u00e7 g<\u011f h<\u0131 o<\u00f6 s<\u015f u<\u00fc',
  'uz': 'z<o\u02bb=o\u2018<g\u02bb=g\u2018<sh<ch',
  'vi':
      'a<\u0103=\u1eaf=\u1eb1=\u1eb3=\u1eb5=\u1eb7<\u00e2=\u1ea5=\u1ea7=\u1ea9=\u1eab=\u1ead d<\u0111 '
      'e<\u00ea=\u1ebf=\u1ec1=\u1ec3=\u1ec5=\u1ec7 '
      'o<\u00f4=\u1ed1=\u1ed3=\u1ed5=\u1ed7=\u1ed9<\u01a1=\u1edb=\u1edd=\u1edf=\u1ee1=\u1ee3 '
      'u<\u01b0=\u1ee9=\u1eeb=\u1eed=\u1eef=\u1ef1',
  'yo': 'e<\u1eb9 g<gb o<\u1ecd s<\u1e63',
};

/// The letters of Cyrillic. An equals sign is before a letter with the same place.
const String _cyrillic =
    '\u0430\u04d9\u04d5\u0431\u0432\u0433=\u0453=\u0491\u0493\u0495\u0434\u0452\u0499\u0435=\u0451=\u0450\u0454\u0436\u0497\u0437\u0455\u0438=\u045d\u0456=\u0457\u0439\u0458\u043a=\u045c\u049b\u04a1\u049f\u049d\u043b\u0459\u043c\u043d\u04a3\u04a5\u045a\u043e\u04e9\u043f\u0440\u0441\u04ab\u0442\u045b\u0443=\u045e\u04af\u04b1\u0444\u0445\u04b3\u04bb\u0446\u0447\u04b7\u04b9\u045f\u0448\u0449\u044a\u044b\u044c\u0463\u044d\u044e\u044f';

/// The Cyrillic letters of the languages that have a different sequence.
final Map<String, String> _cyrillicChanges = {
  'be': _cyrillic.replaceFirst('=\u0451', '\u0451').replaceFirst('=\u045e', '\u045e'),
  'kk': _cyrillic
      .replaceFirst('=\u0451', '\u0451')
      .replaceFirst('\u0456=\u0457', '')
      .replaceFirst('\u04af\u04b1', '\u04b1\u04af')
      .replaceFirst('\u044b', '\u044b\u0456=\u0457'),
  'ky': _cyrillic.replaceFirst('=\u0451', '\u0451'),
  'mk': _cyrillic
      .replaceFirst('=\u0453', '')
      .replaceFirst('\u0452', '\u0452\u0453')
      .replaceFirst('=\u045c', '')
      .replaceFirst('\u045b', '\u045b\u045c'),
  'uk': _cyrillic.replaceFirst('=\u0491', '\u0491').replaceFirst('=\u0457', '\u0457'),
};

/// The letters of Arabic and of the languages with its script.
const String _arabic =
    '\u0621\u0622\u0623\u0624\u0625\u0626\u0627\u0628\u067e\u0629\u062a\u062b\u0679\u067c\u062c\u0686\u062d\u062e\u0681\u0685\u062f\u0630\u0688\u0689\u0631\u0632\u0691\u0693\u0696\u0698\u0633\u0634\u069a\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u0643\u06a9\u06ab\u06af\u0644\u0645\u0646\u06ba\u06bc\u0647\u06be\u06c1=\u06c2\u06d5=\u06c0\u0648\u06c6\u06c7\u0649\u064a\u06cc\u06cd\u06d0\u06d2=\u06d3';

/// The letters of the languages that have a different sequence.
const Map<String, String> _arabicChanges = {
  'ar': '\u0622\u0621=\u0623=\u0624=\u0625=\u0626=\u0627\u0628\u067e\u0629=\u062a\u062b\u0679\u067c\u062c\u0686\u062d\u062e\u0681\u0685\u062f\u0630\u0688\u0689\u0631\u0632\u0691\u0693\u0696\u0698\u0633\u0634\u069a\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u0643\u06a9\u06ab\u06af\u0644\u0645\u0646\u06ba\u06bc\u0647\u06be\u06c1=\u06c2\u06d5=\u06c0\u0648\u06c6\u06c7\u06cc=\u0649=\u064a\u06cd\u06d0\u06d2=\u06d3',
  'fa': '\u0622\u0627\u0621=\u0623=\u0625=\u0624=\u0626\u0628\u067e\u062a\u062b\u0679\u067c\u062c\u0686\u062d\u062e\u0681\u0685\u062f\u0630\u0688\u0689\u0631\u0632\u0691\u0693\u0696\u0698\u0633\u0634\u069a\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u06a9=\u06ab=\u0643\u06af\u0644\u0645\u0646\u06ba\u06bc\u0648\u06c6\u06c7\u0647=\u06d5=\u06c1=\u06c2=\u0629=\u06c0=\u06be\u06cc=\u0649=\u06d2=\u06d3=\u064a=\u06d0=\u06cd',
  'ps': '\u0622\u0627=\u0623=\u0625\u0621\u0628\u067e\u062a\u067c=\u0679\u062b\u062c\u0681\u0686\u0685\u062d\u062e\u062f\u0689=\u0688\u0630\u0631\u0693=\u0691\u0632\u0698\u0696\u0633\u0634\u069a\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u06a9=\u0643\u06ab=\u06af\u0644\u0645\u0646\u06ba\u06bc\u0647=\u06c0=\u06d5=\u06c1=\u06c2=\u06be=\u0629\u0648=\u0624=\u06c7\u06c6\u06cc=\u0649=\u06d2=\u06d3=\u064a=\u06d0=\u06cd=\u0626',
  'ur': '\u0625\u0627=\u0623\u0622\u0628\u067e\u062a\u0679\u062b\u062c\u0686\u062d\u062e\u062f\u0688\u0630\u0631\u0691\u0632\u0698\u0633\u0634\u0635\u0636\u0637\u0638\u0639\u063a\u0641\u0642\u06a9\u06af\u0644\u0645\u0646\u06ba\u0648=\u0624\u06c1=\u06c2\u0621\u06cc=\u0626\u06d2=\u06d3\u06be\u0629\u067c\u0681\u0685\u0689\u0693\u0696\u069a\u0643\u06ab\u06bc\u0647\u06d5=\u06c0\u06c6\u06c7\u0649\u064a\u06cd\u06d0',
};

/// The letters of South Asia and of South-East Asia whose place is not the place of their code point. After `=` are the letters with the
/// same places. A mark with nothing after `=` does not change the sequence. The letters before `>` come directly after the letter that is
/// behind it.
const String _asianMoves =
    // Hindi, Marathi, and Nepali.
    '\u0901=\u0902 \u093c= \u0929=\u0928 \u0931=\u0930 \u0934=\u0933 \u0958=\u0915 \u0959=\u0916 \u095a=\u0917 '
    '\u095b=\u091c \u095c=\u0921 \u095d=\u0922 \u095e=\u092b \u095f=\u092f '
    // Bengali and Assamese.
    '\u0982\u0983\u0981>\u0994 \u09bc= \u09ce=\u09a4\u09cd \u09dc=\u09a1 \u09dd=\u09a2 \u09df=\u09af \u09f0=\u09b0 \u09f1>\u09b2 '
    // Punjabi.
    '\u0a01= \u0a02= \u0a70= \u0a71= \u0a73\u0a09\u0a0a\u0a13\u0a05\u0a06\u0a10\u0a14\u0a72\u0a07\u0a08\u0a0f\u0a38\u0a39>\u0a03 '
    '\u0a3c= \u0a33=\u0a32 \u0a36=\u0a38 \u0a59=\u0a16 \u0a5a=\u0a17 \u0a5b=\u0a1c \u0a5e=\u0a2b '
    // Gujarati and Odia.
    '\u0abc= \u0b3c= \u0b5c=\u0b21 \u0b5d=\u0b22 \u0b5f=\u0b2f \u0b71=\u0b35 '
    // Tamil: a consonant with no vowel comes first, and the letters of other languages come last.
    '\u0bcd>\u0b80 \u0bb4\u0bb3\u0bb1\u0ba9\u0b9c\u0bb6\u0bb7\u0bb8\u0bb9>\u0bb5 '
    // Malayalam: also the letters for a consonant with no vowel.
    '\u0d33\u0d34\u0d31>\u0d39 \u0d02=\u0d2e\u0d4d \u0d7a=\u0d23\u0d4d \u0d7b=\u0d28\u0d4d \u0d7c=\u0d30\u0d4d \u0d7d=\u0d32\u0d4d \u0d7e=\u0d33\u0d4d '
    '\u0d7f=\u0d15\u0d4d '
    // Sinhala.
    '\u0dca>\u0ddf '
    // Thai and Lao: the tones and the other marks above a letter.
    '\u0e47= \u0e48= \u0e49= \u0e4a= \u0e4b= \u0e4c= \u0e4d= \u0e4e= '
    '\u0ec8= \u0ec9= \u0eca= \u0ecb= \u0ecc= \u0eaa>\u0e88 \u0ecd>\u0eaf \u0edc=\u0eab\u0e99 \u0edd=\u0eab\u0ea1 '
    // Khmer.
    '\u17c9\u17ca>\u17b5 \u17cb= \u17cc= \u17cd= \u17ce= \u17cf= \u17d0= \u17d1=';

/// The places of the letters of [_asianMoves].
final Map<int, List<int>> _asian = () {
  final places = <int, List<int>>{};
  for (final move in _asianMoves.split(' ')) {
    if (move.contains('=')) {
      final [letter, same] = move.split('=');
      places[letter.runes.single] = [
        for (final rune in same.runes) ...places[rune] ?? [rune * _step],
      ];
    } else {
      final [letters, before] = move.split('>');
      for (final (index, rune) in letters.runes.indexed) {
        places[rune] = [before.runes.single * _step + 1 + index];
      }
    }
  }
  return places;
}();

/// The first code point of each script, up to U+1FFF.
const List<int> _blocks = [
  ...[0, 0x0370, 0x0400, 0x0530, 0x0590, 0x0600, 0x0700, 0x0900, 0x0980],
  ...[0x0a00, 0x0a80, 0x0b00, 0x0b80, 0x0c00, 0x0c80, 0x0d00, 0x0d80, 0x0e00],
  ...[0x0e80, 0x0f00, 0x1000, 0x10a0, 0x1100, 0x1200, 0x13a0, 0x1400, 0x1780],
  0x1800,
];

/// A letter of the script of each language whose names come before the Latin names.
const Map<String, int> _firstLetters = {
  ...{'am': 0x1200, 'ar': 0x0600, 'as': 0x0980, 'be': 0x0400, 'bg': 0x0400},
  ...{'bn': 0x0980, 'chr': 0x13a0, 'el': 0x0370, 'fa': 0x0600, 'gu': 0x0a80},
  ...{'he': 0x0590, 'hi': 0x0900, 'hy': 0x0530, 'ka': 0x10a0, 'kk': 0x0400},
  ...{'km': 0x1780, 'kn': 0x0c80, 'ko': 0x1100, 'ky': 0x0400, 'lo': 0x0e80},
  ...{'mk': 0x0400, 'ml': 0x0d00, 'mn': 0x0400, 'mr': 0x0900, 'my': 0x1000},
  ...{'ne': 0x0900, 'or': 0x0b00, 'pa': 0x0a00, 'ps': 0x0600, 'ru': 0x0400},
  ...{'si': 0x0d80, 'sr': 0x0400, 'ta': 0x0b80, 'te': 0x0c00, 'th': 0x0e00},
  ...{'uk': 0x0400, 'ur': 0x0600, 'zh': 0x4e00},
};
