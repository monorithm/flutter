import 'dart:math' as math;

import 'package:flutter/widgets.dart' show Locale, TextRange;

import '../../l10n/date_text.dart';
import '../../l10n/digits.dart';
import '../../l10n/formats.dart';
import '../../l10n/text_match.dart';
import 'mono_calendar.dart';
import 'mono_date.dart';

/// The letters of a date in its sequence: DD, MM, and YYYY.
typedef DateLetters = ({String day, String month, String year});

/// The texts of the dates in one locale and in one calendar, and the function that reads a typed date.
class DateTexts {
  /// Makes the texts. With no [firstDay], the locale gives the first day of the week.
  DateTexts(this.formats, {this.calendar = MonoCalendar.gregorian, int? firstDay})
    : firstDay = firstDay ?? formats.firstDayOfWeek;

  /// The formats of the locale. The app can change them.
  final MonoFormats formats;

  /// The calendar of the years and of the months.
  final MonoCalendar calendar;

  /// The first day of the week, from [DateTime.monday] to [DateTime.sunday].
  final int firstDay;

  /// The locale of the names.
  Locale get locale => formats.locale;

  /// A day whose year, month, and day have different digits. In the calendars of the package, it is not near a new year.
  static const MonoDate _sample = MonoDate(2026, 11, 20);

  // The texts.

  /// The names of the days of the week, from the first day.
  late final List<MonoWeekday> weekdays = _sortedWeekdays();

  List<MonoWeekday> _sortedWeekdays() {
    final days = [...formats.weekdays]..sort((a, b) => _place(a.day) - _place(b.day));
    // Some languages have no short names. The columns then have the narrow names.
    if (days.every((day) => day.short.length <= 4)) return days;
    return [for (final day in days) MonoWeekday(day.day, name: day.name, short: day.narrow, narrow: day.narrow)];
  }

  int _place(int weekday) => (weekday - firstDay + 7) % 7;

  /// The position of [date] in its week. 0 is the first day of the week.
  int placeInWeek(MonoDate date) => _place(date.weekday);

  /// True when the short date of the locale has only numbers. The field then has the long name of the month.
  late final bool _needsLong = _numbers.allMatches(_latin(_medium(_sample.toDateTime()))).length > 2;

  String _medium(DateTime date) => formats.date(date);
  String _long(DateTime date) => formats.date(date, style: MonoDateStyle.long);
  String _numeric(DateTime date) => formats.date(date, style: MonoDateStyle.numeric);

  /// The date in the field: 27 Oct 2026.
  String date(MonoDate date) => _write(date, _needsLong ? _long : _medium);

  /// The name of a day for a screen reader: 27 October 2026.
  String fullDate(MonoDate date) => _write(date, _long);

  /// The first and the last day: 1\u20137 Oct 2026. A month or a year that is the same shows only one time.
  String range(MonoDate start, MonoDate end) {
    if (start == end) return date(start);
    final (first, last) = (date(start), date(end));
    final (from, to) = (_placesOf(first, start), _placesOf(last, end));
    final (a, b) = (calendar.dayOf(start), calendar.dayOf(end));
    if (from != null && to != null && a.year == b.year) {
      if (a.month == b.month) {
        return '${first.substring(0, from.day.end)}${_dash(short: true)}${last.substring(to.day.start)}';
      }
      final head = first.substring(0, math.max(from.day.end, from.month.end));
      return '$head${_dash()}${last.substring(math.min(to.day.start, to.month.start))}';
    }
    return '$first${_dash()}$last';
  }

  String _dash({bool short = false}) => switch (locale.languageCode) {
    'ja' => '\uff5e',
    'zh' => '\u81f3',
    'ko' => '~',
    _ => short ? '\u2013' : ' \u2013 ',
  };

