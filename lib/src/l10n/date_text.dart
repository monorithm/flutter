import 'dart:ui' show Locale;

import 'package:intl/date_symbol_data_local.dart' show dateTimeSymbolMap;
import 'package:intl/date_symbols.dart' show DateSymbols;
import 'package:intl/date_time_patterns.dart' show dateTimePatternMap;

import 'data_locale.dart';
import 'digits.dart';

/// The words and the patterns of the dates in a locale, from `package:intl`.
///
/// The class reads the data itself. Thus it does not change the data that an app or `flutter_localizations` gave to `DateFormat`, and
/// there is nothing to load before the first frame.
class DateText {
  DateText._(this.locale, this.symbols, this._patterns);

  /// The words of [locale]. The function keeps them for the next call.
  static DateText of(Locale locale) => _known[locale] ??= DateText._(
    locale,
    _symbols[dataLocale(locale)] ?? _symbols['en']!,
    _allPatterns[dataLocale(locale)] ?? _allPatterns['en']!,
  );

  static final Map<Locale, DateText> _known = {};
  static final Map<String, DateSymbols> _symbols = dateTimeSymbolMap();
  static final Map<String, Map<String, String>> _allPatterns = dateTimePatternMap();

  /// The locale of the words.
  final Locale locale;

  /// The names of the months and of the days, and the words for the two halves of a day.
  final DateSymbols symbols;

  final Map<String, String> _patterns;

  /// The text of [date] for [skeleton], for example `yMMMd`. The skeleton tells the parts, and the locale tells their sequence.
  String write(DateTime date, String skeleton) {
    // In the Portuguese of Portugal, the data has only numbers for the day and the short name of the month.
    final pattern = skeleton == 'MMMd' && symbols.NAME == 'pt_PT' ? "d 'de' MMM" : _patterns[skeleton]!;
    return _write(date, pattern);
  }

  /// The time with 24 hours or with 12 hours.
  String time(DateTime date, {required bool is24Hour}) {
    final own = _patterns['jm']!;
    final has12Hours = own.contains('h');
    if (is24Hour) return _write(date, has12Hours ? _patterns['Hm']! : own);
    return _write(date, has12Hours ? own : _twelveHours());
  }

  /// The pattern with 12 hours for a language whose usual pattern has 24 hours.
  String _twelveHours() => switch (locale.languageCode) {
    'da' || 'fi' || 'id' => 'h.mm a',
    'hu' || 'si' || 'tr' => 'a h:mm',
    'ja' || 'zh' => 'ah:mm',
    _ => 'h:mm a',
  };

  /// The region of the locale. For a language that `package:intl` does not have, and for one with a different first day in its data,
  /// it is the region with the most readers.
  String? get _region =>
      locale.countryCode?.toUpperCase() ??
      const {'ak': 'GH', 'chr': 'US', 'ee': 'GH', 'is': 'IS', 'tw': 'GH'}[locale.languageCode];

  /// The locale has 24 hours, when the user made no selection on the device.
  bool get is24Hour {
    final region = _region;
    if (region == null) return !_patterns['jm']!.contains('h');
    // French is the one language of Canada that has 24 hours.
    if (region == 'CA') return locale.languageCode == 'fr';
    return !_twelveHourRegions.contains(region);
  }

  /// The first day of the week, from [DateTime.monday] to [DateTime.sunday].
  int get firstDayOfWeek {
    final region = _region;
    if (region == null) return symbols.FIRSTDAYOFWEEK + 1;
    if (_sundayRegions.contains(region)) return DateTime.sunday;
    if (_saturdayRegions.contains(region)) return DateTime.saturday;
    return region == 'MV' ? DateTime.friday : DateTime.monday;
  }

