import 'dart:ui';

/// The locale of a tag such as "en-GH" or "sr-Latn-RS".
Locale localeOf(String tag) {
  final [language, ...others] = tag.split('-');
  String? script, region;
  for (final other in others) {
    if (other.length == 4) {
      script = other;
    } else {
      region = other;
    }
  }
  return Locale.fromSubtags(languageCode: language, scriptCode: script, countryCode: region);
}

/// Languages that `package:intl` has no data for, and codes that no language has.
const List<String> unknownLocales = [
  ...['ak', 'tw', 'ee', 'ha', 'ig', 'yo', 'ak-GH', 'ee-TG', 'ha-NE', 'ig-NG', 'yo-NG', 'ga-Latn-IE'],
  ...['xx', 'xx-YY', 'qqq', 'und', 'en-ZZ', 'pt-ZZ', 'zh-Hant-ZZ', 'ff-Adlm', 'nqo', 'ckb', 'dz', 'fy-NL'],
];