  /// The places of the day and of the month in the text of a date. Null: the text has a different form.
  ({TextRange day, TextRange month})? _placesOf(String text, MonoDate date) {
    final parts = calendar.dayOf(date);
    final digits = [for (final match in _digits.allMatches(text)) TextRange(start: match.start, end: match.end)];
    TextRange? take(int value) {
      final index = digits.indexWhere((place) => place.textInside(text) == number(value));
      return index < 0 ? null : digits.removeAt(index);
    }

    // A sign or a letter with no space is part of the number, for example the dot of a German day.
    TextRange whole(TextRange place) =>
        TextRange(start: place.start, end: _attached.matchAsPrefix(text, place.end)?.end ?? place.end);

    if (take(parts.year) == null) return null;
    final day = take(parts.day);
    if (day == null) return null;
    final own = calendar.monthName(parts.year, parts.month, locale);
    final DateText(:symbols) = DateText.of(locale);
    final names =
        own != null
              ? [own]
              : [
                  for (final list in [
                    symbols.MONTHS,
                    symbols.STANDALONEMONTHS,
                    symbols.SHORTMONTHS,
                    symbols.STANDALONESHORTMONTHS,
                  ])
                    list[date.month - 1],
                ]
          ..sort((a, b) => b.length.compareTo(a.length));
    final month = switch (digits.singleOrNull) {
      final place? => place,
      null => switch (names.where(text.contains).firstOrNull) {
        final name? => TextRange(start: text.indexOf(name), end: text.indexOf(name) + name.length),
        null => null,
      },
    };
    return month == null ? null : (day: whole(day), month: whole(month));
  }

  static final RegExp _digits = RegExp(r'\p{Nd}+', unicode: true);
  static final RegExp _attached = RegExp(r'[.\p{L}\p{M}]+', unicode: true);

  /// The title of a month: October 2026, or Oct 2026.
  String month(MonoDate date, {bool short = false}) {
    final title = _write(date, formats.monthYear);
    if (!short || calendar.monthName(calendar.dayOf(date).year, 1, locale) != null) return title;
    final (:long, short: brief) = _namesOf(date.month);
    final name = long.where(title.contains).firstOrNull;
    return name == null ? title : title.replaceFirst(name, brief);
  }

  /// A number in the digits of the locale.
  String number(int value) => formats.digits(value);

  /// The names of a Gregorian month. The longest one is first.
  ({List<String> long, String short}) _namesOf(int month) {
    final DateText(:symbols) = DateText.of(locale);
    return (
      long: [symbols.MONTHS[month - 1], symbols.STANDALONEMONTHS[month - 1]]
        ..sort((a, b) => b.length.compareTo(a.length)),
      short: symbols.STANDALONESHORTMONTHS[month - 1],
    );
  }

  /// Writes a date with the sequence and the signs of the locale, and with the numbers of the calendar.
  String _write(MonoDate date, String Function(DateTime date) write) {
    if (calendar == MonoCalendar.gregorian) return write(date.toDateTime());
    final (:year, :month, :day) = calendar.dayOf(date);
    final name = calendar.monthName(year, month, locale);
    final era = calendar.era(locale);
    final years = era.isEmpty ? number(year) : '${number(year)} $era';
    // With Gregorian months, only the year is different.
    if (name == null) return write(date.toDateTime()).replaceFirst(number(date.year), years);
    return _fill(write(_sample.toDateTime()), year: years, month: name, day: number(day));
  }

  /// Puts new parts in a text of the sample day.
  String _fill(String sample, {required String year, required String month, required String day}) {
    final DateText(:symbols) = DateText.of(locale);
    final names = {
      for (final list in [symbols.MONTHS, symbols.STANDALONEMONTHS, symbols.SHORTMONTHS, symbols.STANDALONESHORTMONTHS])
        list[_sample.month - 1],
      number(_sample.month),
    }.toList()..sort((a, b) => b.length.compareTo(a.length));
    final years = number(_sample.year);
    final days = number(_sample.day);
    return sample.replaceAllMapped(
      RegExp([years, ...names, days].map(RegExp.escape).join('|')),
      (match) => match[0] == years
          ? year
          : match[0] == days
          ? day
          : month,
    );
  }

  /// The sequence of a typed date: DD/MM/YYYY. If the months have no numbers in use, it is a sample date.
  String pattern(DateLetters letters) => calendar.hasMonthNumbers
      ? _fill(
          _numeric(_sample.toDateTime()),
          year: letters.year,
          month: letters.month,
          day: letters.day,
        ).replaceAll(_hidden, '')
      : date(_sample);

  // The calendar.

  /// The number of the day in its month.
  int dayOfMonth(MonoDate date) => calendar.dayOf(date).day;

  /// The first day of the month of [date].
  MonoDate startOfMonth(MonoDate date) => date.addDays(1 - dayOfMonth(date));

