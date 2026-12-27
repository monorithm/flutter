import 'dart:ui' show Locale;

import 'package:intl/intl.dart' show Intl;
import 'package:intl/number_symbols_data.dart' show compactNumberSymbols;

import 'data_locale.dart';
import 'decimal.dart';
import 'number_signs.dart';

/// The short form of [value] for a counter: "950", "1.2K", "12K", "3.4M".
///
/// A number with one digit in its unit has one decimal, and a larger number has none. The unit comes after the round: 999 950 is
/// "1M" and not "1000K".
String compactNumber(NumberSigns signs, Decimal value, {bool plusSign = false}) {
  final name = _nameOf(signs.locale);
  final forms = (compactNumberSymbols[name] ?? compactNumberSymbols['en']!).COMPACT_DECIMAL_SHORT_PATTERN;

  var (scaled, form) = _inUnit(value, value.magnitude - 1, forms);
  if (_short(scaled).magnitude > scaled.magnitude) {
    (scaled, form) = _inUnit(value, value.magnitude, forms);
  }
  final short = _short(scaled);
  final text = signs.around(
    signs.digits(short, signs.number, minGroups: 2),
    signs.number.pattern,
    sign: short.isZero
        ? 0
        : short.isNegative
        ? -1
        : plusSign
        ? 1
        : 0,
  );
  if (form == null) return text;
  final fraction = short.fraction(0);
  final pattern = Intl.pluralLogic<String?>(
    num.parse(fraction.isEmpty ? short.whole : '${short.whole}.$fraction'),
    zero: form['zero'],
    one: form['one'],
    two: form['two'],
    few: form['few'],
    many: form['many'],
    other: form['other'] ?? form.values.first,
    locale: name,
    precision: fraction.length,
    useExplicitNumberCases: false,
  )!;
  // A second pattern, after a semicolon, is for a negative number. A quote is around a text that stays as it is.
  return pattern.split(';').first.replaceAll("'", '').replaceFirst(RegExp('0+'), text);
}

/// The name of the data. Two languages have short units that only one country uses: 1bn in Britain and 1B in the other countries with the
/// same English, and the units of Spain and of Mexico.
String _nameOf(Locale locale) {
  final name = dataLocale(locale);
  final region = locale.countryCode;
  if (name == 'en_GB' && region != 'GB') return 'en';
  final isAmerican = name == 'es_MX' || name == 'es' && !regionsOfSpain.contains(region);
  return isAmerican && region != 'MX' ? 'es_419' : name;
}

/// [value] in the unit of a number with [exponent] zeros, and the patterns of the unit. Null: the locale has no short form.
(Decimal, Map<String, String>?) _inUnit(Decimal value, int exponent, Map<int, Map<String, String>> forms) {
  int? unit;
  for (final one in forms.keys) {
    if (one <= exponent && one > (unit ?? 0)) unit = one;
  }
  final form = forms[unit];
  // The pattern "0" has no unit: the locale writes the full number.
  if (form == null || form.values.every((pattern) => pattern == '0')) {
    return (value, null);
  }
  final zeros = '0'.allMatches(form.values.first.split(';').first).length;
  return (value.shift(zeros - unit! - 1), form);
}

/// Two digits for a number with one digit before the decimal sign or none, and no decimals for a larger number.
Decimal _short(Decimal value) => value.round(value.magnitude > 1 ? 0 : 2 - value.magnitude);
