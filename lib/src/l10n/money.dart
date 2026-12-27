import 'dart:ui' show Locale, PlatformDispatcher;

import 'decimal.dart';
import 'digits.dart';
import 'number_signs.dart';

/// The symbol of a currency in a locale, its place, and the amount zero.
typedef MonoMoneyAffix = ({
  /// The symbol, for example "GH\u20b5" or "\u20ac". The code, if the currency has no symbol in the locale.
  String symbol,

  /// The symbol is before the number, at the start of the line. If not, it is after the number.
  bool isAtStart,

  /// The amount zero in the number format of the locale, with no symbol, for example "0.00" or "0,00".
  String sample,
});

/// The amounts of money.
///
/// The design stores an amount as an integer of the minor unit with the ISO 4217 code of its currency: 2550 and EUR are 25.50 euros. Thus
/// an amount is always exact. The functions of this class write that integer, and they read the text of a person.
///
/// For an amount with the symbol of its currency, use `MonoFormats`.
abstract final class MonoMoney {
  /// The count of decimal digits of [currency] in ISO 4217: 2 for EUR, 0 for JPY, and 3 for KWD.
  ///
  /// The data of a platform is not the same everywhere: for the Indonesian rupiah, one platform gives 0 decimal digits and a different one
  /// gives 2. The count of this function is the same in each app and in each server. A code that is not known has 2 decimal digits.
  static int decimals(String currency) => _decimals[currency.toUpperCase()] ?? 2;

  /// Writes an integer of the minor unit in the format of [locale], with no symbol: "1,234.50", "1.234,50".
  ///
  /// A negative amount has the true minus sign, U+2212. [parseMinor] and [parseAmount] read this text, but most programs do not: for a
  /// file or a calculation, use the integer. [locale] is the locale of the device, if there is no value.
  static String formatMinor(int minor, String currency, {Locale? locale}) {
    final format = _MoneyFormat.of(currency, locale);
    final text = format.signs.digits(Decimal.minor(minor, format.decimals), format.style, minDecimals: format.decimals);
    return minor < 0 ? '${format.signs.minus}$text' : text;
  }

  /// Reads the text of an amount, and gives the integer of the minor unit: "25.50" and EUR are 2550.
  ///
  /// The text can have the symbol or the code of the currency, one minus sign, the group signs and the decimal sign of [locale], and the
  /// digits of each script. The result is null for a text that is not an amount, for a text with two meanings, for example "25.000" where
  /// the point is not a sign of the locale, and for an amount with too many decimal digits: the function never rounds. It reads each text
  /// that [formatMinor] writes.
  static int? parseMinor(String text, String currency, {Locale? locale}) {
    final format = _MoneyFormat.of(currency, locale);
    final results = {for (final reading in format.readings(text)) format.minorOf(reading)}..remove(null);
    // With two meanings, the field asks the user. It does not guess.
    return results.length == 1 ? results.single : null;
  }

  /// Reads the text of an amount as [parseMinor] does, and gives the amount in the major unit: "25.50" and EUR are 25.5.
  ///
  /// The result is for a calculation that is not exact, for example a chart. Store the integer of [parseMinor].
  static num? parseAmount(String text, String currency, {Locale? locale}) {
    final minor = parseMinor(text, currency, locale: locale);
    return minor == null ? null : toAmount(minor, currency);
  }

  /// The amount in the major unit: 2550 and EUR are 25.5.
  static num toAmount(int minor, String currency) {
    var amount = minor as num;
    final unit = [1, 10, 100, 1000, 10000][decimals(currency)];
    if (unit > 1) amount = minor / unit;
    return amount;
  }

  /// The symbol of [currency] in [locale], its place, and the amount zero. A field shows them around the number of the user.
  static MonoMoneyAffix affix(String currency, {Locale? locale}) {
    final format = _MoneyFormat.of(currency, locale);
    return (
      symbol: currencySymbol(currency, format.signs.locale),
      isAtStart: format.style.pattern.prefix.contains('\u00a4'),
      sample: formatMinor(0, currency, locale: locale),
    );
  }

