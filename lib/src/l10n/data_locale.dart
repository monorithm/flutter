import 'dart:ui' show Locale;

import 'package:intl/number_symbols_data.dart' show numberFormatSymbols;

/// The regions where an English date has the day before the month. In the other regions with no data of their own, the English of
/// the United States is the usual one.
final Set<String> _dayFirst = {
  ...'AE AG AI AT AU BB BE BM BS BW BZ CC CH CK CM CX CY CZ DE DG DK DM'.split(' '),
  ...'EE ER ES FI FJ FK FM FR GB GD GE GG GH GI GM GS GY HK HU ID IE IL'.split(' '),
  ...'IM IN IO IT JE JM KE KI KN KY LC LR LS LT LV MG MO MS MT MU MV MW'.split(' '),
  ...'MY NA NF NG NL NO NR NU NZ PG PK PL PN PT PW RO RW SB SC SD SE SG'.split(' '),
  ...'SH SI SK SL SS SX SZ TC TK TO TT TV TZ UA UG VC VG VU WS ZA ZM ZW'.split(' '),
};

/// The regions where a date has the month before the day in each language that has no data.
const Set<String> _monthFirst = {'AS', 'GU', 'MP', 'PH', 'PR', 'UM', 'US', 'VI'};

/// The nearest language with data, for a language with no data.
const Map<String, String> _nearest = {
  'fo': 'da',
  'fy': 'nl',
  'in': 'id',
  'iw': 'he',
  'kl': 'da',
  'lb': 'de',
  'mo': 'ro',
  'nn': 'nb',
  'no': 'nb',
  'rm': 'de_CH',
  'tl': 'fil',
};

/// The regions where Arabic has the Arabic digits. In the other regions, it has the Latin digits.
const Set<String> _arabicDigits = {
  ...{'BH', 'DJ', 'EG', 'ER', 'IL', 'IQ', 'JO', 'KM', 'KW', 'LB', 'MR', 'OM'},
  ...{'PS', 'QA', 'SA', 'SD', 'SO', 'SS', 'SY', 'TD', 'YD', 'YE'},
};

/// The regions where Spanish has the decimal point, as in Mexico and in the United States.
const Set<String> _spanishPoint = {
  ...{'BR', 'BZ', 'CR', 'CU', 'DO', 'GT', 'HN', 'MX', 'NI', 'PA', 'PE', 'SV'},
};

/// The regions with the Spanish of Spain, also for a locale with no region. The formats of the other regions are different.
const Set<String?> regionsOfSpain = {null, 'EA', 'ES', 'GQ', 'IC', 'PH'};

final Map<Locale, String> _names = {};

/// The name of the data of `package:intl` for [locale], for example en_GB for the English of Ghana.
///
/// Each locale has a name. A language with no data has the English data of its region, because the package then writes its texts
/// in English also. The names of the numbers and of the dates are the same.
String dataLocale(Locale locale) => _names[locale] ??= _find(locale);

String _find(Locale locale) {
  final language = locale.languageCode.toLowerCase();
  final script = locale.scriptCode?.toLowerCase();
  final region = locale.countryCode?.toUpperCase();
  final own = '${language}_$region';
  switch (language) {
    case 'en':
      if (region == null) return 'en';
      if (numberFormatSymbols.containsKey(own)) return own;
      return _dayFirst.contains(region) ? 'en_GB' : 'en';
    case 'ar':
      if (_arabicDigits.contains(region)) return 'ar_EG';
      return const {'DZ', 'LY', 'MA', 'TN'}.contains(region) ? 'ar_DZ' : 'ar';
    case 'es':
      if (region == 'US' || region == 'PR') return 'es_US';
      return _spanishPoint.contains(region) ? 'es_MX' : 'es';
    case 'pt':
      return region == null || region == 'BR' ? 'pt_BR' : 'pt_PT';
    case 'sh':
      return 'sr_Latn';
    case 'sr':
      final isLatin = script == 'latn' || script == null && region == 'ME';
      return isLatin ? 'sr_Latn' : 'sr';
    case 'yue' || 'zh':
      if (region == 'HK' || region == 'MO') return 'zh_HK';
      return region == 'TW' || script == 'hant' ? 'zh_TW' : 'zh_CN';
    case 'de' when region == 'LI':
      return 'de_CH';
  }
  if (region != null && numberFormatSymbols.containsKey(own)) return own;
  if (numberFormatSymbols.containsKey(language)) return language;
  return _nearest[language] ??
      (region != null && numberFormatSymbols.containsKey('en_$region')
          ? 'en_$region'
          : _monthFirst.contains(region)
          ? 'en'
          : 'en_GB');
}

/// The first value for [locale] in a table with the names of locales: the language with its region, then the language. English has
/// one more name, en_001, for the regions of [_dayFirst]. A language with no data then has the values of English for its region.
T? localeValue<T>(Locale locale, T? Function(String name) valueOf) {
  final language = locale.languageCode.toLowerCase();
  final region = locale.countryCode?.toUpperCase();
  final data = dataLocale(locale);
  final names = [
    if (region != null) '${language}_$region',
    if (data == 'sr_Latn' || data == 'zh_TW' || data == 'zh_HK') data,
    if (language == 'en' && _dayFirst.contains(region)) 'en_001',
    language,
    ?_nearest[language],
  ];
  for (final name in names) {
    final value = valueOf(name);
    if (value != null) return value;
  }
  final hasData = data != 'en' && !data.startsWith('en_') || language == 'en';
  return hasData ? null : _englishValue(region, valueOf);
}

T? _englishValue<T>(String? region, T? Function(String name) valueOf) =>
    (region == null ? null : valueOf('en_$region')) ??
    (_monthFirst.contains(region) ? null : valueOf('en_001')) ??
    valueOf('en');
