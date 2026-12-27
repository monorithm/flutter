import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/localizations.dart';

class _GermanWords extends MonoLocalizations {
  const _GermanWords();

  @override
  String get commonClose => 'Schlie\u00dfen';

  @override
  String get toastDismiss => 'Hinweis schlie\u00dfen';

  @override
  String commandMenuCount(String count, int amount) => amount == 1 ? '$count Ergebnis' : '$count Ergebnisse';
}

/// The plural forms of Polish: one, few, and many.
class _PolishWords extends MonoLocalizations {
  const _PolishWords();

  @override
  String commandMenuCount(String count, int amount) => switch ((amount % 10, amount % 100)) {
    _ when amount == 1 => '$count wynik',
    (>= 2 && <= 4, < 12 || > 14) => '$count wyniki',
    _ => '$count wynik\u00f3w',
  };
}

class _GermanDelegate extends LocalizationsDelegate<MonoLocalizations> {
  const _GermanDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'de';

  @override
  Future<MonoLocalizations> load(Locale locale) => SynchronousFuture(const _GermanWords());

  @override
  bool shouldReload(_GermanDelegate old) => false;
}

/// The texts that a widget gets from [MonoLocalizations.of].
Future<MonoLocalizations> _wordsIn(WidgetTester tester, Widget Function(Widget child) app) async {
  late MonoLocalizations words;
  await tester.pumpWidget(
    app(
      Builder(
        builder: (context) {
          words = MonoLocalizations.of(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return words;
}

Widget _app(Locale locale, List<LocalizationsDelegate<Object?>> delegates, Widget child) =>
    Localizations(locale: locale, delegates: [...delegates, DefaultWidgetsLocalizations.delegate], child: child);

void main() {
  testWidgets('the texts are English when the app gives nothing', (tester) async {
    expect((await _wordsIn(tester, (child) => child)).commonClose, 'Close');
    expect((await _wordsIn(tester, (child) => _app(const Locale('de'), const [], child))).commonClose, 'Close');
    final words = await _wordsIn(
      tester,
      (child) => _app(const Locale('ak'), const [MonoLocalizations.delegate], child),
    );
    expect(words.commonClose, 'Close');
  });

  testWidgets('the delegate of an app gives its texts, and a text with no translation stays English', (tester) async {
    final words = await _wordsIn(
      tester,
      (child) => _app(const Locale('de'), const [_GermanDelegate(), MonoLocalizations.delegate], child),
    );
    expect(words, isA<_GermanWords>());
    expect([words.commonClose, words.commonBack], ['Schlie\u00dfen', 'Back']);
    final english = await _wordsIn(
      tester,
      (child) => _app(const Locale('en'), const [_GermanDelegate(), MonoLocalizations.delegate], child),
    );
    expect(english.commonClose, 'Close');
  });

  testWidgets('MonoWords gives the texts with no delegate, and it is stronger than a delegate', (tester) async {
    final words = await _wordsIn(
      tester,
      (child) => _app(const Locale('en'), const [
        MonoLocalizations.delegate,
      ], MonoWords(words: const _GermanWords(), child: child)),
    );
    expect(words.commonClose, 'Schlie\u00dfen');
  });

  testWidgets('a widget gets the new texts when the app changes them', (tester) async {
    final texts = <String>[];
    final child = Builder(
      builder: (context) {
        texts.add(MonoLocalizations.of(context).commonClose);
        return const SizedBox();
      },
    );
    for (final words in const [MonoLocalizations(), MonoLocalizations(), _GermanWords()]) {
      await tester.pumpWidget(MonoWords(words: words, child: child));
    }
    expect(texts, ['Close', 'Schlie\u00dfen']);
  });

  test('a common word is the text of each component, and one component can have a different text', () {
    const words = _GermanWords();
    expect(
      [words.dialogClose, words.bottomSheetClose, words.toastDismiss],
      [
        ...['Schlie\u00dfen', 'Schlie\u00dfen', 'Hinweis schlie\u00dfen'],
      ],
    );
  });

  test('a text with a count has the plural forms of its language', () {
    String english(int count) => const MonoLocalizations().commandMenuCount('$count', count);
    expect([0, 1, 2].map(english), ['0 results', '1 result', '2 results']);
    String polish(int count) => const _PolishWords().commandMenuCount('$count', count);
    expect([1, 3, 5, 12, 22, 25].map(polish), [
      ...['1 wynik', '3 wyniki', '5 wynik\u00f3w', '12 wynik\u00f3w', '22 wyniki', '25 wynik\u00f3w'],
    ]);
  });

  test('each component of the design has its file, and MonoLocalizations has its texts', () {
    final contracts = Directory('design/ir').listSync().whereType<Directory>().expand(
      (version) => Directory('${version.path}/contracts').existsSync()
          ? Directory('${version.path}/contracts').listSync().whereType<File>()
          : const <File>[],
    );
    final ids = {
      for (final file in contracts)
        if (file.path.endsWith('.json')) (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['id']! as String,
    };
    expect(ids, isNotEmpty);
    final library = File('lib/src/l10n/localizations.dart').readAsStringSync();
    for (final id in ids) {
      final parts = id.split('-');
      final mixin = '${parts.map((part) => part[0].toUpperCase() + part.substring(1)).join()}Words';
      final file = File('lib/src/l10n/words/${parts.join('_')}_words.dart');
      expect(file.existsSync(), isTrue, reason: file.path);
      expect(file.readAsStringSync(), contains('mixin $mixin'), reason: id);
      expect(library, matches(RegExp('\\b$mixin\\b')), reason: id);
    }
  });
}
