import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

import 'compact_number.dart';
import 'date_text.dart';
import 'decimal.dart';
import 'money.dart';
import 'locale_words.dart';
import 'name_order.dart';
import 'number_signs.dart';

/// The parts of a date that a text has. The locale tells the sequence of the parts and the signs between them.
enum MonoDateStyle {
  /// Only numbers: 07/10/2026. In some countries, the month is first: use it only in a table with little space.
  numeric,

  /// The short name of the month: 7 Oct 2026.
  medium,

  /// The full name of the month: 7 October 2026.
  long,

  /// The full name of the month and the day of the week: Wednesday, 7 October 2026.
  full,
}

/// The names of one day of the week.
@immutable
class MonoWeekday {
  /// Makes the names of a day.
  const MonoWeekday(this.day, {required this.name, required this.short, required this.narrow});

  /// The day, from [DateTime.monday] to [DateTime.sunday].
  final int day;

  /// The full name: Monday. Give it to assistive technology in place of a shorter one.
  final String name;

  /// The short name: Mon.
  final String short;

  /// The shortest name: M. Two days can have the same one.
  final String narrow;

  @override
  bool operator ==(Object other) =>
      other is MonoWeekday && other.day == day && other.name == name && other.short == short && other.narrow == narrow;

  @override
  int get hashCode => Object.hash(day, name, short, narrow);

  @override
  String toString() => 'MonoWeekday($name)';
}

/// The formats of the numbers, the amounts, the dates, and the lists of the package, in one locale.
///
/// [MonoIntlFormats] is the default. An app that needs a different format extends it, and gives it with [MonoFormatsScope]:
///
/// ```dart
/// class ShortDates extends MonoIntlFormats {
///   ShortDates(super.locale);
///   @override
///   String dayMonth(DateTime date) => '${date.day}.${date.month}.';
/// }
/// ```
///
/// Each negative number has the true minus sign, U+2212. A number that is zero after its round has no sign.
///
/// A phone number has a format of its own: `MonoPhoneField.format`.
abstract class MonoFormats {
  /// Makes the formats.
  const MonoFormats();

  /// The formats for [context].
  ///
  /// They come from the nearest [MonoFormatsScope]. With no scope, they are the default formats for the locale of the app, and the time has
  /// 24 hours when the user selected them on the device. [locale] replaces the locale of the context.
  static MonoFormats of(BuildContext context, {Locale? locale}) {
    final scope = context.dependOnInheritedWidgetOfExactType<_FormatsScope>()?.formats;
    if (scope != null) {
      return locale == null || locale == scope.locale ? scope : scope.withLocale(locale);
    }
    return MonoIntlFormats(
      locale ?? Localizations.maybeLocaleOf(context) ?? PlatformDispatcher.instance.locale,
      // The device tells only that the user selected 24 hours. Without that selection, the locale decides.
      is24Hour: MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false ? true : null,
    );
  }

  /// The locale of the texts.
  Locale get locale;

  /// The same formats in a different locale. The default gives [MonoIntlFormats].
  MonoFormats withLocale(Locale locale) => MonoIntlFormats(locale);

  /// A number with its group signs: 1,234.5.
  ///
  /// It has [maxDecimals] decimals or less, and 3 with no value. The zeros at the end show only up to [minDecimals]. With [plusSign], a
  /// number that is more than zero has a plus sign.
  String number(num value, {int? minDecimals, int? maxDecimals, bool plusSign = false});

  /// The digits of [value] with no group sign, for example for a year, a page, or a part of a time. [minLength] adds zeros at the start.
  String digits(int value, {int minLength = 1});

  /// A short number for a counter: 950, 1.2K, 12K, 3.4M.
  String compact(num value, {bool plusSign = false});

  /// A percentage: 0.25 is 25%. It has [decimals] decimals, and none with no value.
  String percent(num fraction, {int? decimals, bool plusSign = false});

