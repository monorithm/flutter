import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' show dateTimeSymbolMap;
import 'package:monorithm_ui/src/base/clock.dart';
import 'package:monorithm_ui/src/components/date_picker/date_texts.dart';
import 'package:monorithm_ui/src/components/date_picker/mono_calendar.dart';
import 'package:monorithm_ui/src/components/date_picker/mono_date.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';

const _letters = (day: 'DD', month: 'MM', year: 'YYYY');
const _day = MonoDate(2026, 10, 27);

DateTexts _texts(String locale, {MonoCalendar calendar = MonoCalendar.gregorian, int? firstDay}) {
  final parts = locale.split('_');
  final region = parts.last.length == 2 && parts.length > 1 ? parts.last : null;
  final script = parts.length > 1 && parts[1].length == 4 ? parts[1] : null;
  return DateTexts(
    MonoIntlFormats(Locale.fromSubtags(languageCode: parts.first, scriptCode: script, countryCode: region)),
    calendar: calendar,
    firstDay: firstDay,
  );
}

/// Each locale of the data.
final List<String> _locales = dateTimeSymbolMap().keys.toList();

/// A calendar with 13 months in each third year, with no numbers for the months. 2026 is the year 5001.
class _Leap extends MonoCalendar {
  const _Leap();

  static const _first = MonoDate(2026, 1, 1);
  @override
  int monthsIn(int year) => year % 3 == 0 ? 13 : 12;

  int _before(int year) {
    var months = 0;
    for (var y = 5001; y < year; y++) {
      months += monthsIn(y);
    }
    return months;
  }

  @override
  MonoDate? startOf(int year, int month) => _first.addDays((_before(year) + month - 1) * 30);

  @override
  MonoCalendarDay dayOf(MonoDate date) {
    final days = _first.daysTo(date);
    var year = 5001;
    while (_before(year + 1) * 30 <= days) {
      year++;
    }
    final inYear = days - _before(year) * 30;
    return (year: year, month: inYear ~/ 30 + 1, day: inYear % 30 + 1);
  }

  @override
  String monthName(int year, int month, Locale locale) => 'Month ${String.fromCharCode(64 + month) * 3}';

  @override
  bool get hasMonthNumbers => false;
}

