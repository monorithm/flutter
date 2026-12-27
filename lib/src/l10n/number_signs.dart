import 'dart:ui' show Locale, TextDirection;

import 'package:intl/number_symbols_data.dart' show numberFormatSymbols;

import 'currency_data.dart';
import 'data_locale.dart';
import 'decimal.dart';
import 'direction.dart';

/// The texts around the digits of a number, and the sizes of its groups. In the texts, `-` is the minus sign of the locale, `%` is its
/// percent sign, and `\u00a4` is the symbol of a currency.
class NumberPattern {
  const NumberPattern._({
    required this.prefix,
    required this.suffix,
    required this.negativePrefix,
    required this.negativeSuffix,
    required this.lastGroup,
    required this.otherGroups,
  });

  /// Reads a pattern of Unicode CLDR, for example `#,##,##0.00\u00a0\u00a4`. A second part, after a semicolon, is for a negative number.
  factory NumberPattern.parse(String pattern) => _patterns[pattern] ??= () {
    final parts = pattern.split(';');
    final [prefix, digits, suffix] = _divide(parts.first);
    // Some patterns have brackets for a negative amount. The design has the minus sign for each negative number.
    final own = parts.length > 1 && parts[1].contains('-') ? _divide(parts[1]) : ['-$prefix', '', suffix];
    final groups = digits.split('.').first.split(',');
    final last = groups.length > 1 ? groups.last.length : 0;
    return NumberPattern._(
      prefix: prefix,
      suffix: suffix,
      negativePrefix: own[0],
      negativeSuffix: own[2],
      lastGroup: last,
      otherGroups: groups.length > 2 ? groups[1].length : last,
    );
  }();

  static final Map<String, NumberPattern> _patterns = {};

  static List<String> _divide(String pattern) {
    final digits = RegExp('[#0,.]+').firstMatch(pattern)!;
    return [pattern.substring(0, digits.start), digits[0]!, pattern.substring(digits.end)];
  }

  /// The text before and after a number that is not negative.
  final String prefix, suffix;

  /// The text before and after a negative number.
  final String negativePrefix, negativeSuffix;

  /// The count of digits in the last group, and in each group before it. Zero: the number has no groups.
  final int lastGroup, otherGroups;
}

/// The group sign, the decimal sign, and the pattern of the numbers or of the amounts of a locale.
typedef NumberStyle = ({String group, String decimal, NumberPattern pattern});

/// The signs of the numbers in a locale. The data comes from `package:intl`, with the differences of the regions that it does not have.
class NumberSigns {
  NumberSigns._(
    this.locale, {
    required this.zero,
    required this.minus,
    required this.plus,
    required this.percentSign,
    required this.notANumber,
    required this.infinity,
    required this.minGroups,
    required this.number,
    required this.percent,
    required this._money,
  });

  /// The signs of [locale]. The function keeps them for the next call.
  static NumberSigns of(Locale locale) => _known[locale] ??= _find(locale);

  static final Map<Locale, NumberSigns> _known = {};

  static NumberSigns _find(Locale locale) {
    final name = dataLocale(locale);
    final data = numberFormatSymbols[name] ?? numberFormatSymbols['en']!;
    final region = '${locale.languageCode}_${locale.countryCode}';
    final hasPersianDigits = _persianDigits.contains(region);
    final signs = _of(_regionSigns, region);
    final group = hasPersianDigits ? '\u066c' : signs?[0] ?? data.GROUP_SEP;
    final decimal = hasPersianDigits ? '\u066b' : signs?[1] ?? data.DECIMAL_SEP;
    return NumberSigns._(
      locale,
      zero: hasPersianDigits ? 0x06f0 : data.ZERO_DIGIT.codeUnitAt(0),
      minus: data.MINUS_SIGN.replaceAll('-', '\u2212'),
      plus: data.PLUS_SIGN,
      percentSign: hasPersianDigits ? '\u066a' : data.PERCENT,
      notANumber: data.NAN,
      infinity: data.INFINITY,
      minGroups: _hasLongFirstGroup(name, locale) ? 2 : 1,
      number: (
        group: group,
        decimal: decimal,
        pattern: NumberPattern.parse(hasPersianDigits ? '#,##0' : data.DECIMAL_PATTERN),
      ),
      percent: NumberPattern.parse(
        hasPersianDigits || name == 'es' && !regionsOfSpain.contains(locale.countryCode)
            ? '#,##0%'
            : _percentWithSpace.contains(region)
            ? '#,##0\u00a0%'
            : data.PERCENT_PATTERN,
      ),
      money: (
        // The amounts of two countries have a sign that their numbers do not have.
        group: name == 'de_AT' ? '.' : group,
        decimal: name == 'fr_CH' ? '.' : decimal,
        pattern: NumberPattern.parse(_of(_regionMoney, region) ?? data.CURRENCY_PATTERN),
      ),
    );
  }

