import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/l10n/scripts.dart';
import 'package:monorithm_ui/src/l10n/scripts.g.dart';

void main() {
  testWidgets('each language that the package writes with a script from right to left has that direction', (
    tester,
  ) async {
    final wrong = <String>[];
    for (final script in ScriptTable.all.where(
      (s) => {'Arab', 'Hebr', 'Thaa', 'Nkoo', 'Adlm', 'Syrc'}.contains(s.code),
    )) {
      final locales = [
        for (final l in script.languages) Locale(l),
        for (final t in script.tags) Locale(t.split('-').first, t.split('-').last),
      ];
      for (final locale in locales) {
        late TextDirection direction;
        await tester.pumpWidget(
          MonoApp(
            key: UniqueKey(),
            locale: locale,
            supportedLocales: [locale],
            home: Builder(
              builder: (c) {
                direction = Directionality.of(c);
                return const SizedBox();
              },
            ),
          ),
        );
        if (direction != TextDirection.rtl) wrong.add('$locale (${script.code})');
      }
    }
    expect(wrong, isEmpty);
  });

  test('a language with a script that the design does not have also has its direction', () {
    for (final locale in const [
      Locale('dv'),
      Locale('nqo'),
      Locale('syr'),
      Locale.fromSubtags(languageCode: 'ff', scriptCode: 'Adlm'),
      Locale.fromSubtags(languageCode: 'az', scriptCode: 'Arab'),
      Locale('UR'),
    ]) {
      expect(localeDirection(locale), TextDirection.rtl, reason: '$locale');
    }
    for (final locale in const [
      Locale('en'),
      Locale('am'),
      Locale('ff'),
      Locale('sd', 'IN'),
      Locale.fromSubtags(languageCode: 'ar', scriptCode: 'Latn'),
    ]) {
      expect(localeDirection(locale), TextDirection.ltr, reason: '$locale');
    }
  });
}