  /// The last day of the month of [date].
  MonoDate endOfMonth(MonoDate date) {
    final start = startOfMonth(date);
    final (:year, :month, day: _) = calendar.dayOf(start);
    final next = _monthAfter(year, month, 1);
    final end = calendar.startOf(next.year, next.month);
    return end == null || end <= start ? MonoDate.last : end.addDays(-1);
  }

  ({int year, int month}) _monthAfter(int year, int month, int months) {
    var (y, m) = (year, month + months);
    while (m < 1) {
      y--;
      m += calendar.monthsIn(y);
    }
    while (m > calendar.monthsIn(y)) {
      m -= calendar.monthsIn(y);
      y++;
    }
    return (year: y, month: m);
  }

  /// The same day in a different month. If the month is too short, it is its last day.
  MonoDate addMonths(MonoDate date, int months) {
    final (:year, :month, :day) = calendar.dayOf(date);
    final next = _monthAfter(year, month, months);
    return _dayNear(calendar.startOf(next.year, next.month), day) ?? (months > 0 ? _lastMonth(day) : _firstMonth(day));
  }

  /// The same day of the same month in a different year.
  MonoDate addYears(MonoDate date, int years) {
    final (:year, :month, :day) = calendar.dayOf(date);
    final same = calendar.sameMonth(year, month, year + years);
    return _dayNear(calendar.startOf(year + years, same), day) ?? (years > 0 ? _lastMonth(day) : _firstMonth(day));
  }

  // At the two ends of the dates, there is no next month: the result stays in the same one.
  MonoDate _lastMonth(int day) => _dayNear(startOfMonth(MonoDate.last), day)!;
  MonoDate _firstMonth(int day) => _dayNear(startOfMonth(MonoDate.first), day)!;

  MonoDate? _dayNear(MonoDate? start, int day) {
    if (start == null) return null;
    final date = start.addDays(day - 1);
    final end = endOfMonth(start);
    return date > end ? end : date;
  }

  // The typed date.

  static final RegExp _numbers = RegExp(r'\d+');
  static final RegExp _hidden = RegExp(r'\p{Cf}', unicode: true);
  static final RegExp _noWord = RegExp(r'[^\p{L}\p{M}]+', unicode: true);
  static final RegExp _word = RegExp(r'\p{L}', unicode: true);

  String _latin(String text) => toLatinDigits(text.replaceAll(_hidden, '')).trim();

  /// The words of a text, with no case, no accents, and no other signs: "Oct." and "oct" are the same name.
  static String _plain(String text) => foldText(text).replaceAll(_noWord, ' ').trim();

  /// Two hundred years. A typed date that is farther from the current day has a year of a different calendar.
  static const int _far = 73050;
  static bool _isNear(MonoDate? date) => date != null && MonoDate.today().daysTo(date).abs() < _far;

  /// The date of a typed text. Null: the text is not a date.
  ///
  /// The text has the sequence of the locale, the month as a word, or the sequence of ISO 8601. A date in ISO 8601 is Gregorian in each
  /// calendar. In a country with two usual calendars, a year of the other calendar gives the near date.
  MonoDate? parse(String text) {
    final latin = _latin(text);
    if (latin.length == 10) {
      if (MonoDate.tryParse(latin) case final date? when _isNear(date)) return date;
    }
    final date = _read(latin);
    if (_isNear(date)) return date;
    final other = _other?._read(latin);
    return _isNear(other) ? other : date;
  }

  /// The texts of the other usual calendar.
  late final DateTexts? _other = switch (calendar) {
    MonoCalendar.gregorian => switch (_usual) {
      final usual? => DateTexts(formats, calendar: usual, firstDay: firstDay),
      null => null,
    },
    _ => DateTexts(formats, firstDay: firstDay),
  };

  MonoCalendar? get _usual => switch ((locale.languageCode, locale.countryCode)) {
    ('th', _) || (_, 'TH') => MonoCalendar.buddhist,
    ('fa', _) || (_, 'IR' || 'AF') => MonoCalendar.persian,
    _ => null,
  };

  late final int _yearLength = '${calendar.dayOf(_sample).year}'.length;