  /// The locale of the signs.
  final Locale locale;

  /// The code point of the digit zero.
  final int zero;

  /// The minus sign. It is U+2212, and some locales have a mark for the direction of the text next to it.
  final String minus;

  /// The plus sign, the percent sign, and the texts for a value that is not a number and for an infinite value.
  final String plus, percentSign, notANumber, infinity;

  /// The minimum count of digits before the first group sign. With 2, a number has a group sign from 10 000.
  final int minGroups;

  /// The style of the numbers.
  final NumberStyle number;

  /// The pattern of a percentage. Its signs are those of [number].
  final NumberPattern percent;

  final NumberStyle _money;

  /// The style of an amount in [currency]. The euro has the English signs in English, also in the regions where a number has the
  /// signs of the region.
  NumberStyle money(String currency) =>
      currency == 'EUR' &&
          locale.languageCode == 'en' &&
          !const {'AT', 'ID'}.contains(locale.countryCode) &&
          _of(_regionSigns, 'en_${locale.countryCode}') != null
      ? _englishMoney
      : _money;

  static final NumberStyle _englishMoney = (group: ',', decimal: '.', pattern: NumberPattern.parse('\u00a4#,##0.00'));

  /// The group sign and the decimal sign that an amount has with Latin digits. A user in Kuwait writes 25,000 with them, and the
  /// locale writes the Arabic signs.
  ({String group, String decimal}) latin(NumberStyle style) => zero == 0x30
      ? (group: style.group, decimal: style.decimal)
      : locale.languageCode == 'ps'
      ? (group: '.', decimal: ',')
      : (group: ',', decimal: '.');

  /// The digits of [value] with the signs of [style]. The minus sign is not in the result.
  String digits(Decimal value, NumberStyle style, {int minDecimals = 0, int? minGroups}) {
    final (:group, :decimal, :pattern) = style;
    final whole = value.whole;
    final fraction = value.fraction(minDecimals);
    final parts = <String>[];
    var end = whole.length;
    if (pattern.lastGroup > 0 && end >= pattern.lastGroup + (minGroups ?? this.minGroups)) {
      for (var size = pattern.lastGroup; end > size; size = pattern.otherGroups) {
        parts.add(whole.substring(end - size, end));
        end -= size;
      }
    }
    parts.add(whole.substring(0, end));
    final text = [for (final part in parts.reversed) withOwnDigits(part)].join(group);
    return fraction.isEmpty ? text : '$text$decimal${withOwnDigits(fraction)}';
  }

  /// Latin digits, with the digits of the locale in their places.
  String withOwnDigits(String latin) =>
      zero == 0x30 ? latin : String.fromCharCodes([for (final unit in latin.codeUnits) unit - 0x30 + zero]);

  /// Puts the texts of [pattern] around [digits]. A sign of 1 writes a plus sign, a sign of -1 the minus sign, and 0 no sign.
  String around(String digits, NumberPattern pattern, {int sign = 0, String symbol = ''}) {
    String text(String part) {
      final signed = part.contains('-') ? part.replaceAll('-', sign > 0 ? plus : minus) : part;
      return signed.contains('%') ? signed.replaceAll('%', percentSign) : signed;
    }

    final prefix = text(sign == 0 ? pattern.prefix : pattern.negativePrefix);
    final suffix = text(sign == 0 ? pattern.suffix : pattern.negativeSuffix);
    if (symbol.isEmpty) return '$prefix$digits$suffix';
    // The rule of Unicode: a space that does not break is between a digit and a symbol that ends with a letter, as in "GHS 5".
    final before = prefix.endsWith('\u00a4') && _letterAtEnd.hasMatch(symbol) ? '$symbol\u00a0' : symbol;
    final after = suffix.startsWith('\u00a4') && _letterAtStart.hasMatch(symbol) ? '\u00a0$symbol' : symbol;
    // The period at the end of an Arabic symbol stays at its end, also in a line from left to right.
    final mark = symbol.endsWith('.') && firstStrongDirection(symbol) == TextDirection.rtl ? '\u200f' : '';
    return '${prefix.replaceFirst('\u00a4', before)}$digits'
        '${suffix.replaceFirst('\u00a4', '$after$mark')}';
  }
}