  /// An amount in the major unit with the symbol of its currency: "\u20ac1,234.50" or "GHS 1,234.50".
  ///
  /// [currency] is the ISO 4217 code. The amount has the decimals of the currency (see [MonoMoney.decimals]), or [decimals].
  String money(num amount, String currency, {int? decimals, bool plusSign = false});

  /// The same text as [money], from the integer of the minor unit: 123450 is 1,234.50. It is exact for each amount.
  String moneyMinor(int minor, String currency, {bool plusSign = false});

  /// A date. The time of [date] does not show.
  String date(DateTime date, {MonoDateStyle style = MonoDateStyle.medium});

  /// The month and the year: October 2026.
  String monthYear(DateTime date);

  /// The day and the short name of the month: 7 Oct.
  String dayMonth(DateTime date);

  /// The names of the seven days, from the first day of the week in the region of the locale.
  List<MonoWeekday> get weekdays;

  /// The first day of the week, from [DateTime.monday] to [DateTime.sunday].
  int get firstDayOfWeek;

  /// The time of a day, in hours and minutes: 15:05 or 3:05 PM.
  String time(DateTime date);

  /// The date and the time in one text: 7 Oct 2026, 15:05.
  ///
  /// It must contain the text of [date] in the same style: a component leaves out the year with a replacement of this part.
  String dateTime(DateTime date, {MonoDateStyle style = MonoDateStyle.medium});

  /// The time of a media item: 0:14, 12:03, 1:02:03. It rounds down. A negative time is 0:00.
  String clock(Duration time);

  /// The size of a file: 240 KB, 1.4 MB. 1 KB is 1000 bytes, and a file of less than 1 KB has 1 KB.
  ///
  /// With [roundUp], the size of a file that is a small amount more than a limit does not show the limit.
  String fileSize(int bytes, {bool roundUp = false});

  /// The part of a file that is complete, in the unit of the full file: "96" and "240 KB".
  ({String done, String total}) fileProgress(int done, int total);

  /// The items as one text: "A, B, and C", or with [or] "A, B, or C".
  String list(List<String> items, {bool or = false});

  /// The minus sign of the locale. It is U+2212, and it can have marks for the direction of the text.
  String get minusSign;

  /// The sign between the groups of a number: a comma in English.
  String get groupSign;

  /// The sign before the decimals of a number: a point in English.
  String get decimalSign;

  /// Tells if the name [a] comes before the name [b], for `List.sort`. With [numeric], "Unit 2" comes before "Unit 10".
  int compare(String a, String b, {bool numeric = false});
}

/// The formats that come from the data of `package:intl`.
///
/// Each locale has formats. A language with no data has the formats of the nearest language, or those of English in its region.
@immutable
class MonoIntlFormats extends MonoFormats {
  /// Makes the formats of [locale]. [is24Hour] selects the 24 hours or the 12 hours of the time, and with no value the locale selects them.
  const MonoIntlFormats(this.locale, {this.is24Hour});

  @override
  final Locale locale;

  /// The time has 24 hours (true) or 12 hours (false). Null: the usual hours of the locale.
  final bool? is24Hour;

  NumberSigns get _signs => NumberSigns.of(locale);
  DateText get _dates => DateText.of(locale);

  @override
  MonoFormats withLocale(Locale locale) => MonoIntlFormats(locale, is24Hour: is24Hour);

  /// Writes a number that can be infinite. [shift] is 2 for a percentage.
  String _write(
    num value,
    NumberStyle style, {
    int min = 0,
    required int max,
    int shift = 0,
    bool plusSign = false,
    String symbol = '',
  }) {
    final signs = _signs;
    if (value.isNaN) {
      return signs.around(signs.notANumber, style.pattern, symbol: symbol);
    }
    final int sign;
    final String digits;
    if (value.isInfinite) {
      sign = value < 0 ? -1 : 1;
      digits = signs.infinity;
    } else {
      final decimal = Decimal.of(value).shift(shift).round(max);
      // A fall that is zero after its round gets no sign.
      sign = decimal.isZero
          ? 0
          : decimal.isNegative
          ? -1
          : 1;
      digits = signs.digits(decimal, style, minDecimals: min);
    }
    return signs.around(digits, style.pattern, sign: sign > 0 && !plusSign ? 0 : sign, symbol: symbol);
  }

