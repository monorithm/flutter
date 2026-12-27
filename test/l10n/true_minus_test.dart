import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/l10n/true_minus.dart';

void main() {
  test('finds the sign of a text: before a number or its currency, after the currency, and after an amount', () {
    const changed = [
      ...['-5', '- 5', '-12%', '-%12', '-\u20ac1,240.00', '-US\$5', '-EUR 5', '-F\u202fCFA\u00a05', '-B/.\u00a05.00'],
      ...['-.5', '\u200e-5', '\u061c-\u0665', '\u20ac\u00a0-5,00', 'US\$\u00a0-5', 'CHF\u00a0-5', 'F\u202fCFA\u00a0-5'],
      ...['\$-5.00', 'CHF-5', 'Fr.-5.00', "EUR-1'240.50", '\u20ac\u00a01.240,50-'],
    ];
    expect(changed.map(withTrueMinus), changed.map((text) => text.replaceFirst('-', '\u2212')));
  });

  test('does not change a hyphen that is not a sign', () {
    const same = [
      ...['', '-', '--', '5', '5 - 3', '10-20', '+8%', '\u22125', 'A-5', '- not known', '- item 5', '2026-10-28'],
      ...[
        '28-Oct-2026',
        '555-0134',
        'INV-100',
        'TOP-10',
        'COP-28',
        '\u20ac 50,-',
        'Grade 5-',
        '+5 (-3%)',
        'Floors 5, -2',
      ],
    ];
    expect(same.map(withTrueMinus), same);
  });

  test('gives each number of a text the same sign, when the first number has it', () {
    const changed = [
      ...['-\$1,240 (-12%)', '-5 (-3%)', '-5\u00b0C / -10\u00b0C', '-5 to -3', '-US\$5 to -US\$3', '-5 (-%3)'],
      ...['\u20ac\u00a0-5,00 (-3%)', '\u22125 (-3%)', '-R\$\u00a05,00 (-R\$\u00a03,00)', 'CHF-5.00 (CHF-3.00)'],
      ...[
        '-GHS\u00a05.00 (-GHS\u00a03.00)',
        '-F\u202fCFA\u00a05 (-F\u202fCFA\u00a03)',
        '-Fr.\u00a05.00 (-Fr.\u00a03.00)',
      ],
    ];
    expect(changed.map(withTrueMinus), changed.map((text) => text.replaceAll('-', '\u2212')));
    expect(
      withTrueMinus('-5 (10-20, 2026-10-28, INV-7, 24-hour, -v2)'),
      '\u22125 (10-20, 2026-10-28, INV-7, 24-hour, -v2)',
    );
  });

  test('no line ends between the sign and its number', () {
    const spaces = [
      ('\u2212\u20ac 300', '\u2212\u2060\u20ac\u00a0300'),
      ('\u2212CHF 300 (\u2212CHF 20)', '\u2212CHF\u00a0300 (\u2212CHF\u00a020)'),
      ('\u2212F CFA 5', '\u2212F\u00a0CFA\u00a05'),
      ('\u2212 5', '\u2212\u00a05'),
      // With no space, and with the fixed space of the formats.
      ('\u2212\$5', '\u2212\u2060\$5'),
      ('\u2212\u20ac\u00a05', '\u2212\u2060\u20ac\u00a05'),
      // A line can end between two numbers, and before the sign.
      ('5 \u20ac to 7 \u20ac', '5 \u20ac to 7 \u20ac'),
      ('Total \u22125 of 20', 'Total \u22125 of 20'),
    ];
    for (final (text, kept) in spaces) {
      expect(keptTogether(text), kept);
      expect(withPlainMinus(keptTogether(text)), text.replaceAll('\u2212', '-').replaceAll('\u00a0', ' '));
    }
  });

  test('a copy has the hyphen, which other programs can read', () {
    expect(withPlainMinus('\u22125.50 (\u22123%)'), '-5.50 (-3%)');
    expect(withPlainMinus('\u2212\u20ac5'), '-\u20ac5');
    expect(withPlainMinus('\u20ac\u00a05,00\u2212'), '\u20ac 5,00-');
    // The sign of a subtraction stays.
    expect(withPlainMinus('7 \u2212 5'), '7 \u2212 5');
    expect(withPlainMinus('10-20'), '10-20');
  });

  test('a copy has normal spaces, and a money field reads the same amount from it', () {
    expect(withPlainMinus('1\u202f234,50\u00a0\u20ac'), '1 234,50 \u20ac');
    expect(withPlainMinus('+49\u00a030\u00a0123456'), '+49 30 123456');
    for (final name in ['fr', 'fr_CA', 'sv', 'nb', 'fi', 'pl', 'cs', 'uk', 'de_CH', 'nl', 'en']) {
      final parts = name.split('_');
      final locale = Locale(parts.first, parts.elementAtOrNull(1));
      for (final minor in [123450, -123456789]) {
        final copy = withPlainMinus(MonoMoney.formatMinor(minor, 'EUR', locale: locale));
        expect(copy, isNot(contains(RegExp('[\u00a0\u202f\u2212]'))), reason: name);
        expect(MonoMoney.parseMinor(copy, 'EUR', locale: locale), minor, reason: '$name: "$copy"');
      }
    }
  });
}
