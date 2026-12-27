import 'dart:math' as math;
import 'dart:ui' show Locale;

import 'mono_date.dart';

/// A day in the numbers of a calendar. The first month of a year is 1.
typedef MonoCalendarDay = ({int year, int month, int day});

/// The calendar of a date picker: its years, its months, and their names. The value of the field stays a [MonoDate], which is
/// Gregorian.
///
/// The package has the Gregorian, the Buddhist, and the Persian calendar. An app can give a different one. In this example, the
/// functions with "Hebrew" in their name are from a package of the app:
///
/// ```dart
/// class HebrewCalendar extends MonoCalendar {
///   const HebrewCalendar();
///   @override
///   MonoCalendarDay dayOf(MonoDate date) => toHebrewDay(date);
///   @override
///   MonoDate? startOf(int year, int month) => startOfHebrewMonth(year, month);
///   @override
///   int monthsIn(int year) => isHebrewLeapYear(year) ? 13 : 12;
///   @override
///   String? monthName(int year, int month, Locale locale) => nameOfHebrewMonth(year, month, locale);
///   @override
///   bool get hasMonthNumbers => false;
/// }
/// ```
abstract class MonoCalendar {
  /// Makes a calendar.
  const MonoCalendar();

  /// The calendar of most countries.
  static const MonoCalendar gregorian = _Gregorian();

  /// The calendar of Thailand: the Gregorian months, with the year 2569 for 2026.
  static const MonoCalendar buddhist = _Buddhist();

  /// The solar calendar of Iran and of Afghanistan.
  static const MonoCalendar persian = _Persian();

  /// The year, the month, and the day of [date] in this calendar.
  MonoCalendarDay dayOf(MonoDate date);

  /// The first day of a month. Null: there is no such month.
  MonoDate? startOf(int year, int month);

  /// The number of the months in a year.
  int monthsIn(int year) => 12;

  /// The month of [toYear] that is the same as a month of [year]. It is different only in a calendar with leap months.
  int sameMonth(int year, int month, int toYear) => math.min(month, monthsIn(toYear));

  /// The name of a month in the language of [locale]. Null: the months are Gregorian, and the locale gives their names.
  String? monthName(int year, int month, Locale locale) => null;

  /// The sign of the calendar after the year, for example "BE". Empty: the readers of [locale] know the calendar.
  String era(Locale locale) => '';

  /// False: the months have no numbers in use. The user then types a month as a word.
  bool get hasMonthNumbers => true;
}

class _Gregorian extends MonoCalendar {
  const _Gregorian();

  @override
  MonoCalendarDay dayOf(MonoDate date) => (year: date.year, month: date.month, day: date.day);

  @override
  MonoDate? startOf(int year, int month) => MonoDate.tryMake(year, month, 1);
}

class _Buddhist extends _Gregorian {
  const _Buddhist();

  static const int _offset = 543;

  @override
  MonoCalendarDay dayOf(MonoDate date) => (year: date.year + _offset, month: date.month, day: date.day);

  @override
  MonoDate? startOf(int year, int month) => super.startOf(year - _offset, month);

  @override
  String era(Locale locale) => locale.languageCode == 'th' ? '' : 'BE';
}

/// The Persian calendar has 8 leap years in 33 years. This is correct for the years 1244 to 1500 (1865 to 2121).
class _Persian extends MonoCalendar {
  const _Persian();

  /// The first day of the year 1: 22 March 622 in the Gregorian calendar with no change of its rules.
  static final MonoDate _start = MonoDate.of(DateTime.utc(1970, 1, 1 - 492268));

  /// The number of days from the first day of the year 1 to the first day of [year].
  static int _daysTo(int year) => 365 * (year - 1) + ((8 * year + 21) / 33).floor();

  /// Six months have 31 days, five have 30, and the last one has 29 or 30.
  static int _daysInYearTo(int month) => month <= 7 ? 31 * (month - 1) : 30 * (month - 1) + 6;

  @override
  MonoCalendarDay dayOf(MonoDate date) {
    final days = _start.daysTo(date);
    var year = 1 + ((33 * days + 3) / 12053).floor();
    while (_daysTo(year) > days) {
      year--;
    }
    while (_daysTo(year + 1) <= days) {
      year++;
    }
    final inYear = days - _daysTo(year);
    final month = inYear < 186 ? inYear ~/ 31 + 1 : (inYear - 6) ~/ 30 + 1;
    return (year: year, month: month, day: inYear - _daysInYearTo(month) + 1);
  }

  @override
  MonoDate? startOf(int year, int month) {
    if (year < 1 || month < 1 || month > 12) return null;
    final days = _daysTo(year) + _daysInYearTo(month);
    return days > _start.daysTo(MonoDate.last) ? null : _start.addDays(days);
  }

  @override
  String monthName(int year, int month, Locale locale) => (_names[locale.languageCode] ?? _names['en']!)[month - 1];

  @override
  String era(Locale locale) => const {'fa', 'ps', 'ckb'}.contains(locale.languageCode) ? '' : 'AP';

  /// The data comes from Unicode CLDR. See Unicode-LICENSE.txt in lib/src/l10n.
  static const Map<String, List<String>> _names = {
    'en': [
      'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar', 'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', //
      'Esfand',
    ],
    'fa': [
      '\u0641\u0631\u0648\u0631\u062f\u06cc\u0646',
      '\u0627\u0631\u062f\u06cc\u0628\u0647\u0634\u062a',
      '\u062e\u0631\u062f\u0627\u062f',
      '\u062a\u06cc\u0631',
      '\u0645\u0631\u062f\u0627\u062f',
      '\u0634\u0647\u0631\u06cc\u0648\u0631',
      '\u0645\u0647\u0631',
      '\u0622\u0628\u0627\u0646',
      '\u0622\u0630\u0631',
      '\u062f\u06cc',
      '\u0628\u0647\u0645\u0646',
      '\u0627\u0633\u0641\u0646\u062f',
    ],
    'ps': [
      '\u0648\u0631\u06cc',
      '\u063a\u0648\u06cc\u06cc',
      '\u063a\u0628\u0631\u06af\u0648\u0644\u06cc',
      '\u0686\u0646\u06af\u0627\u069a',
      '\u0632\u0645\u0631\u06cc',
      '\u0648\u0696\u06cc',
      '\u062a\u0644\u0647',
      '\u0644\u0693\u0645',
      '\u0644\u06cc\u0646\u062f\u06cd',
      '\u0645\u0631\u063a\u0648\u0645\u06cc',
      '\u0633\u0644\u0648\u0627\u063a\u0647',
      '\u06a9\u0628',
    ],
  };
}