void main() {
  setUp(() => deviceClock = () => DateTime(2026, 10, 28, 9));
  tearDown(() => deviceClock = DateTime.now);

  group('date-picker: the date', () {
    test('date-picker/value: a text in ISO 8601, and the math with no time zone', () {
      expect(_day.toString(), '2026-10-27');
      expect(MonoDate.tryParse('2026-10-27'), _day);
      expect(MonoDate.tryParse('2026-10-27T23:30:00-05:00'), _day);
      for (final text in ['2026-02-30', '2026-13-01', '27/10/2026', '', '2026-10-271', '20266-10-10']) {
        expect(MonoDate.tryParse(text), isNull, reason: text);
      }
      // The days when the clocks change.
      expect(const MonoDate(2026, 3, 28).addDays(2), const MonoDate(2026, 3, 30));
      expect(const MonoDate(2026, 10, 24).daysTo(const MonoDate(2026, 10, 26)), 2);
      expect(const MonoDate(1969, 12, 31).addDays(1), const MonoDate(1970, 1, 1));
      expect(MonoDate.last.addDays(1), MonoDate.last);
      expect(MonoDate.first.addDays(-1), MonoDate.first);
      expect([_day.weekday, _day < const MonoDate(2026, 11, 1), _day.toJson()], [DateTime.tuesday, true, '2026-10-27']);
      expect(MonoDate.of(DateTime(2026, 10, 27, 23, 59)), _day);
      expect(() => MonoDate(2026, 2, 29 + (_day.day - 27)), throwsAssertionError);
    });

    test('date-picker/limits: the first day, the last day, and the days that are not available', () {
      final limits = DateLimits(
        min: const MonoDate(2026, 10, 12),
        max: const MonoDate(2026, 11, 20),
        isAvailable: (date) => date.weekday < DateTime.saturday,
      );
      expect([_day, const MonoDate(2026, 10, 25), const MonoDate(2026, 10, 9)].map(limits.permits), [
        true,
        false,
        false,
      ]);
      expect(limits.clamp(const MonoDate(2026, 1, 1)), limits.min);
      expect(limits.clamp(MonoDate.last), limits.max);
    });
  });

  group('date-picker: the format', () {
    test('date-picker/format: the month as a word, and the sequence of the locale', () {
      for (final (locale, date, full, pattern) in [
        ('en_GB', '27 Oct 2026', '27 October 2026', 'DD/MM/YYYY'),
        ('en_US', 'Oct 27, 2026', 'October 27, 2026', 'MM/DD/YYYY'),
        ('de_DE', '27. Okt. 2026', '27. Oktober 2026', 'DD.MM.YYYY'),
        ('ja_JP', '2026\u5e7410\u670827\u65e5', '2026\u5e7410\u670827\u65e5', 'YYYY/MM/DD'),
        ('fi', '27. lokakuuta 2026', '27. lokakuuta 2026', 'DD.MM.YYYY'),
      ]) {
        final texts = _texts(locale);
        expect(
          [texts.date(_day), texts.fullDate(_day), texts.pattern(_letters)],
          [date, full, pattern],
          reason: locale,
        );
      }
    });

    test('date-picker/format: the month is a word in each language that has one', () {
      for (final locale in _locales) {
        final months = {for (var month = 1; month <= 12; month++) _texts(locale).date(MonoDate(2026, month, 20))};
        expect(months.length, 12, reason: locale);
        if (RegExp('^(ja|zh|ko|vi)').hasMatch(locale)) continue;
        expect(RegExp(r'\d+').allMatches(_latin(months.first)).length, 2, reason: '$locale ${months.first}');
      }
    });

    test('date-picker/locale: the first day of the week, and the names of the days', () {
      expect(_texts('en_GB').weekdays.map((day) => day.short), ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
      expect(_texts('en_US').weekdays.first.name, 'Sunday');
      expect(_texts('ar_EG').weekdays.first.day, DateTime.saturday);
      expect(_texts('en_US', firstDay: DateTime.monday).weekdays.first.name, 'Monday');
      // Arabic has no short names.
      expect(_texts('ar_EG').weekdays.every((day) => day.short.length <= 2), isTrue);
      expect(_texts('en_GB').placeInWeek(_day), 1);
    });

    test('date-picker/month: the short title of a month', () {
      expect(_texts('en_GB').month(_day), 'October 2026');
      expect(_texts('en_GB').month(_day, short: true), 'Oct 2026');
      expect(_texts('pl').month(_day, short: true), 'pa\u017a 2026');
    });
  });

  group('date-picker: the typed date', () {
    test('date-picker/typed: the sequence of the locale, the month as a word, ISO 8601, and each script', () {
      for (final (locale, text) in [
        ('en_GB', '27/10/2026'),
        ('en_GB', '27.10.2026'),
        ('en_GB', '27 10 2026'),
        ('en_GB', '2026-10-27'),
        ('en_GB', '27 October 2026'),
        ('en_GB', '27 oct 2026'),
        ('en_GB', 'Tuesday, 27 Oct. 2026'),
        ('en_GB', 'October 27, 2026'),
        ('en_GB', '27 octob 2026'),
        ('en_US', '10/27/2026'),
        ('en_US', '2026/10/27'),
        ('de_DE', '27.10.2026'),
        ('ja_JP', '2026\u5e7410\u670827\u65e5'),
        ('ja_JP', '\uff12\uff10\uff12\uff16/\uff11\uff10/\uff12\uff17'),
        ('ar_EG', '\u0662\u0667\u200f/\u0661\u0660\u200f/\u0662\u0660\u0662\u0666'),
        ('es', 'martes 27 de octubre de 2026'),
      ]) {
        expect(_texts(locale).parse(text), _day, reason: '$locale $text');
      }
      expect(_texts('en_GB').parse('1/2/2026'), const MonoDate(2026, 2, 1));
      expect(_texts('en_US').parse('1/2/2026'), const MonoDate(2026, 1, 2));
    });

    test('date-picker/typed: a text that is not a date', () {
      for (final text in [
        '', '27', '27/10', '27/10/26', '31/02/2026', '27 Oct', 'Oct 2026', '27 ju 2026', '27 Oct Nov 2026', //
        '27 mar apr 2026', 'tomorrow', '27 xyz 2026', '10 2026 27 3', '2026 2027',
      ]) {
        expect(_texts('en_GB').parse(text), isNull, reason: text);
      }
    });

    test('date-picker/typed: a day of the week is not a month', () {
      final spanish = _texts('es');
      expect(spanish.parse('mar 27 oct 2026'), _day);
      expect(spanish.parse('27 mar 2026'), const MonoDate(2026, 3, 27));
      expect(spanish.parse('mar 27 xyz 2026'), isNull);
    });

    test('date-picker/typed: the field reads each date that it shows, also with the day of the week', () {
      for (final locale in _locales) {
        final texts = _texts(locale);
        for (var month = 1; month <= 12; month++) {
          final date = MonoDate(2026, month, 20);
          final day = texts.weekdays[texts.placeInWeek(date)].name;
          expect(texts.parse(texts.date(date)), date, reason: '$locale: ${texts.date(date)}');
          expect(texts.parse(texts.fullDate(date)), date, reason: '$locale: ${texts.fullDate(date)}');
          expect(
            texts.parse('$day ${texts.date(date)}'),
            anyOf(date, isNull),
            reason: '$locale: $day ${texts.date(date)}',
          );
        }
      }
    });
  });

  group('date-picker: a different calendar', () {
    test('date-picker/other-calendar: the months and the years of the calendar', () {
      final persian = _texts('fa_IR', calendar: MonoCalendar.persian);
      expect(persian.date(_day), '\u06f5 \u0622\u0628\u0627\u0646 \u06f1\u06f4\u06f0\u06f5');
      expect(persian.parse('\u06f5/\u06f8/\u06f1\u06f4\u06f0\u06f5'), isNull);
      expect(persian.parse('1405/8/5'), _day);
      expect(persian.parse(persian.fullDate(_day)), _day);
      final english = _texts('en_GB', calendar: MonoCalendar.persian);
      expect([english.date(_day), english.month(_day)], ['5 Aban 1405 AP', 'Aban 1405 AP']);
      expect(english.parse('5 aban 1405'), _day);
      final thai = _texts('th_TH', calendar: MonoCalendar.buddhist);
      expect(thai.date(_day), '27 \u0e15.\u0e04. 2569');
      expect(thai.parse('27/10/2569'), _day);
    });

    test('date-picker/other-calendar: ISO 8601 is Gregorian, and the other usual calendar gives the near date', () {
      final thai = _texts('th_TH', calendar: MonoCalendar.buddhist);
      expect(thai.parse('2026-10-27'), _day);
      expect(thai.parse('27/10/2026'), _day);
      expect(_texts('th_TH').parse('27/10/2569'), _day);
      expect(_texts('fa_IR').parse('1405/8/5'), _day);
      expect(_texts('fa_IR', calendar: MonoCalendar.persian).parse('2026/10/27'), _day);
    });

    test('date-picker/other-calendar: the first and the last day of the Persian years', () {
      final persian = _texts('en', calendar: MonoCalendar.persian);
      expect(MonoCalendar.persian.startOf(1405, 1), const MonoDate(2026, 3, 21));
      // 1403 is a leap year.
      expect(persian.endOfMonth(const MonoDate(2025, 3, 1)), const MonoDate(2025, 3, 20));
      expect(MonoCalendar.persian.dayOf(const MonoDate(2025, 3, 20)), (year: 1403, month: 12, day: 30));
      var date = const MonoDate(1900, 1, 1);
      while (date < const MonoDate(2100, 1, 1)) {
        final (:year, :month, :day) = MonoCalendar.persian.dayOf(date);
        expect(MonoCalendar.persian.startOf(year, month)!.addDays(day - 1), date);
        date = date.addDays(13);
      }
    });

    test('date-picker/other-calendar: with no month numbers, the user types the month as a word', () {
      final texts = _texts('en_GB', calendar: const _Leap());
      expect(texts.pattern(_letters), texts.date(const MonoDate(2026, 11, 20)));
      expect(texts.date(const MonoDate(2026, 2, 5)), '6 Month BBB 5001');
      expect(texts.parse('6 month bbb 5001'), const MonoDate(2026, 2, 5));
      expect(texts.parse('6/2/5001'), isNull);
    });
  });

  group('date-picker: the months', () {
    test('date-picker/keyboard: the same day of a different month and year', () {
      final texts = _texts('en_GB');
      expect(texts.addMonths(const MonoDate(2026, 10, 31), 1), const MonoDate(2026, 11, 30));
      expect(texts.addMonths(const MonoDate(2026, 1, 15), -1), const MonoDate(2025, 12, 15));
      expect(texts.addMonths(const MonoDate(2026, 1, 15), 25), const MonoDate(2028, 2, 15));
      expect(texts.addYears(const MonoDate(2024, 2, 29), 1), const MonoDate(2025, 2, 28));
      expect(
        [texts.startOfMonth(_day), texts.endOfMonth(_day)],
        [const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 31)],
      );
      expect(texts.addMonths(const MonoDate(9999, 12, 5), 1), const MonoDate(9999, 12, 5));
      expect(texts.addYears(const MonoDate(0, 1, 5), -1), const MonoDate(0, 1, 5));
    });

    test('date-picker/keyboard, date-picker/other-calendar: a year with 13 months', () {
      final texts = _texts('en_GB', calendar: const _Leap());
      final start = const _Leap().startOf(5001, 13)!.addDays(4);
      expect(const _Leap().dayOf(texts.addYears(start, 1)), (year: 5002, month: 12, day: 5));
      expect(const _Leap().dayOf(texts.addMonths(start, 1)), (year: 5002, month: 1, day: 5));
    });
  });
}

String _latin(String text) => text.replaceAllMapped(
  RegExp(r'\p{Nd}', unicode: true),
  (match) => RegExp(r'\d').hasMatch(match[0]!) ? match[0]! : '0',
);