  @override
  String number(num value, {int? minDecimals, int? maxDecimals, bool plusSign = false}) {
    final min = minDecimals ?? 0;
    final max = maxDecimals ?? (min > 3 ? min : 3);
    return _write(value, _signs.number, min: min < max ? min : max, max: max, plusSign: plusSign);
  }

  @override
  String digits(int value, {int minLength = 1}) {
    final digits = _signs.withOwnDigits(value.abs().toString().padLeft(minLength, '0'));
    return value < 0 ? '$minusSign$digits' : digits;
  }

  @override
  String compact(num value, {bool plusSign = false}) =>
      value.isFinite ? compactNumber(_signs, Decimal.of(value), plusSign: plusSign) : number(value, plusSign: plusSign);

  @override
  String percent(num fraction, {int? decimals, bool plusSign = false}) {
    final signs = _signs;
    return _write(
      fraction,
      (group: signs.number.group, decimal: signs.number.decimal, pattern: signs.percent),
      min: decimals ?? 0,
      max: decimals ?? 0,
      shift: 2,
      plusSign: plusSign,
    );
  }

  @override
  String money(num amount, String currency, {int? decimals, bool plusSign = false}) {
    final count = decimals ?? MonoMoney.decimals(currency);
    return _write(
      amount,
      _signs.money(currency.toUpperCase()),
      min: count,
      max: count,
      plusSign: plusSign,
      symbol: currencySymbol(currency, locale),
    );
  }

  @override
  String moneyMinor(int minor, String currency, {bool plusSign = false}) {
    final signs = _signs;
    final style = signs.money(currency.toUpperCase());
    final decimals = MonoMoney.decimals(currency);
    return signs.around(
      signs.digits(Decimal.minor(minor, decimals), style, minDecimals: decimals),
      style.pattern,
      sign: minor > 0 && !plusSign ? 0 : minor.sign,
      symbol: currencySymbol(currency, locale),
    );
  }

  @override
  String date(DateTime date, {MonoDateStyle style = MonoDateStyle.medium}) => _dates.write(date, switch (style) {
    MonoDateStyle.numeric => 'yMd',
    MonoDateStyle.medium => 'yMMMd',
    MonoDateStyle.long => 'yMMMMd',
    MonoDateStyle.full => 'yMMMMEEEEd',
  });

  @override
  String monthYear(DateTime date) => _dates.write(date, 'yMMMM');

  @override
  String dayMonth(DateTime date) => _dates.write(date, 'MMMd');

  @override
  int get firstDayOfWeek => _dates.firstDayOfWeek;

  @override
  List<MonoWeekday> get weekdays {
    final symbols = _dates.symbols;
    final first = firstDayOfWeek;
    return [
      for (var i = 0; i < 7; i++)
        if ((first + i) % 7 case final day)
          MonoWeekday(
            // The data starts with Sunday, which is the day 7 in Dart.
            day == 0 ? DateTime.sunday : day,
            name: symbols.STANDALONEWEEKDAYS[day],
            short: symbols.STANDALONESHORTWEEKDAYS[day],
            narrow: symbols.STANDALONENARROWWEEKDAYS[day],
          ),
    ];
  }

  @override
  String time(DateTime date) => _dates.time(date, is24Hour: is24Hour ?? _dates.is24Hour);

  @override
  String dateTime(DateTime date, {MonoDateStyle style = MonoDateStyle.medium}) {
    // The patterns of the locale start with the longest style.
    final pattern = _dates.symbols.DATETIMEFORMATS[3 - style.index];
    return pattern
        .replaceAll("'", '')
        .replaceFirst('{1}', this.date(date, style: style))
        .replaceFirst('{0}', time(date));
  }