  /// The currencies that do not have two decimal digits in ISO 4217. BYR is not active since 2016, for amounts of that time.
  static const Map<String, int> _decimals = {
    ...{'BIF': 0, 'BYR': 0, 'CLP': 0, 'DJF': 0, 'GNF': 0, 'ISK': 0, 'JPY': 0},
    ...{'KMF': 0, 'KRW': 0, 'PYG': 0, 'RWF': 0, 'UGX': 0, 'UYI': 0, 'VND': 0},
    ...{'VUV': 0, 'XAF': 0, 'XOF': 0, 'XPF': 0},
    ...{'BHD': 3, 'IQD': 3, 'JOD': 3, 'KWD': 3, 'LYD': 3, 'OMR': 3, 'TND': 3},
    ...{'CLF': 4, 'UYW': 4},
  };
}

/// The digits and the signs of a text that can be an amount.
class _Reading {
  const _Reading(this.plain, this.group, this.decimal, {required this.isNegative});

  /// The digits in Latin, with the signs: a point, a comma, a space, an apostrophe, g (only groups), and d (only decimals).
  final String plain;

  /// The signs that the user can mean with these digits.
  final String group, decimal;

  /// The text has a minus sign.
  final bool isNegative;
}

/// The reader of the amounts in one currency and one locale.
class _MoneyFormat {
  _MoneyFormat._(this.currency, this.signs) : decimals = MonoMoney.decimals(currency), style = signs.money(currency);

  static _MoneyFormat of(String currency, Locale? locale) {
    final code = currency.toUpperCase();
    final signs = NumberSigns.of(locale ?? PlatformDispatcher.instance.locale);
    return _known[(code, signs)] ??= _MoneyFormat._(code, signs);
  }

  static final Map<(String, NumberSigns), _MoneyFormat> _known = {};

  final String currency;
  final NumberSigns signs;
  final int decimals;
  final NumberStyle style;

  /// The symbol and the code. The longer one is first, because one can be a part of the other: "S" and SOS, "AUD$" and AUD. The period at
  /// the end of a symbol is optional: "50 kr." and "50 kr" are the same amount.
  late final List<String> _names = () {
    final symbol = _simple(currencySymbol(currency, signs.locale));
    return {symbol, if (symbol.endsWith('.')) symbol.substring(0, symbol.length - 1), currency}.toList()
      ..sort((a, b) => b.length - a.length);
  }();

  /// A text can have two meanings when a point comes directly after a name that ends with a letter: in "Rs.50", the point is a part of
  /// the name, and in "EUR.50" it is a decimal sign. The result has each reading.
  List<_Reading> readings(String text) {
    var rest = _simple(text);
    var isNegative = false;
    // Takes one minus sign away. A second one stays, and then the text is not an amount.
    void takeMinus() {
      final sign = isNegative ? null : _minusAtStart.matchAsPrefix(rest);
      if (sign == null) return;
      isNegative = true;
      rest = rest.substring(sign.end);
    }

    takeMinus();
    var isDotted = false;
    for (final name in _names) {
      final before = rest;
      rest = _withoutName(rest, name);
      isDotted |= rest != before && before.startsWith('$name.') && !_currencySignAtEnd.hasMatch(name);
    }
    takeMinus();
    return [
      ?_read(rest, isNegative),
      // The point is the first character of the rest.
      if (isDotted) ?_read(rest.substring(1).trimLeft(), isNegative),
    ];
  }

  /// Removes the name of the currency from the start or the end. In the middle it is not clear: 5 EUR 50 is 5.50 in one country.
  static String _withoutName(String text, String name) {
    if (text.startsWith(name)) return text.substring(name.length).trimLeft();
    for (final end in [name, '$name.']) {
      if (text.endsWith(end)) {
        return text.substring(0, text.length - end.length).trimRight();
      }
    }
    return text;
  }

  /// The digits and the signs of a text with no name of a currency. Null: a different character.
  _Reading? _read(String text, bool isNegative) {
    final latin = signs.latin(style);
    final plain = StringBuffer();
    var isLatin = true;
    for (final rune in text.runes) {
      final sign = String.fromCharCode(rune);
      if (digitValue(rune) case final value?) {
        plain.write(value);
        isLatin &= rune < 0x80;
      } else if (sign == '.' || sign == ',' || sign == ' ') {
        plain.write(sign);
      } else if (sign == "'" || sign == '\u2019') {
        // The signs that only divide groups: the apostrophes, the Arabic sign, and a special sign of the locale.
        plain.write("'");
      } else if (sign == '\u066c' || sign == style.group || sign == latin.group) {
        plain.write('g');
      } else if (sign == '\u066b' || sign == style.decimal || sign == latin.decimal) {
        plain.write('d');
      } else {
        return null;
      }
    }
    return _Reading(
      plain.toString(),
      isLatin ? latin.group : style.group,
      isLatin ? latin.decimal : style.decimal,
      isNegative: isNegative,
    );
  }