  String _write(DateTime date, String pattern) {
    final text = StringBuffer();
    for (final match in _parts.allMatches(pattern)) {
      final part = match[0]!;
      if (part == "''") {
        text.write("'");
      } else if (part.startsWith("'")) {
        text.write(part.substring(1, part.length - 1).replaceAll("''", "'"));
      } else {
        text.write(_field(date, part));
      }
    }
    return text.toString();
  }

  /// A quoted text, a run of one letter, or a different character.
  static final RegExp _parts = RegExp(r"'(?:[^']|'')+'|''|([A-Za-z])\1*|.");

  String _field(DateTime date, String field) {
    final month = date.month - 1;
    // Sunday is the first name in the data, and the last day of the week in Dart.
    final day = date.weekday % 7;
    return switch (field) {
      'y' => _number(date.year),
      'yy' => _number(date.year % 100, 2),
      'M' || 'L' => _number(date.month),
      'MM' || 'LL' => _number(date.month, 2),
      'MMM' => symbols.SHORTMONTHS[month],
      'LLL' => symbols.STANDALONESHORTMONTHS[month],
      'MMMM' => symbols.MONTHS[month],
      'LLLL' => symbols.STANDALONEMONTHS[month],
      'MMMMM' => symbols.NARROWMONTHS[month],
      'd' => _number(date.day),
      'dd' => _number(date.day, 2),
      'E' || 'EE' || 'EEE' => symbols.SHORTWEEKDAYS[day],
      'EEEE' => symbols.WEEKDAYS[day],
      'ccc' => symbols.STANDALONESHORTWEEKDAYS[day],
      'cccc' => symbols.STANDALONEWEEKDAYS[day],
      'H' => _number(date.hour),
      'HH' => _number(date.hour, 2),
      'h' => _number((date.hour + 11) % 12 + 1),
      'hh' => _number((date.hour + 11) % 12 + 1, 2),
      'mm' => _number(date.minute, 2),
      'a' => _halfOfDay(date.hour < 12 ? 0 : 1),
      _ => field,
    };
  }

  /// The word for a half of the day. In some languages the data has only the first letter, which is not clear: "3:05 p". In Arabic, one
  /// letter is the usual word.
  String _halfOfDay(int half) {
    final word = symbols.AMPMS[half];
    final isClear = word.replaceAll('.', '').length > 1 || word.codeUnitAt(0) >= 0x0600;
    return isClear ? word : const ['AM', 'PM'][half];
  }

  String _number(int value, [int length = 1]) => toLocaleDigits('$value'.padLeft(length, '0'), locale);
}

/// The regions where the week starts on Sunday. In each other region with no entry, it starts on Monday.
final Set<String> _sundayRegions =
    ('AG AS BD BR BS BT BW BZ CA CO DM DO ET GT GU HK HN ID IL IN IS JM JP KE KH KR '
            'LA MH MM MO MT MX MZ NI NP PA PE PH PK PR PT PY SA SG SV TH TT TW UM US '
            'VE VI WS YE ZA ZW')
        .split(' ')
        .toSet();

/// The regions where the week starts on Saturday.
const Set<String> _saturdayRegions = {
  ...{'AF', 'BH', 'DJ', 'DZ', 'EG', 'IQ', 'IR', 'JO', 'KW', 'LY', 'OM', 'QA'},
  ...{'SD', 'SY'},
};

/// The regions where people write the time with 12 hours, in each language of the region.
final Set<String> _twelveHourRegions =
    ('AE AG AL AS AU BB BD BH BM BN BO BS CO CR CU CY DJ DM DO DZ EC EG EH ER ET '
            'FJ FM GD GH GM GR GT GU GY HK HN IN IQ JM JO KH KI KN KP KR KW KY LB LC '
            'LR LS LY MH MO MP MR MW MX MY NA NI NZ OM PA PE PG PH PK PR PS PW QA SA '
            'SB SD SG SL SO SS SV SY SZ TC TD TN TO TT TW UM US VC VE VG VI VU WS YE')
        .split(' ')
        .toSet();