  @override
  String clock(Duration time) {
    final total = time.isNegative ? 0 : time.inSeconds;
    final (hours, minutes) = (total ~/ 3600, total % 3600 ~/ 60);
    final seconds = digits(total % 60, minLength: 2);
    return hours > 0 ? '${digits(hours)}:${digits(minutes, minLength: 2)}:$seconds' : '${digits(minutes)}:$seconds';
  }

  @override
  String fileSize(int bytes, {bool roundUp = false}) {
    final unit = _byteUnit(bytes);
    final decimal = _inUnit(
      // A file of less than 1 KB has 1 KB, and a file with no bytes has 0 KB.
      bytes <= 0
          ? 0
          : bytes < 1000
          ? 1000
          : bytes,
      unit,
      roundUp ? DecimalRounding.up : DecimalRounding.half,
    );
    final signs = _signs;
    return localeByteUnit(locale, unit).replaceFirst('#', signs.digits(decimal, signs.number));
  }

  @override
  ({String done, String total}) fileProgress(int done, int total) {
    final unit = _byteUnit(total);
    final signs = _signs;
    final decimals = _byteDecimals(total, unit);
    final part = Decimal.of(done < total ? (done < 0 ? 0 : done) : total)
        .shift(-3 * unit)
        // It rounds down, because the part is the total only when the file is complete.
        .round(decimals, done < total ? DecimalRounding.down : DecimalRounding.half);
    return (done: signs.digits(part, signs.number), total: fileSize(total));
  }

  /// The number of times that 1000 is in the unit: 1 for KB, 2 for MB. A size that is 1000 after its round is 1 of the next unit.
  static int _byteUnit(int bytes) {
    var unit = 1;
    while (unit < 4 && Decimal.of(bytes).shift(-3 * unit).round(0).magnitude > 3) {
      unit += 1;
    }
    return unit;
  }

  /// One decimal for a size of less than 10.
  static int _byteDecimals(int bytes, int unit) => Decimal.of(bytes).shift(-3 * unit).magnitude > 1 ? 0 : 1;

  static Decimal _inUnit(int bytes, int unit, DecimalRounding rounding) =>
      Decimal.of(bytes)
          .shift(-3 * unit)
          .round(rounding == DecimalRounding.up ? 1 : _byteDecimals(bytes, unit), rounding);

  @override
  String list(List<String> items, {bool or = false}) => localeList(locale, items, or: or);

  @override
  String get minusSign => _signs.minus;

  @override
  String get groupSign => _signs.number.group;

  @override
  String get decimalSign => _signs.number.decimal;

  @override
  int compare(String a, String b, {bool numeric = false}) => NameOrder.of(locale).compare(a, b, numeric: numeric);

  @override
  bool operator ==(Object other) =>
      other is MonoIntlFormats &&
      other.runtimeType == runtimeType &&
      other.locale == locale &&
      other.is24Hour == is24Hour;

  @override
  int get hashCode => Object.hash(runtimeType, locale, is24Hour);
}

/// Gives [formats] to the widgets of the package below it.
class MonoFormatsScope extends StatelessWidget {
  /// Makes the scope.
  const MonoFormatsScope({required this.formats, required this.child, super.key});

  /// The formats of the app.
  final MonoFormats formats;

  /// The part of the app that uses the formats.
  final Widget child;

  @override
  Widget build(BuildContext context) => _FormatsScope(formats: formats, child: child);
}

/// It is an [InheritedTheme], thus a surface that its widgets open has the same formats.
class _FormatsScope extends InheritedTheme {
  const _FormatsScope({required this.formats, required super.child});

  final MonoFormats formats;

  @override
  Widget wrap(BuildContext context, Widget child) => _FormatsScope(formats: formats, child: child);

  @override
  bool updateShouldNotify(_FormatsScope oldWidget) => formats != oldWidget.formats;
}
