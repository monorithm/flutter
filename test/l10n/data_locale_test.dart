import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' show dateTimeSymbolMap;
import 'package:intl/number_symbols_data.dart' show numberFormatSymbols;
import 'package:monorithm_ui/src/l10n/data_locale.dart';
import 'package:monorithm_ui/src/l10n/formats.dart';
import 'package:monorithm_ui/src/l10n/money.dart';

import 'locales.dart';

void main() {
  test('each locale has the nearest data', () {
    const names = {
      ...{'en': 'en', 'en-US': 'en_US', 'en-GH': 'en_GB', 'en-DE': 'en_GB', 'en-IN': 'en_IN', 'en-PR': 'en'},
      ...{'ar': 'ar', 'ar-AE': 'ar', 'ar-KW': 'ar_EG', 'ar-MA': 'ar_DZ', 'es': 'es', 'es-PE': 'es_MX', 'es-CO': 'es'},
      ...{'pt': 'pt_BR', 'pt-MZ': 'pt_PT', 'zh': 'zh_CN', 'zh-Hant': 'zh_TW', 'zh-MO': 'zh_HK', 'zh-Hans-SG': 'zh_CN'},
      ...{
        'sr': 'sr',
        'sr-Latn-RS': 'sr_Latn',
        'sr-ME': 'sr_Latn',
        'de-LI': 'de_CH',
        'fr-SN': 'fr',
        'no': 'no',
        'nn': 'nb',
      },
      ...{'iw': 'he', 'in': 'id', 'tl': 'tl', 'fy-NL': 'nl', 'lb': 'de', 'rm': 'de_CH'},
      // A language with no data has the English of its region.
      ...{'ak': 'en_GB', 'tw-GH': 'en_GB', 'ha': 'en_GB', 'ig-NG': 'en_GB', 'yo': 'en_GB', 'xx-IN': 'en_IN'},
      ...{'xx-US': 'en_US', 'xx-PR': 'en', 'xx': 'en_GB'},
    };
    expect({for (final tag in names.keys) tag: dataLocale(localeOf(tag))}, names);
  });

  test('each name is a name of the data of the numbers and of the dates', () {
    final dates = dateTimeSymbolMap();
    for (final language in [...numberFormatSymbols.keys.map((name) => name.split('_').first).toSet(), 'xx']) {
      for (final region in [null, 'GH', 'NG', 'US', 'IN', 'DE', 'CH', 'EG', 'PE', 'HK', 'ZZ']) {
        final name = dataLocale(Locale(language, region));
        expect([numberFormatSymbols.containsKey(name), dates.containsKey(name)], [true, true], reason: name);
      }
    }
  });

  test('a language with no data has each format, most of them in English', () {
    final day = DateTime(2026, 10, 7, 15, 5);
    for (final tag in unknownLocales) {
      final formats = MonoIntlFormats(localeOf(tag));
      final texts = [
        ...[formats.number(-1234.5), formats.compact(12345), formats.percent(0.5), formats.money(5, 'GHS')],
        ...[formats.moneyMinor(-5, 'JPY'), formats.date(day), formats.dateTime(day), formats.monthYear(day)],
        ...[
          formats.dayMonth(day),
          formats.time(day),
          formats.clock(const Duration(seconds: 67)),
          formats.fileSize(5000),
        ],
        ...[
          formats.list(['A', 'B', 'C']),
          formats.list(['A', 'B', 'C'], or: true),
          formats.minusSign,
        ],
        ...[for (final style in MonoDateStyle.values) formats.date(day, style: style)],
        ...[for (final day in formats.weekdays) '${day.name}${day.short}${day.narrow}'],
        MonoMoney.formatMinor(5, 'XXX', locale: localeOf(tag)),
      ];
      expect(texts.every((text) => text.isNotEmpty), isTrue, reason: tag);
      expect(formats.compare('a', 'b'), isNegative);
    }
    final akan = MonoIntlFormats(localeOf('ak'));
    expect(
      [
        akan.number(-1234.5),
        akan.date(day),
        akan.time(day),
        akan.list(['Ama', 'Kofi', 'Esi']),
      ],
      // The data of the package has the words between the items also for these languages.
      ['\u22121,234.5', '7 Oct 2026', '3:05 pm', 'Ama, Kofi, ne Esi'],
    );
    expect(MonoIntlFormats(localeOf('ha-NG')).money(1000, 'NGN'), '\u20a61,000.00');
  });
}
