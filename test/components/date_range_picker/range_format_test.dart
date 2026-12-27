import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' show dateTimeSymbolMap;
import 'package:intl/date_time_patterns.dart' show dateTimePatternMap;
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/date_picker/date_texts.dart';
import 'package:monorithm_ui/src/l10n/digits.dart';

MonoDate _on(int month, int day) => MonoDate(2026, month, day);

DateTexts _texts(String locale, {MonoCalendar calendar = MonoCalendar.gregorian}) {
  final [language, ...rest] = locale.split('_');
  final script = rest.where((part) => part.length == 4).firstOrNull;
  final region = rest.where((part) => part.length < 4).firstOrNull;
  return DateTexts(
    MonoIntlFormats(Locale.fromSubtags(languageCode: language, scriptCode: script, countryCode: region)),
    calendar: calendar,
  );
}

/// The sequence of the parts in the text of a date, for example "dMy". It comes from the pattern of the data, and not from the package.
String _sequenceOf(String locale) {
  final texts = _texts(locale);
  final sample = DateTime.utc(2026, 11, 20);
  final isMedium = texts.date(MonoDate.of(sample)) == texts.formats.date(sample);
  final pattern = dateTimePatternMap()[locale]![isMedium ? 'yMMMd' : 'yMMMMd']!;
  final letters = pattern.replaceAll(RegExp("'[^']*'"), '').replaceAll('L', 'M').replaceAll(RegExp('[^yMd]'), '');
  return letters.replaceAllMapped(RegExp(r'(.)\1+'), (match) => match[1]!);
}

/// The numbers of a text from its start to its end. The name of a month is also a number: October is 10.
List<int> _numbersOf(String text, Map<String, int> months) {
  final names = months.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final parts = RegExp('${names.map(RegExp.escape).join('|')}|\\p{Nd}+', unicode: true);
  return [for (final match in parts.allMatches(text)) months[match[0]] ?? int.parse(toLatinDigits(match[0]!))];
}

/// The names of the months of the two days.
Map<String, int> _namesOf(DateTexts texts, List<MonoDate> days) {
  final symbols = dateTimeSymbolMap()[_dataOf(texts.locale)]!;
  return {
    for (final day in days)
      if (texts.calendar.dayOf(day) case (:final year, :final month, day: _))
        for (final name in [
          ?texts.calendar.monthName(year, month, texts.locale),
          symbols.MONTHS[month - 1],
          symbols.STANDALONEMONTHS[month - 1],
          symbols.SHORTMONTHS[month - 1],
          symbols.STANDALONESHORTMONTHS[month - 1],
        ])
          name: month,
  };
}

String _dataOf(Locale locale) =>
    [locale.languageCode, locale.scriptCode, locale.countryCode].whereType<String>().join('_');

class _WithWeekday extends MonoIntlFormats {
  const _WithWeekday(super.locale);

  @override
  String date(DateTime date, {MonoDateStyle style = MonoDateStyle.medium}) =>
      '${weekdays.firstWhere((day) => day.day == date.weekday).short} ${super.date(date, style: style)}';
}

void main() {
  test('date-range-picker/format: the day stays when it has the number of its month', () {
    for (final (locale, first, last, text) in [
      ('ja_JP', _on(10, 10), _on(10, 15), '2026\u5e7410\u670810\u65e5\uff5e15\u65e5'),
      ('zh_CN', _on(10, 10), _on(10, 15), '2026\u5e7410\u670810\u65e5\u81f315\u65e5'),
      ('ko_KR', _on(10, 10), _on(10, 15), '2026\ub144 10\uc6d4 10\uc77c~15\uc77c'),
      ('ja_JP', _on(10, 1), _on(10, 10), '2026\u5e7410\u67081\u65e5\uff5e10\u65e5'),
    ]) {
      expect(_texts(locale).range(first, last), text);
    }
  });

  test('date-range-picker/format: the month shows one time in a locale with two digits for the day', () {
    expect(_texts('en_ZA').range(_on(10, 2), _on(10, 28)), '02\u201328 Oct 2026');
    expect(_texts('en_ZA').range(_on(8, 5), _on(10, 28)), '05 Aug \u2013 28 Oct 2026');
  });

  test('date-range-picker/format: a format of the app with the day of the week keeps the two full dates', () {
    final texts = DateTexts(const _WithWeekday(Locale('en', 'GB')));
    expect(texts.range(_on(10, 1), _on(10, 7)), 'Thu 1 Oct 2026 \u2013 Wed 7 Oct 2026');
    expect(texts.range(_on(9, 28), _on(10, 7)), 'Mon 28 Sept 2026 \u2013 Wed 7 Oct 2026');
  });

  // The places of the year, the months, and the days in the text of each range, in each language.
  for (final (name, calendar) in [
    ('Gregorian', MonoCalendar.gregorian),
    ('Buddhist', MonoCalendar.buddhist),
    ('Persian', MonoCalendar.persian),
  ]) {
    test('date-range-picker/format: in each language, only a year or a month that is the same goes away, $name', () {
      final wrong = <String>[];
      for (final locale in dateTimeSymbolMap().keys.cast<String>()) {
        final texts = _texts(locale, calendar: calendar);
        final sequence = _sequenceOf(locale).split('');
        expect(sequence, unorderedEquals(['y', 'M', 'd']), reason: locale);

        List<int> numbers(MonoDate day, String parts) => [
          if (calendar.dayOf(day) case (:final year, :final month, :final day))
            for (final part in sequence)
              if (parts.contains(part))
                switch (part) {
                  'y' => year,
                  'M' => month,
                  _ => day,
                },
        ];

        void examine(MonoDate first, MonoDate last) {
          final (a, b) = (calendar.dayOf(first), calendar.dayOf(last));
          final List<int> right;
          if (a.year != b.year) {
            right = [...numbers(first, 'yMd'), ...numbers(last, 'yMd')];
          } else if (a.month != b.month) {
            final days = [...numbers(first, 'Md'), ...numbers(last, 'Md')];
            right = sequence.first == 'y' ? [a.year, ...days] : [...days, a.year];
          } else {
            right = [
              for (final part in sequence) ...[if (part == 'd') a.day, ...numbers(last, part)],
            ];
          }
          final text = texts.range(first, last);
          final found = _numbersOf(text, _namesOf(texts, [first, last]));
          if (found.join(' ') != right.join(' ')) wrong.add('$locale $first $last: "$text" has $found, not $right');
        }

        for (var month = 1; month <= 12; month++) {
          final start = calendar.startOf(calendar.dayOf(const MonoDate(2026, 6, 1)).year, month)!;
          MonoDate on(int day) => start.addDays(day - 1);
          final next = texts.addMonths(start, 1);
          // One month: the days 1 to 9, the day with the number of the month, and two digits.
          for (final (first, last) in [(1, 7), (2, 9), (8, 28), (month, 29), (1, month), (9, 10), (20, 26)]) {
            if (first < last) examine(on(first), on(last));
          }
          // Two months, and two years after the last month.
          for (final (first, last) in [(28, 7), (month, 1), (3, month), (month, month), (1, 1), (20, 20), (12, 21)]) {
            examine(on(first), next.addDays(last - 1));
          }
          // The same month of the next year.
          for (final (first, last) in [(1, 7), (month, month), (28, 3)]) {
            examine(on(first), texts.addYears(on(last), 1));
          }
        }
      }
      expect(wrong.take(20), isEmpty, reason: '${wrong.length} texts are wrong');
    });
  }
}
