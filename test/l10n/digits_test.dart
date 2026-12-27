import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/digits.dart';

void main() {
  test('the digits of each script become Latin digits, and the other characters stay', () {
    const texts = {
      '\u0661\u0662\u0663-\u0660': '123-0',
      '+\u06f2\u06f3\u06f3 \u06f4\u06f5': '+233 45',
      '\u0967\u096f': '19',
      '\u09e6\u09ec': '06',
      '\u0e52\u0e59': '29',
      '\u1041\u1049': '19',
      '\uff10\uff17': '07',
      '\u{1e950}\u{1e959}': '09',
      '\u{1d7d9}': '1',
      'Unit 7': 'Unit 7',
      '': '',
      // A raised digit and a Roman number are not decimal digits.
      '5\u00b2 \u2167': '5\u00b2 \u2167',
    };
    expect(texts.keys.map(toLatinDigits), texts.values);
  });

  test('each script has ten digits in sequence', () {
    for (final zero in [0x30, 0x660, 0x6f0, 0x966, 0xe50, 0xff10, 0x1e950, 0x1fbf0]) {
      expect([for (var i = -1; i < 11; i++) digitValue(zero + i)], [null, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, null]);
    }
  });

  test('a code gets the digits of the locale, and no group sign', () {
    expect(toLocaleDigits('A-1024', const Locale('ar', 'EG')), 'A-\u0661\u0660\u0662\u0664');
    expect(toLocaleDigits('A-1024', const Locale('fa')), 'A-\u06f1\u06f0\u06f2\u06f4');
    expect(toLocaleDigits('A-1024', const Locale('ar', 'AE')), 'A-1024');
    expect(toLocaleDigits('\u0661\u0660', const Locale('en')), '10');
    const text = 'no digit';
    expect(identical(toLatinDigits(text), text), isTrue);
  });
}
