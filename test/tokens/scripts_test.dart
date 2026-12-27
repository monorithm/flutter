import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/scripts.dart';
import 'package:monorithm_ui/src/l10n/scripts.g.dart';

import 'ir.dart';

/// The locale of a language tag: the language, then the script, the region, or the two.
Locale _locale(String tag) {
  final [language, ...rest] = tag.split('-');
  return Locale.fromSubtags(
    languageCode: language,
    scriptCode: rest.where((part) => part.length == 4).firstOrNull,
    countryCode: rest.where((part) => part.length == 2).firstOrNull,
  );
}

String _id(String tag) => scriptOf(_locale(tag)).id;

void main() {
  final source = irFile('scripts.json');
  final scripts = (source['scripts'] as List).cast<Json>();
  final other = source['other'] as Json;

  test('scripts/ir: each script has the values of the pinned IR', () {
    expect(ScriptTable.lineHeightStep, source['round']);
    expect(ScriptTable.all, hasLength(scripts.length));
    for (final (i, script) in ScriptTable.all.indexed) {
      final entry = scripts[i];
      final line = entry['lineHeight'] as Json;
      expect(script.id, entry['id']);
      expect(script.code, entry['code']);
      expect(script.languages, entry['languages']);
      expect(script.tags, entry['tags'] ?? isEmpty);
      expect(script.font, entry['font']);
      expect(script.letterSpacing, entry['letterSpacing']);
      expect(script.italic, entry['italic']);
      expect(script.lineHeightScale, line['scale']);
      expect(script.pointerLineHeight, line['pointer']);
      expect(script.touchLineHeight, line['touch']);
    }
    expect(ScriptTable.other.languages, other['languages']);
    expect(ScriptTable.other.tags, other['tags']);
    expect(ScriptTable.otherCodes, other['codes']);
    // The other scripts have the values of Latin, but no letter spacing.
    expect(ScriptTable.other.font, ScriptTable.latin.font);
    expect(ScriptTable.other.italic, isTrue);
    expect(ScriptTable.other.lineHeightScale, 1);
    expect(ScriptTable.other.letterSpacing, isFalse);
  });

  test('scripts/tag: the script, then the region, then the language', () {
    const ids = {
      'en': 'latin',
      'de-CH': 'latin',
      'ru': 'cyrillic',
      'el': 'greek',
      'ar-EG': 'arabic',
      'he': 'hebrew',
      'hi': 'devanagari',
      'bn': 'bengali',
      'th': 'thai',
      'ja': 'japanese',
      'ko-KR': 'korean',
      'ta': 'other',
      // The subtag of the script is stronger than the region and the language.
      'sr': 'cyrillic',
      'sr-Latn': 'latin',
      'uz-Cyrl': 'cyrillic',
      'ff-Adlm': 'other',
      'zh-Hant-CN': 'chinese-traditional',
      'zh-Hans-TW': 'chinese-simplified',
      // The region is stronger than the language.
      'sr-ME': 'latin',
      'uz-AF': 'arabic',
      'pa': 'other',
      'pa-PK': 'arabic',
      'zh': 'chinese-simplified',
      'zh-CN': 'chinese-simplified',
      'zh-TW': 'chinese-traditional',
      'zh-HK': 'chinese-traditional',
      // A language that is in no list.
      'qaa': 'latin',
    };
    for (final MapEntry(key: tag, value: id) in ids.entries) {
      expect(_id(tag), id, reason: tag);
      // The second call gets the result from the cache.
      expect(scriptOf(_locale(tag)), same(scriptOf(_locale(tag))));
    }
  });

  test('scripts/lists: each language, region, and code gives its script', () {
    for (final entry in [
      ...scripts,
      {...other, 'id': 'other', 'code': null},
    ]) {
      final id = entry['id'] as String;
      for (final language in (entry['languages'] as List).cast<String>()) {
        expect(_id(language), id, reason: language);
      }
      for (final tag in ((entry['tags'] ?? const []) as List).cast<String>()) {
        expect(_id(tag), id, reason: tag);
      }
      final codes = entry['code'] == null ? other['codes'] : [entry['code']];
      for (final code in (codes as List).cast<String>()) {
        expect(_id('en-$code'), id, reason: code);
      }
    }
  });

  test('scripts/case: the case of the letters has no effect', () {
    expect(_id('SR'), 'cyrillic');
    expect(_id('sr-latn'), 'latin');
    expect(_id('uz-af'), 'arabic');
  });

  test('scripts/line-height: the scale, then up to the next multiple', () {
    for (final script in ScriptTable.all) {
      expect(scaledLineHeight(20, script), script.pointerLineHeight);
      expect(scaledLineHeight(22, script), script.touchLineHeight);
    }
    // The scale 1 changes nothing, also for an odd number.
    expect(scaledLineHeight(17, ScriptTable.cyrillic), 17);
    expect(scaledLineHeight(17, ScriptTable.arabic), 22);
    expect(scaledLineHeight(28, ScriptTable.arabic), 34);
    expect(scaledLineHeight(28, ScriptTable.hebrew), 30);
    expect(scaledLineHeight(28, ScriptTable.japanese), 32);
  });
}
