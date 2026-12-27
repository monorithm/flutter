import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/direction.dart';

void main() {
  test('the first letter gives the direction', () {
    const texts = {
      'Good morning': TextDirection.ltr,
      '\u05e9\u05dc\u05d5\u05dd': TextDirection.rtl,
      '\u0645\u0631\u062d\u0628\u0627 John': TextDirection.rtl,
      'John \u0645\u0631\u062d\u0628\u0627': TextDirection.ltr,
      '12:30 \u0635\u0628\u0627\u062d\u0627': TextDirection.rtl,
      '(\u0661\u0662) Hello': TextDirection.ltr,
      '\u{1f600} \u05d0': TextDirection.rtl,
      '\u200f12': TextDirection.rtl,
      '\u200e12': TextDirection.ltr,
      '\u{1e900}\u{1e922}': TextDirection.rtl,
      '\u0921\u0947': TextDirection.ltr,
      '\u65e5\u672c': TextDirection.ltr,
    };
    for (final MapEntry(key: text, value: direction) in texts.entries) {
      expect(firstStrongDirection(text), direction, reason: text.runes.map((rune) => rune.toRadixString(16)).join(' '));
    }
  });

  test('a text with no letter has no direction, and gets the direction of the interface', () {
    for (final text in ['', '12', '+233 24 000 0000', '\u0661\u0662', '\u06f1\u06f2', '...', '\u{1f600}', '\uff11']) {
      expect(firstStrongDirection(text), isNull);
      expect(directionOf(text, TextDirection.rtl), TextDirection.rtl);
      expect(directionOf(text, TextDirection.ltr), TextDirection.ltr);
    }
    expect(directionOf('Ama', TextDirection.rtl), TextDirection.ltr);
    expect(directionOf('024 555 0100'), TextDirection.ltr);
  });

  test('an isolated name has the marks, and it does not change the direction of the text around it', () {
    expect(isolate('Ama'), '\u2068Ama\u2069');
    expect(isolate(''), '');
    expect(firstStrongDirection('${isolate('\u05d3\u05e0\u05d4')} sent a photo'), TextDirection.ltr);
    expect(firstStrongDirection(isolate('\u05d3\u05e0\u05d4')), isNull);
  });

  test('a mark inside the name does not open or close the part of the text around it', () {
    expect(isolate('a\u2069b'), '\u2068ab\u2069');
    expect(isolate('a\u2067b'), '\u2068a\u2067b\u2069\u2069');
    expect(isolate(isolate('Ama')), '\u2068\u2068Ama\u2069\u2069');
  });
}
