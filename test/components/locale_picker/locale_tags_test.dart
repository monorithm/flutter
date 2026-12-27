import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/locale_picker/locale_tags.dart';
import 'package:monorithm_ui/src/l10n/language_data.dart';

void main() {
  test('locale-picker/system: a text of a system gives a locale, and a wrong text gives null', () {
    for (final (text, tag) in [
      ('en_US.UTF-8', 'en-US'),
      ('en-US@posix', 'en-US'),
      ('de_GH.UTF-8', 'de-GH'),
      ('EN-us', 'en-US'),
      ('zh-hant-tw', 'zh-Hant-TW'),
      ('es-419', 'es-419'),
      ('ca-ES-valencia', 'ca-ES'),
      ('de-DE-u-co-phonebk', 'de-DE'),
      ('C', null),
      ('*', null),
      ('', null),
      ('-', null),
      ('en US\nsecond line', 'en'),
      ('12-DE', null),
      ('a', null),
    ]) {
      expect(MonoLocalePicker.localeOf(text)?.toLanguageTag(), tag, reason: '"$text"');
    }
  });

  test('locale-picker/value: the script of a locale can come from its region', () {
    Locale read(String tag) => parseLocale(tag)!;
    for (final (one, other, same) in [
      ('zh-TW', 'zh-Hant', true),
      ('zh-HK', 'zh-Hant', true),
      ('zh-CN', 'zh-Hans', true),
      ('zh', 'zh-Hans', true),
      ('zh-TW', 'zh-Hans', false),
      ('sr-Cyrl', 'sr-RS', true),
      ('sr-ME', 'sr-Latn', true),
      ('pa-PK', 'pa', false),
      ('en-GB', 'en-US', true),
      ('tlh', 'tlh-GH', true),
      ('de', 'en', false),
    ]) {
      expect(isSameLanguage(read(one), read(other)), same, reason: '$one and $other');
    }
    expect(
      [
        for (final tag in ['en-US', 'zh-TW', 'zh-CN', 'zh-Hans-CN', 'sr-ME']) languageOf(read(tag)).toLanguageTag(),
      ],
      ['en', 'zh-Hant', 'zh', 'zh-Hans', 'sr-Latn'],
    );
    expect(
      [
        for (final tag in ['de', 'zh-Hant', 'en', 'tlh', 'pa-Arab']) usualRegionOf(read(tag)),
      ],
      ['DE', 'TW', 'US', null, 'PK'],
    );
  });

  test('locale-picker/own-name: the data has a name, a script, and a region for each language', () {
    expect(languageData.length, greaterThan(200));
    for (final MapEntry(:key, :value) in languageData.entries) {
      expect(parseLocale(key)?.toLanguageTag(), key);
      expect([value.own.trim(), value.english.trim()], everyElement(isNotEmpty), reason: key);
      expect([value.script.length, value.region.length >= 2], [4, true], reason: key);
    }
  });
}