/// The symbol of [currency] in [locale], for example GH\u20b5 in Ghana and GHS in other countries. The code, if there is no symbol.
String currencySymbol(String currency, Locale locale) {
  final code = currency.toUpperCase();
  final data = currencySymbols[code];
  if (data == null) return code;
  final [general, ...others] = data.split('|');
  final byLocale = _symbolsByLocale[code] ??= {
    for (final other in others)
      for (final name in other.substring(other.lastIndexOf('=') + 1).split(' '))
        name: other.substring(0, other.lastIndexOf('=')),
  };
  return localeValue(locale, (name) => byLocale[name]) ?? (general.isEmpty ? code : general);
}

final Map<String, Map<String, String>> _symbolsByLocale = {};

final RegExp _letterAtEnd = RegExp(r'[^\p{S}\p{Z}]$', unicode: true);
final RegExp _letterAtStart = RegExp(r'^[^\p{S}\p{Z}]', unicode: true);

/// The value of [name] in a table whose keys are lists of names.
String? _of(Map<String, String> table, String name) {
  for (final MapEntry(:key, :value) in table.entries) {
    if (key.split(' ').contains(name)) return value;
  }
  return null;
}

/// In these languages, a number of four digits has no group sign: 1234 and 12 345.
bool _hasLongFirstGroup(String name, Locale locale) => switch (name) {
  'be' || 'bg' || 'et' || 'hu' || 'hy' || 'it' || 'it_CH' || 'ka' || 'lv' || 'pl' || 'sl' || 'sq' => true,
  'pt_PT' => locale.countryCode != 'AO',
  'es' => regionsOfSpain.contains(locale.countryCode),
  _ => false,
};

/// The regions where English has a space before the percent sign.
const Set<String> _percentWithSpace = {'en_AT', 'en_DE', 'en_DK', 'en_FI', 'en_NO', 'en_SE'};

/// The locales that have the digits of Persian, different from their language.
const Set<String> _persianDigits = {'pa_PK', 'ur_IN', 'uz_AF'};

/// The group sign and the decimal sign of the regions that differ from the data of their language.
const Map<String, String> _regionSigns = {
  'en_AT en_BE en_DE en_DK en_ES en_ID en_IT en_NL en_PL en_RO en_SI': '.,',
  'fr_LU fr_MA ms_BN ms_ID sw_CD': '.,',
  'en_CZ en_EE en_FI en_HU en_LT en_LV en_NO en_PT en_SE en_SK en_UA': '\u00a0,',
  'es_CR': '\u00a0,',
  'en_FR en_GE': '\u202f,',
  'en_CH': "'.",
  'fr_RW': ',.',
};

/// The pattern of an amount in the regions that differ from the data of their language.
const Map<String, String> _regionMoney = {
  'en_BE en_CZ en_DE en_DK en_EE en_ES en_FI en_FR en_GE en_HU en_IT': '#,##0.00\u00a0\u00a4',
  'en_LT en_LV en_NO en_PL en_PT en_RO en_SE en_SI en_SK en_UA': '#,##0.00\u00a0\u00a4',
  'de_LI en_AT en_MV es_AR es_BO es_CO es_UY fa_AF ms_BN pa_PK uz_AF': '\u00a4\u00a0#,##0.00',
  'es_GQ': '\u00a4#,##0.00',
  'en_CH': '\u00a4\u00a0#,##0.00;\u00a4-#,##0.00',
  'en_NL es_PY': '\u00a4\u00a0#,##0.00;\u00a4\u00a0-#,##0.00',
  'es_CL es_EC es_VE': '\u00a4#,##0.00;\u00a4-#,##0.00',
  'bn_IN': '\u00a4#,##,##0.00',
};