  MonoDate? _read(String latin) {
    final found = [for (final match in _numbers.allMatches(latin)) match[0]!];
    bool canBeYear(String text) => text.length == _yearLength;
    bool canBePart(String text) => text.length <= 2;
    if (found.length == 3) {
      if (!calendar.hasMonthNumbers) return null;
      // The year comes first in ISO 8601. If not, the sequence is the sequence of the locale.
      final [y, m, d] = canBeYear(found.first) ? const [0, 1, 2] : _sequence;
      if (!canBeYear(found[y]) || !canBePart(found[m]) || !canBePart(found[d])) return null;
      return _resolve(int.parse(found[y]), int.parse(found[m]), int.parse(found[d]));
    }
    if (found.length != 2) return null;
    final isYearFirst = canBeYear(found.first);
    if (isYearFirst == canBeYear(found.last)) return null;
    final [year, day] = isYearFirst ? found : found.reversed.toList();
    if (!canBePart(day)) return null;
    final month = _monthOf(latin);
    return month == null ? null : _resolve(int.parse(year), month, int.parse(day));
  }

  /// The places of the year, the month, and the day in a date with only numbers.
  late final List<int> _sequence = () {
    final parts = [for (final match in _numbers.allMatches(_latin(_numeric(_sample.toDateTime())))) match[0]!];
    final places = [parts.indexOf('2026'), parts.indexOf('11'), parts.indexOf('20')];
    return parts.length == 3 && !places.contains(-1) ? places : const [2, 1, 0];
  }();

  MonoDate? _resolve(int year, int month, int day) {
    final start = calendar.startOf(year, month);
    if (start == null || day < 1 || day > start.daysTo(endOfMonth(start)) + 1) return null;
    return start.addDays(day - 1);
  }

  /// The names of the months, with the number of the month. The longest one is first.
  late final List<(String, int)> _names = () {
    final DateText(:symbols) = DateText.of(locale);
    final all = <(String, int)>{};
    void add(String name, int month) {
      final words = _plain(name);
      if (words.isNotEmpty) all.add((words, month));
    }

    final sampleYear = calendar.dayOf(_sample).year;
    // Three years have the leap months of a calendar with them.
    for (var year = sampleYear; year < sampleYear + 3; year++) {
      for (var month = 1; month <= calendar.monthsIn(year); month++) {
        final own = calendar.monthName(year, month, locale);
        if (own != null) add(own, month);
        final start = calendar.startOf(year, month);
        if (start == null) continue;
        // The words of the full text are also a name, for example with the word for "of" around the month.
        for (final text in [date(start), fullDate(start), this.month(start)]) {
          add(text, month);
        }
        if (own != null) continue;
        for (final list in [
          ...[symbols.MONTHS, symbols.STANDALONEMONTHS, symbols.SHORTMONTHS, symbols.STANDALONESHORTMONTHS],
        ]) {
          add(list[month - 1], month);
        }
      }
    }
    // A word that is in each date is not the name of a month.
    return [
      for (final item in all)
        if (!all.any((other) => other.$1 == item.$1 && other.$2 != item.$2)) item,
    ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  }();

  late final List<String> _dayWords = [
    for (final day in formats.weekdays) ..._plain('${day.name} ${day.short}').split(' '),
  ];
  bool _isDayWord(String word) => _dayWords.any((name) => name.startsWith(word));

  /// The month of a text: the name of a month, or three letters or more that start the name of only one month.
  ///
  /// A text with two months has no month. In some languages, a day of the week has the name of a month: in Spanish, "mar" is Tuesday and
  /// March. Such a word is the month only when the text has no other word that can be the month.
  int? _monthOf(String text) {
    var words = ' ${_plain(text)} ';
    if (!words.contains(_word)) return null;
    final found = <(String, int)>[];
    for (final item in _names) {
      if (!words.contains(' ${item.$1} ')) continue;
      found.add(item);
      words = words.replaceFirst(' ${item.$1} ', ' ');
    }
    var hasUnknown = false;
    for (final word in words.split(' ').where((word) => word.length >= 3)) {
      final months = {
        for (final (name, month) in _names)
          if (name.startsWith(word)) month,
      };
      if (months.length == 1) {
        found.add((word, months.single));
      } else if (!_isDayWord(word)) {
        hasUnknown = true;
      }
    }
    final sure = found.where((item) => !_isDayWord(item.$1)).toList();
    final months = {for (final (_, month) in sure.isNotEmpty || hasUnknown ? sure : found) month};
    return months.length == 1 ? months.single : null;
  }

  @override
  bool operator ==(Object other) =>
      other is DateTexts && other.formats == formats && other.calendar == calendar && other.firstDay == firstDay;

  @override
  int get hashCode => Object.hash(formats, calendar, firstDay);
}