  /// The integer of the minor unit, or null for a text that is not an amount.
  int? minorOf(_Reading reading) {
    final plain = reading.plain;
    final at = _decimalPosition(reading);
    if (at == null || !_digit.hasMatch(plain)) return null;
    final whole = at < 0 ? plain : plain.substring(0, at);
    final fraction = at < 0 ? '' : plain.substring(at + 1);
    if (fraction.length > decimals) return null;
    final minor = int.tryParse('0${whole.replaceAll(_notDigit, '')}${fraction.padRight(decimals, '0')}');
    // A larger integer is not exact on the web, and most servers cannot read it.
    if (minor == null || minor > 9007199254740991) return null;
    // Zero has no sign.
    final signed = reading.isNegative && minor > 0 ? -minor : minor;
    if (!_notDigit.hasMatch(whole) || _grouped.hasMatch(whole)) return signed;
    // A locale can have different groups. The field reads each amount that it writes.
    final own = MonoMoney.formatMinor(signed, currency, locale: signs.locale);
    final written = readings(own).firstOrNull?.plain ?? '';
    final end = written.length - (decimals > 0 ? decimals + 1 : 0);
    return end > 0 && written.substring(0, end) == whole ? signed : null;
  }

  /// The position of the decimal sign, or -1 for an amount with no decimal digits. Null: the sign can have two meanings.
  static int? _decimalPosition(_Reading reading) {
    final plain = reading.plain;
    final all = plain.replaceAll(_digit, '');
    // A sign that occurs two times divides groups. The spaces, the apostrophes, and the Arabic group sign always do.
    if (all.isEmpty) return -1;
    final last = all[all.length - 1];
    if (!'.,d'.contains(last) || all.indexOf(last) != all.length - 1) return -1;
    final at = plain.lastIndexOf(last);
    // A sign that occurs alone, with three digits after it: 1,234. With a different count of digits, or with only zeros before it, it
    // can only be a decimal sign: 25,50 and 0,500.
    final isOpen =
        last != 'd' && all.length == 1 && plain.length - at - 1 == 3 && _notZero.hasMatch(plain.substring(0, at));
    if (!isOpen || last == reading.decimal) return at;
    return last == reading.group ? -1 : null;
  }

  /// The text with no invisible characters, with one type of space, and with one form of each sign: "F CFA", "\u00a5".
  static String _simple(String text) => text
      .replaceAll(_invisible, '')
      .replaceAllMapped(_fullWidth, (match) {
        final unit = match[0]!.codeUnitAt(0);
        return unit < 0xffe0
            ? String.fromCharCode(unit - 0xfee0)
            : '\u00a2\u00a3\u00ac\u00af\u00a6\u00a5\u20a9'[unit - 0xffe0];
      })
      .replaceAll(_spaces, ' ')
      .trim();

  /// The marks of the direction of a text, and the spaces with no width. Some programs put them around an amount. U+202E is not here: it
  /// shows the digits in the opposite sequence.
  static final RegExp _invisible = RegExp(r'[\u200b-\u200f\u061c\u202a-\u202d\u2060\u2066-\u2069\ufeff]');

  /// The full-width forms of ASCII and of the signs of the currencies, for example from a Japanese keyboard.
  static final RegExp _fullWidth = RegExp(r'[\uff01-\uff5e\uffe0-\uffe6]');

  static final RegExp _spaces = RegExp(r'\s+');
  static final RegExp _minusAtStart = RegExp(r'[-\u2212]\s*');
  static final RegExp _currencySignAtEnd = RegExp(r'\p{Sc}$', unicode: true);
  static final RegExp _digit = RegExp('[0-9]');
  static final RegExp _notDigit = RegExp('[^0-9]');
  static final RegExp _notZero = RegExp('[1-9]');

  /// A whole amount with group signs. The signs are the same sign, with three digits after each of them. In India, the groups before the
  /// last one have two digits. An amount does not start with a zero.
  static final RegExp _grouped = RegExp(
    r"^[1-9]\d{0,2}([.,' g])(?:\d{3}\1)*\d{3}$|^[1-9]\d?([.,' g])(?:\d{2}\2)+\d{3}$",
  );
}
