import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';

import 'locales.dart';

MonoIntlFormats _in(String tag, {bool? is24Hour}) => MonoIntlFormats(localeOf(tag), is24Hour: is24Hour);

/// The formats that [builder] gets in an app with [locale].
Future<MonoFormats> _formatsOf(
  WidgetTester tester, {
  Locale? locale,
  Locale? asked,
  MonoFormats? scope,
  MediaQueryData media = const MediaQueryData(),
}) async {
  late MonoFormats formats;
  Widget child = Builder(
    builder: (context) {
      formats = MonoFormats.of(context, locale: asked);
      return const SizedBox();
    },
  );
  if (scope != null) child = MonoFormatsScope(formats: scope, child: child);
  if (locale != null) {
    child = Localizations(locale: locale, delegates: const [DefaultWidgetsLocalizations.delegate], child: child);
  }
  await tester.pumpWidget(MediaQuery(data: media, child: child));
  return formats;
}

class _ShortDates extends MonoIntlFormats {
  const _ShortDates(super.locale);

  @override
  String dayMonth(DateTime date) => '${date.day}.${date.month}.';

  @override
  MonoFormats withLocale(Locale locale) => _ShortDates(locale);
}

void main() {
  group('a number', () {
    test('has the decimals that the app asks for', () {
      final formats = _in('en');
      expect(formats.number(1234.56789), '1,234.568');
      expect(formats.number(1234.5, minDecimals: 2), '1,234.50');
      expect(formats.number(1234.5678, maxDecimals: 0), '1,235');
      expect(formats.number(2, minDecimals: 4), '2.0000');
      expect(formats.number(1.005, maxDecimals: 2), '1.01');
      expect(formats.number(3, minDecimals: 2, maxDecimals: 1), '3.0');
    });

    test('is zero with no sign, also when it is zero only after its round', () {
      for (final tag in ['en', 'de', 'he', 'ar-EG', 'fa', 'sv', 'nl', 'de-CH', 'hi']) {
        final formats = _in(tag);
        for (final value in [-0.0, -0.004]) {
          for (final plusSign in [false, true]) {
            expect(formats.number(value, maxDecimals: 0, plusSign: plusSign), formats.number(0), reason: tag);
            expect(formats.percent(value, plusSign: plusSign), formats.percent(0), reason: tag);
            expect(formats.money(value, 'EUR', plusSign: plusSign), formats.money(0, 'EUR'), reason: tag);
            expect(formats.compact(value * 0, plusSign: plusSign), formats.compact(0), reason: tag);
          }
        }
        for (final text in [formats.number(-7), formats.percent(-7), formats.money(-7, 'EUR'), formats.compact(-7e6)]) {
          expect(text, allOf(contains('\u2212'), isNot(contains('-'))), reason: tag);
        }
      }
    });

    test('can have a plus sign', () {
      expect([_in('en').number(5, plusSign: true), _in('en').number(-5, plusSign: true)], ['+5', '\u22125']);
      expect([_in('en').percent(0.08, plusSign: true), _in('de').percent(0.08, plusSign: true)], ['+8%', '+8\u00a0%']);
      expect(_in('en').money(5, 'EUR', plusSign: true), '+\u20ac5.00');
      expect(_in('en').moneyMinor(500, 'EUR', plusSign: true), '+\u20ac5.00');
      expect(_in('en').compact(1500, plusSign: true), '+1.5K');
    });

    test('that is not finite has the sign of the locale', () {
      expect(_in('en').number(double.nan), 'NaN');
      expect(_in('en').number(double.negativeInfinity), '\u2212\u221e');
      expect([_in('en').percent(double.infinity), _in('en').compact(double.infinity)], ['\u221e%', '\u221e']);
      expect(_in('en').money(double.infinity, 'EUR'), '\u20ac\u221e');
    });

    test('has the digits of the locale, also with no group sign', () {
      expect(_in('en').digits(2026), '2026');
      expect(_in('en').digits(7, minLength: 2), '07');
      expect(_in('en').digits(-5), '\u22125');
      expect(_in('ar-EG').digits(2026), '\u0662\u0660\u0662\u0666');
      expect(_in('fa').number(1234.5), '\u06f1\u066c\u06f2\u06f3\u06f4\u066b\u06f5');
    });

    test('has signs that a component can use alone', () {
      List<String> signs(String tag) => [_in(tag).minusSign, _in(tag).groupSign, _in(tag).decimalSign];
      expect(signs('en'), ['\u2212', ',', '.']);
      expect(signs('de'), ['\u2212', '.', ',']);
      expect(signs('he'), ['\u200e\u2212', ',', '.']);
      expect(signs('ar-EG'), ['\u061c\u2212', '\u066c', '\u066b']);
    });
  });

  group('a short number', () {
    test('has its unit after the round, and two digits when it is small', () {
      final formats = _in('en');
      const texts = <(num, String)>[
        ...[(0, '0'), (0.25, '0.25'), (1.25, '1.3'), (9.96, '10'), (99, '99'), (950, '950'), (999.6, '1K')],
        ...[(1000, '1K'), (1234, '1.2K'), (9960, '10K'), (15500, '16K'), (999499, '999K'), (999950, '1M')],
        ...[(2500000, '2.5M'), (1.2e9, '1.2B'), (7.5e12, '7.5T'), (1.5e15, '1500T'), (-1234, '\u22121.2K')],
      ];
      expect(texts.map((one) => formats.compact(one.$1)), texts.map((one) => one.$2));
    });

    test('has the plural form of its language', () {
      expect(_in('es').compact(1000000), '1\u00a0M');
      expect([1e6, 2e6, 5e6].map(_in('pt-PT').compact), ['1\u00a0M', '2\u00a0M', '5\u00a0M']);
      // In Lithuanian, Slovenian, and Arabic, the word of the unit does not depend on the number, but the count of its forms is different.
      for (final tag in ['ar', 'lt', 'sl', 'pl', 'ru', 'cy', 'ga', 'he', 'lv', 'ro']) {
        for (final value in [1e3, 2e3, 3e3, 5e3, 11e3, 21e3, 1.5e3, 1e6, 2e6, 5e6, 1e9]) {
          expect(_in(tag).compact(value), isNot(contains('0' * 3)), reason: '$tag $value');
        }
      }
    });
  });

  group('an amount', () {
    test('has the decimals of its currency, not those of the platform', () {
      final formats = _in('en');
      expect(formats.money(2500, 'HUF'), 'HUF\u00a02,500.00');
      expect(formats.money(2500, 'IDR'), 'IDR\u00a02,500.00');
      expect(formats.money(2500.5, 'KWD'), 'KWD\u00a02,500.500');
      expect(formats.money(2500.5, 'JPY'), '\u00a52,501');
      expect(formats.money(2500, 'USD', decimals: 0), r'$2,500');
      expect(formats.money(5, 'usd'), r'$5.00');
    });

    test('has the symbol that the readers of the region know', () {
      expect(_in('en-GH').money(5, 'GHS'), 'GH\u20b55.00');
      expect(_in('en').money(5, 'GHS'), 'GHS\u00a05.00');
      expect(_in('en-GH').money(5, 'USD'), r'US$5.00');
      expect(_in('en-CA').money(5, 'CAD'), r'$5.00');
      expect(_in('fr-FR').money(1500, 'XOF'), '1\u202f500\u00a0F\u202fCFA');
      expect(_in('ar-EG').money(5, 'EGP'), '\u200f\u0665\u066b\u0660\u0660\u00a0\u062c.\u0645.\u200f');
    });

    test('is exact from the minor unit', () {
      final formats = _in('en');
      expect(formats.moneyMinor(123450, 'EUR'), '\u20ac1,234.50');
      expect(formats.moneyMinor(-5, 'KWD'), '\u2212KWD\u00a00.005');
      expect(formats.moneyMinor(1500, 'JPY'), '\u00a51,500');
      expect(formats.moneyMinor(9007199254740991, 'EUR'), '\u20ac90,071,992,547,409.91');
      expect(formats.moneyMinor(0, 'EUR', plusSign: true), '\u20ac0.00');
    });
  });

  group('a date', () {
    final day = DateTime(2026, 10, 7, 0, 5);

    test('has 24 hours or 12 hours', () {
      expect([_in('en-US').time(day), _in('en-GB').time(day)], ['12:05\u202fAM', '00:05']);
      expect([_in('en-US', is24Hour: true).time(day), _in('en-GB', is24Hour: false).time(day)], ['00:05', '12:05 am']);
      expect(_in('de', is24Hour: false).time(day), '12:05 AM');
      expect(_in('ja', is24Hour: false).time(day), '\u5348\u524d12:05');
      expect(_in('en-US').time(DateTime(2026, 1, 1, 12)), '12:00\u202fPM');
    });

    test('can have its time', () {
      expect(_in('en-GB').dateTime(day), '7 Oct 2026, 00:05');
      expect(_in('en-US').dateTime(day), 'Oct 7, 2026, 12:05\u202fAM');
      expect(_in('de').dateTime(day, style: MonoDateStyle.long), '7. Oktober 2026, 00:05');
    });

    test('the names of the days start with the first day of the week of the region', () {
      List<String> narrow(String tag) => [for (final day in _in(tag).weekdays) day.narrow];
      expect(narrow('en-US'), ['S', 'M', 'T', 'W', 'T', 'F', 'S']);
      expect(narrow('en-GB'), ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
      expect(_in('ar-EG').weekdays.first.day, DateTime.saturday);
      expect(_in('en-GB').weekdays.map((one) => one.day), [1, 2, 3, 4, 5, 6, 7]);
      expect(
        _in('en-US').weekdays.first,
        const MonoWeekday(DateTime.sunday, name: 'Sunday', short: 'Sun', narrow: 'S'),
      );
      expect(_in('pl').weekdays.first.name, 'poniedzia\u0142ek');
    });
  });

  test('the time of a media item rounds down, and it has the digits of the locale', () {
    String clock(num seconds) => _in('en').clock(Duration(milliseconds: (seconds * 1000).round()));
    expect([0, 7.9, 14, 723, 3599, 3600, 3723, 36000].map(clock), [
      ...['0:00', '0:07', '0:14', '12:03', '59:59', '1:00:00', '1:02:03', '10:00:00'],
    ]);
    expect(clock(-3), '0:00');
    expect(_in('ar-EG').clock(const Duration(seconds: 67)), '\u0661:\u0660\u0667');
  });

  group('the size of a file', () {
    test('has the unit and the digits of the locale', () {
      const sizes = {
        ...{0: '0 KB', -1: '0 KB', 1: '1 KB', 999: '1 KB', 1400: '1.4 KB', 18000: '18 KB', 999499: '999 KB'},
        ...{999500: '1 MB', 1440000: '1.4 MB', 15000000: '15 MB', 999999999: '1 GB', 2000000000: '2 GB'},
        ...{3000000000000: '3 TB', 5000000000000000: '5,000 TB'},
      };
      expect(sizes.keys.map(_in('en').fileSize), sizes.values);
      expect(_in('fr').fileSize(1440000), matches(RegExp(r'^1,4\sMo$')));
      expect(_in('ar-EG').fileSize(240000), startsWith('\u0662\u0664\u0660'));
    });

    test('can round up, thus a file that is too large does not show the limit', () {
      expect(_in('en').fileSize(15040000, roundUp: true), '15.1 MB');
      expect(_in('en').fileSize(15000000, roundUp: true), '15 MB');
    });

    test('the part that is complete rounds down, and it has the unit of the full file', () {
      expect(_in('en').fileProgress(96000, 240000), (done: '96', total: '240 KB'));
      expect(_in('en').fileProgress(1250000, 4800000), (done: '1.2', total: '4.8 MB'));
      expect(_in('en').fileProgress(4799999, 4800000).done, '4.7');
      expect(_in('en').fileProgress(4800000, 4800000).done, '4.8');
      expect(_in('en').fileProgress(-5, 4800000).done, '0');
    });
  });

  group('a list', () {
    test('has the words and the signs of the language', () {
      const names = ['Ama', 'Kofi', 'Esi'];
      expect(_in('en-US').list(names), 'Ama, Kofi, and Esi');
      expect(_in('en-US').list(names, or: true), 'Ama, Kofi, or Esi');
      expect(_in('en-GB').list(names), 'Ama, Kofi and Esi');
      expect(_in('en-US').list(names.sublist(1)), 'Kofi and Esi');
      expect(
        [
          _in('en').list(const []),
          _in('en').list(const ['Ama']),
        ],
        ['', 'Ama'],
      );
      expect(_in('de').list(names, or: true), 'Ama, Kofi oder Esi');
      expect(_in('ja').list(names), 'Ama\u3001Kofi\u3001Esi');
      expect(_in('ar').list(names), 'Ama \u0648Kofi \u0648Esi');
    });

    test('in Spanish and in Hebrew, the word depends on the item after it', () {
      expect(_in('es').list(['Kofi', 'Isabel']), 'Kofi e Isabel');
      expect(_in('es').list(['agua', 'hielo']), 'agua y hielo');
      expect(_in('es').list(['madre', 'hija']), 'madre e hija');
      expect(_in('es').list(['7', '8'], or: true), '7 u 8');
      expect(_in('es').list(['uno', 'otro'], or: true), 'uno u otro');
      expect(_in('es').list(['10', '11'], or: true), '10 u 11');
      expect(_in('es').list(['10', '110'], or: true), '10 o 110');
      expect(_in('he').list(['\u05d0', '\u05d1']), '\u05d0 \u05d5\u05d1');
      expect(_in('he').list(['\u05d0', 'B']), '\u05d0 \u05d5-B');
    });
  });

  group('MonoFormats.of', () {
    testWidgets('has the locale of the app, and the locale of the device with no app', (tester) async {
      expect((await _formatsOf(tester, locale: const Locale('de'))).number(1.5), '1,5');
      expect((await _formatsOf(tester)).locale, tester.platformDispatcher.locale);
      expect((await _formatsOf(tester, locale: const Locale('de'), asked: const Locale('en'))).number(1.5), '1.5');
    });

    testWidgets('has 24 hours when the user selected them on the device', (tester) async {
      final day = DateTime(2026, 10, 7, 15, 5);
      const media = MediaQueryData(alwaysUse24HourFormat: true);
      expect((await _formatsOf(tester, locale: const Locale('en', 'US'), media: media)).time(day), '15:05');
      expect((await _formatsOf(tester, locale: const Locale('en', 'US'))).time(day), '3:05\u202fPM');
      // A device with 12 hours or with no selection gives the same value: the locale decides.
      expect((await _formatsOf(tester, locale: const Locale('de'))).time(day), '15:05');
    });

    testWidgets('has the formats of the app from MonoFormatsScope', (tester) async {
      final day = DateTime(2026, 10, 7);
      const formats = _ShortDates(Locale('en'));
      final own = await _formatsOf(tester, scope: formats, locale: const Locale('de'));
      expect([own.dayMonth(day), own.number(1.5)], ['7.10.', '1.5']);
      final german = await _formatsOf(tester, scope: formats, asked: const Locale('de'));
      expect([german.dayMonth(day), german.number(1.5)], ['7.10.', '1,5']);
    });

    testWidgets('a widget with formats that are equal does not build again', (tester) async {
      var builds = 0;
      final child = Builder(
        builder: (context) {
          MonoFormats.of(context);
          builds += 1;
          return const SizedBox();
        },
      );
      for (final locale in const [Locale('en'), Locale('en'), Locale('de')]) {
        await tester.pumpWidget(MonoFormatsScope(formats: MonoIntlFormats(locale), child: child));
      }
      expect(builds, 2);
    });
  });
}
