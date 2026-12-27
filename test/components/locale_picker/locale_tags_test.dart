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
      // A language has two or three letters. A word is no tag.
      ('hello', null),
      ('hello-US', null),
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
      // The languages with two codes. nn is a different language.
      ('no', 'nb-NO', true),
      ('tl', 'fil-PH', true),
      ('no', 'nn', false),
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
        // Esperanto belongs to no region.
        for (final tag in ['de', 'zh-Hant', 'en', 'tlh', 'pa-Arab', 'eo']) usualRegionOf(read(tag)),
      ],
      ['DE', 'TW', 'US', null, 'PK', null],
    );
  });

  test('locale-picker/two-choices: a region does not change the script of a language', () {
    for (final (language, region, tag) in [
      ('zh', 'HK', 'zh-Hans-HK'),
      ('zh', 'US', 'zh-Hans-US'),
      ('zh', 'CN', 'zh-CN'),
      ('zh', 'DE', 'zh-DE'),
      ('zh-Hant', 'CN', 'zh-Hant-CN'),
      ('zh-TW', 'CN', 'zh-Hant-CN'),
      ('zh-TW', 'HK', 'zh-HK'),
      ('sr', 'ME', 'sr-Cyrl-ME'),
      ('sr-Latn', 'RS', 'sr-Latn-RS'),
      ('pa', 'PK', 'pa-Guru-PK'),
      ('de', 'GH', 'de-GH'),
      ('tlh', 'US', 'tlh-US'),
    ]) {
      expect(withRegion(parseLocale(language)!, region).toLanguageTag(), tag, reason: '$language in $region');
    }
  });

  test('locale-picker/value: each language of an app is there one time, and the same code comes first', () {
    List<Locale> read(String tags) => [for (final tag in tags.split(' ')) parseLocale(tag)!];
    for (final (locales, languages) in [
      ('en-US en-GB de', 'en de'),
      ('zh zh-Hans zh-Hant zh-Hans-CN zh-Hant-TW zh-Hant-HK', 'zh-Hans zh-Hant'),
      ('zh-Hans zh', 'zh-Hans'),
      ('en zh zh-TW', 'en zh zh-Hant'),
      ('sr sr-Latn sr-ME', 'sr sr-Latn'),
      // An app that has the two codes has two languages.
      ('no nb nn', 'no nb nn'),
    ]) {
      expect([for (final language in languagesOf(read(locales))) language.toLanguageTag()].join(' '), languages);
    }
    for (final (languages, locale, tag) in [
      ('en no', 'nb-NO', 'no'),
      ('no nb', 'nb-NO', 'nb'),
      ('nb no', 'no-NO', 'no'),
      ('en fil', 'tl-PH', 'fil'),
      ('en zh zh-Hant', 'zh-HK', 'zh-Hant'),
      ('en de', 'fr-FR', null),
    ]) {
      expect(
        findLanguage(read(languages), parseLocale(locale)!)?.toLanguageTag(),
        tag,
        reason: '$locale in $languages',
      );
    }
  });

  test('locale-picker/own-name: no name has a Georgian capital letter', () {
    // People do not write a name with one capital letter, and many fonts do not have these letters.
    for (final MapEntry(:key, :value) in languageData.entries) {
      expect(value.own.runes.where((rune) => rune >= 0x1c90 && rune <= 0x1cbf), isEmpty, reason: key);
    }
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
