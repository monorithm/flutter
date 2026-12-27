import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';

import 'locales.dart';

/// Names in the sequence of each language.
const Map<String, List<String>> _names = {
  'en': ['eclair', 'Eclair', '\u00c9clair', 'Unit', 'Unit 10', 'unit 2', 'Unit 2', 'Unit-3'],
  'de': ['Apfel', '\u00c4pfel', 'Ofen', '\u00d6l', 'Strand', 'Strasse', 'Stra\u00dfe', 'Zebra'],
  'sv': ['Alv', 'Varberg', 'W\u00e4rend', 'Zoo', '\u00c5re', '\u00c4lv', '\u00d6rebro'],
  'cs': ['cena', 'cihla', '\u010das', 'hora', 'chata', 'zebra', '\u017e\u00e1ba'],
  'es': ['Nube', '\u00d1o\u00f1o', 'Osa', 'Zoo'],
  'pl': ['Lublin', '\u0141\u00f3d\u017a', 'Ma\u0142a', 'Zabrze', '\u0179r\u00f3d\u0142o', '\u017bory'],
  'tr': ['Cizre', '\u00c7orum', 'I\u011fd\u0131r', 'Irak', 'Isparta', '\u0130zmir'],
  'da': ['Abe', 'Zoo', '\u00c6ble', '\u00d8rsted', 'Aarhus'],
  'vi': ['An', 'Az', '\u0102n', '\u1ea4n', 'Dung', '\u0110\u00f4ng'],
  'uk': [
    '\u0410\u043d\u043d\u0430',
    '\u0404\u0432\u0430',
    '\u0418\u043d\u043d\u0430',
    '\u0406\u0432\u0430\u043d',
    '\u0407\u0436\u0430',
    '\u0419\u043e\u0441\u0438\u043f',
    'Anna',
  ],
  'ru': [
    '\u0415\u043b\u0435\u043d\u0430',
    '\u0401\u043b\u043a\u0430',
    '\u0415\u043c\u0435\u043b\u044f',
    '\u0416\u0430\u043d\u043d\u0430',
    'Anna',
  ],
  'el': [
    '\u0391\u03b8\u03ae\u03bd\u03b1',
    '\u0392\u03cc\u03bb\u03bf\u03c2',
    '\u0395\u03bb\u03bb\u03ac\u03b4\u03b1',
    'Anna',
  ],
  'ar': [
    '\u0622\u064a\u0633\u0644\u0646\u062f\u0627',
    '\u0627\u0644\u0628\u0631\u0627\u0632\u064a\u0644',
    '\u0623\u0644\u0645\u0627\u0646\u064a\u0627',
    '\u063a\u0627\u0646\u0627',
    '\u0645\u0635\u0631',
    'Ghana',
  ],
  'fa': [
    '\u0622\u0644\u0645\u0627\u0646',
    '\u06a9\u0646\u06cc\u0627',
    '\u06af\u0631\u062c\u0633\u062a\u0627\u0646',
    '\u0647\u0646\u062f',
    '\u06cc\u0645\u0646',
  ],
  'he': ['\u05d0\u05d1\u05d9\u05d1', '\u05e9\u05dc\u05d5\u05dd', 'Haifa'],
  'hi': [
    '\u0915\u093c\u0924\u0930',
    '\u0915\u0947\u0928\u094d\u092f\u093e',
    '\u0918\u093e\u0928\u093e',
    '\u092b\u093f\u091c\u0940',
    '\u092b\u093c\u094d\u0930\u093e\u0902\u0938',
  ],
  'th': [
    '\u0e01\u0e32\u0e19\u0e32',
    '\u0e40\u0e01\u0e32\u0e2b\u0e25\u0e35',
    '\u0e08\u0e35\u0e19',
    '\u0e44\u0e17\u0e22',
  ],
  'ta': ['\u0b85\u0bb0\u0bcd\u0b9c\u0bc6\u0ba9\u0bcd\u0b9f\u0bbf\u0ba9\u0bbe', '\u0b85\u0bb0\u0baa\u0bbf\u0b95\u0bcd'],
  'ig': ['Bosnia', 'China', 'Cambodia'],
  'ko': ['\uac00\ub098', '\ud55c\uad6d', 'Ghana'],
};

List<String> _sort(List<String> names, String locale, {bool numeric = false}) {
  final formats = MonoIntlFormats(localeOf(locale));
  return [...names]..sort((a, b) => formats.compare(a, b, numeric: numeric));
}

void main() {
  test('each language has its sequence of the letters', () {
    for (final MapEntry(key: locale, value: names) in _names.entries) {
      expect(_sort(names.reversed.toList(), locale), names, reason: locale);
    }
  });

  test('a number in a name has its place as a number only when the app asks for it', () {
    const names = ['Unit 10', 'Unit 2', 'Unit', 'Unit 1'];
    expect(_sort(names, 'en'), ['Unit', 'Unit 1', 'Unit 10', 'Unit 2']);
    expect(_sort(names, 'en', numeric: true), ['Unit', 'Unit 1', 'Unit 2', 'Unit 10']);
    // The digits of each script have the same place.
    expect(_sort(['\u0661\u0660', '\u0662', '1'], 'ar', numeric: true), ['1', '\u0662', '\u0661\u0660']);
  });

  test('is a correct comparator: equal names, the opposite sequence, and empty names', () {
    for (final locale in ['en', 'tr', 'ar', 'hi', 'th', 'my', ...unknownLocales]) {
      final formats = MonoIntlFormats(localeOf(locale));
      const names = [
        ...['', ' ', '-', 'a', 'A', '\u00e1', 'ab', '1', '\u0130', '\u0131', '\u05d0', '\u0627', '\u0915', '\u0e40'],
        ...['\u0e40\u0e01', '\u4e2d', '\u{1f600}', '\u{20000}', '\ud83d', '\u0301', '\u200d'],
      ];
      for (final a in names) {
        expect(formats.compare(a, a), 0);
        for (final b in names) {
          expect(formats.compare(a, b).sign, -formats.compare(b, a).sign, reason: locale);
        }
      }
    }
  });
}
