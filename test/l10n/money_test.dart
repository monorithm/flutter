import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';
import 'package:monorithm_ui/src/l10n/money.dart';

import 'locales.dart';

typedef _Row = (String text, String currency, String locale, int? minor);

void _expectRead(List<_Row> rows) {
  for (final (text, currency, locale, minor) in rows) {
    expect(
      MonoMoney.parseMinor(text, currency, locale: localeOf(locale)),
      minor,
      reason:
          '${text.runes.map((rune) => rune < 0x7f ? String.fromCharCode(rune) : '<${rune.toRadixString(16)}>').join()}'
          ' $currency $locale',
    );
  }
}

String _write(int minor, String currency, String locale) =>
    MonoMoney.formatMinor(minor, currency, locale: localeOf(locale));

void main() {
  test('the count of decimal digits is the count of ISO 4217', () {
    const counts = {
      ...{'EUR': 2, 'USD': 2, 'GHS': 2, 'JPY': 0, 'XOF': 0, 'UGX': 0, 'KWD': 3, 'TND': 3, 'IQD': 3, 'CLF': 4},
      ...{'eur': 2, 'jpy': 0, 'XYZ': 2},
    };
    expect({for (final code in counts.keys) code: MonoMoney.decimals(code)}, counts);
    // The data of most platforms has a different count for these currencies.
    for (final code in [
      ...['AFN', 'ALL', 'COP', 'HUF', 'IDR', 'IRR', 'KPW', 'LAK', 'LBP'],
      ...['MGA', 'MMK', 'PKR', 'RSD', 'SLL', 'SOS', 'SYP', 'YER'],
    ]) {
      expect(MonoMoney.decimals(code), 2, reason: code);
    }
  });

  test('writes the minor unit in the format of the locale', () {
    expect(_write(250000, 'PKR', 'en'), '2,500.00');
    expect(_write(2500000, 'IQD', 'en'), '2,500.000');
    expect(_write(1500, 'JPY', 'ja-JP'), '1,500');
    expect(_write(5, 'EUR', 'en'), '0.05');
    expect(_write(0, 'EUR', 'en'), '0.00');
    expect(_write(123450, 'EUR', 'de-DE'), '1.234,50');
    expect(_write(123450, 'EGP', 'ar-EG'), '\u0661\u066c\u0662\u0663\u0664\u066b\u0665\u0660');
    expect(_write(900719925474099, 'EUR', 'en'), '9,007,199,254,740.99');
    expect(_write(-123450, 'EUR', 'en').replaceAll(',', '').replaceFirst('\u2212', '-'), '-1234.50');
    for (final locale in ['en', 'he', 'ar-EG', 'fa', 'sv', 'nl']) {
      expect(_write(-500, 'EUR', locale), allOf(contains('\u2212'), isNot(contains('-'))), reason: locale);
    }
  });

  test('reads digits, group signs, spaces, the symbol, and a clear decimal sign of a different locale', () {
    _expectRead([
      ...[('15', 'JPY', 'en', 15), ('15', 'EUR', 'en', 1500), ('15', 'KWD', 'en', 15000), ('15', 'eur', 'en', 1500)],
      ...[('2500', 'PKR', 'en-PK', 250000), ('2500', 'HUF', 'hu', 250000), ('2500', 'IQD', 'en', 2500000)],
      ('2500', 'CLF', 'en', 25000000),
      ...[('25.50', 'EUR', 'en', 2550), ('25,50', 'EUR', 'en', 2550), ('25.50', 'EUR', 'de', 2550)],
      ...[('1,234', 'EUR', 'en', 123400), ('1.234', 'EUR', 'de', 123400), ('1.234,5', 'EUR', 'en', 123450)],
      ...[('1,234.50', 'EUR', 'de', 123450), ('1 234,50', 'EUR', 'fr', 123450)],
      ('1\u202f234,50 \u20ac', 'EUR', 'fr', 123450),
      ...[('EUR 25', 'EUR', 'en', 2500), ('12,34,567.50', 'INR', 'hi-IN', 123456750)],
      ("1'234.50", 'CHF', 'de-CH', 123450),
      ...[('\u0661\u0662\u066b\u0665', 'EGP', 'ar-EG', 1250), ('12.5', 'EGP', 'ar-EG', 1250)],
      ('\u0664\u0665', 'GHS', 'ar', 4500),
      ...[('.5', 'EUR', 'en', 50), ('25.', 'EUR', 'en', 2500)],
      // No group starts with a zero: thus the sign is the decimal sign of a different locale.
      ...[('0,500', 'KWD', 'en', 500), ('0.750', 'KWD', 'de', 750), ('00,500', 'KWD', 'en', 500)],
      // The signs of an amount in the locale, which are not the signs of its numbers.
      ...[('1.234', 'JPY', 'de-AT', 1234), ('1,234.50', 'EUR', 'en-DE', 123450)],
      // The symbol or the code, before or after the number.
      ...[('GHS 1,234.50', 'GHS', 'en-GH', 123450), ('GH\u20b5 1,234.50', 'GHS', 'en-GH', 123450)],
      ...[('1\u202f500 F\u202fCFA', 'XOF', 'fr', 1500), ('1 500 F CFA', 'XOF', 'fr', 1500)],
      ...[('100,00 kr.', 'DKK', 'da', 10000), ('SOS 500', 'SOS', 'so', 50000)],
      // One minus sign before the number, as each locale writes it.
      ...[('-5', 'EUR', 'en', -500), ('\u22125,00', 'EUR', 'sv', -500), ('-\u20ac5.50', 'EUR', 'en', -550)],
      ...[('\u20ac -5,50', 'EUR', 'nl', -550), ('\u2212\u20ac7.50', 'EUR', 'en', -750), ('-0', 'EUR', 'en', 0)],
    ]);
  });

  test('with Latin digits, the signs are the signs of the locale for these digits', () {
    _expectRead([
      ...[('25,000', 'KWD', 'ar-KW', 25000000), ('25,000.500', 'KWD', 'ar-KW', 25000500)],
      ...[('1.234', 'KWD', 'ar-KW', 1234), ('25,000', 'EGP', 'ar-EG', 2500000), ('25,000', 'INR', 'ur-IN', 2500000)],
      // With the Arabic digits, a Latin comma can be the group sign or the decimal sign.
      ('\u0662\u0665,\u0660\u0660\u0660', 'KWD', 'ar-KW', null),
      ('\u0662\u0665,\u0665\u0660', 'EGP', 'ar-EG', 2550),
      ('\u0662\u0665\u066c\u0660\u0660\u0660\u066b\u0665\u0660\u0660', 'KWD', 'ar-KW', 25000500),
    ]);
  });

  test('reads a symbol with a period, the full-width signs, and a text with signs that a user cannot see', () {
    _expectRead([
      ...[('Rs.1,250', 'MUR', 'en-MU', 125000), ('Rs. 50', 'MUR', 'en-MU', 5000), ('S/.50.00', 'PEN', 'es-PE', 5000)],
      ...[('50 kr.', 'NOK', 'nb', 5000), ('50 kr', 'DKK', 'da', 5000), ('kr.50', 'DKK', 'da', 5000)],
      ...[('\u00a52,500', 'JPY', 'ja', 2500), ('\uffe525.50', 'CNY', 'zh-CN', 2550)],
      ...[('\uff12\uff0c\uff15\uff10\uff10', 'JPY', 'ja', 2500), ('\u202d25.50\u202c', 'EUR', 'en', 2550)],
      ('25\u200b000', 'EUR', 'en', 2500000),
      // This mark shows the digits in the opposite sequence, and a raised digit is not a part of the amount.
      ...[('\u202e25.50', 'EUR', 'en', null), ('25.50\u00b2', 'EUR', 'en', null)],
    ]);
  });

  test('a text with two meanings is not an amount', () {
    _expectRead([
      // 50, or 0.50: the period is a part of the short name, or it is the decimal sign.
      ...[('S/.50', 'PEN', 'es-PE', null), ('Rs.50', 'MUR', 'en-MU', null), ('EUR.50', 'EUR', 'en', null)],
      (r'$.50', 'USD', 'en-US', 50),
      // 25, or 25 thousand: in France, the point is not the group sign, and not the decimal sign.
      ...[('25.000', 'KWD', 'fr', null), ('25.5', 'KWD', 'fr', 25500), ('25,000', 'KWD', 'fr', 25000)],
      // A short symbol can be a different currency.
      ...[(r'$25', 'HKD', 'en-HK', null), (r'HK$25', 'HKD', 'en-HK', 2500)],
    ]);
  });

  test('an amount with too many digits, wrong groups, or other characters is not an amount', () {
    _expectRead([
      ...[('2.555', 'EUR', 'en', null), ('1.5', 'JPY', 'en', null), ('1,50', 'JPY', 'en', null)],
      ...[('1234,567', 'EUR', 'en', null), ('1,2,3', 'EUR', 'en', null), ('5e3', 'EUR', 'en', null)],
      ...[('.', 'EUR', 'en', null), ('', 'EUR', 'en', null), ('abc', 'EUR', 'en', null)],
      ...[('99999999999999999', 'EUR', 'en', null), ('99999999999999999999999999', 'EUR', 'en', null)],
      // Three decimal digits after a zero. It is not 125 or 123,456.
      ...[('0,125', 'EUR', 'en', null), ('0.125', 'EUR', 'de', null), ('0,123,456', 'EUR', 'en', null)],
      // A symbol in the middle can be a decimal sign: 5.50, not 550.
      ...[('5\u20ac50', 'EUR', 'fr', null), ('1\u20ac234', 'EUR', 'en', null)],
      // A space divides groups of three digits only.
      ...[('25 50', 'EUR', 'fr', null), ('1 2345', 'EUR', 'fr', null), ('25, 50', 'EUR', 'en', null)],
      ('1,23,456,789', 'EUR', 'en', null),
      // A minus sign at a different place, or two of them. In "50,-" the hyphen tells that there are no cents.
      ...[('5-', 'EUR', 'en', null), ('5-3', 'EUR', 'en', null), ('--5', 'EUR', 'en', null)],
      ...[('-\u20ac-5', 'EUR', 'en', null), ('-', 'EUR', 'en', null), ('50,-', 'EUR', 'nl', null)],
    ]);
  });

  test('reads each amount that it writes, in each locale, also with its symbol', () {
    final wrong = <String>[];
    const locales = [
      ...[
        'en',
        'en-IN',
        'de',
        'de-AT',
        'de-CH',
        'fr',
        'fr-CH',
        'sv',
        'he',
        'ar-EG',
        'ar-MA',
        'fa',
        'hi',
        'my',
        'fy',
        'ja',
      ],
      ...[
        'en-DE',
        'en-CH',
        'en-GH',
        'es',
        'es-PE',
        'da',
        'pt-PT',
        'ps',
        'ur-IN',
        'uz-AF',
        'bn',
        'ta',
        'hy',
        'lv',
        'sr',
      ],
      ...unknownLocales,
    ];
    for (final locale in locales) {
      final formats = MonoIntlFormats(localeOf(locale));
      for (final currency in ['EUR', 'JPY', 'KWD', 'INR', 'PEN', 'AED', 'XOF', 'GHS', 'NGN', 'CLF']) {
        for (final minor in [0, 1, 50, 500, 1234, 123456, 1234567890, -1, -50, -123450, 9007199254740991]) {
          for (final text in [_write(minor, currency, locale), formats.moneyMinor(minor, currency)]) {
            final read = MonoMoney.parseMinor(text, currency, locale: localeOf(locale));
            if (read != minor) {
              wrong.add('$locale $currency $minor $read: ${text.runes.map((r) => r.toRadixString(16))}');
            }
          }
        }
      }
    }
    expect(wrong, isEmpty);
  });

  test('gives the amount in the major unit for a calculation', () {
    expect(MonoMoney.parseAmount('1.234,5', 'EUR', locale: localeOf('de-DE')), 1234.5);
    expect(MonoMoney.parseAmount('1500', 'JPY', locale: localeOf('ja-JP')), 1500);
    expect(MonoMoney.parseAmount('2.555', 'GHS', locale: localeOf('en-GH')), isNull);
    expect(
      [MonoMoney.toAmount(-5, 'KWD'), MonoMoney.toAmount(2550, 'EUR'), MonoMoney.toAmount(7, 'XOF')],
      [-0.005, 25.5, 7],
    );
  });

  test('the symbol has its side and a sample of an amount', () {
    MonoMoneyAffix affix(String currency, String locale) => MonoMoney.affix(currency, locale: localeOf(locale));
    expect(affix('GHS', 'en-GH'), (symbol: 'GH\u20b5', isAtStart: true, sample: '0.00'));
    expect(affix('EUR', 'de-DE'), (symbol: '\u20ac', isAtStart: false, sample: '0,00'));
    expect(affix('IQD', 'en'), (symbol: 'IQD', isAtStart: true, sample: '0.000'));
    expect(affix('JPY', 'en').sample, '0');
    expect(affix('USD', 'en-GH').symbol, r'US$');
    expect(affix('GHS', 'ak').symbol, 'GH\u20b5');
  });

  test('with no locale, the format is the format of the device', () {
    expect(MonoMoney.formatMinor(123450, 'EUR'), '1,234.50');
    expect(MonoMoney.parseMinor('1,234.50', 'EUR'), 123450);
  });
}
