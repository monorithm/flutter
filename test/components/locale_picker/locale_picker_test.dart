import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/directed_text.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../base/announcements.dart';
import '../../common/common_tests.dart';

// n/a locale-picker/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a locale-picker/early-text: a Flutter app shows no page before its code runs.
// n/a locale-picker/platform: the app opens the page of the system with a plugin. The documentation of the class tells it.
// n/a locale-picker/watch: a watch does not show the picker.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _hans = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
const _hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
const _tlh = Locale('tlh');
const _languages = [Locale('en'), Locale('de'), Locale('fr'), Locale('ar'), _hans, Locale('ak')];
const _regions = ['US', 'DE', 'GH', 'EG'];

/// More languages than the list can show at one time.
final _many = [for (final code in 'en de fr es pt it nl pl cs da fi sv hu ro tr id vi'.split(' ')) Locale(code)];

const _enter = LogicalKeyboardKey.enter;
const _escape = LogicalKeyboardKey.escape;
const _down = LogicalKeyboardKey.arrowDown;
const _up = LogicalKeyboardKey.arrowUp;
const _tab = LogicalKeyboardKey.tab;

MonoLocalePicker _picker({
  Key? key,
  List<Locale> languages = _languages,
  List<String> regions = _regions,
  Map<String, String> languageNames = const {},
  Locale? value,
  Locale? initialValue,
  ValueChanged<Locale>? onChanged,
  List<Locale>? systemLocales = const [Locale('fr', 'CA'), Locale('de', 'DE')],
  String? currency,
  bool preview = true,
  MonoLocalePickerMessages messages = const MonoLocalePickerMessages(),
  bool enabled = true,
  String? disabledReason,
  ValueChanged<bool>? onFocusChange,
}) => MonoLocalePicker(
  key: key,
  languages: languages,
  regions: regions,
  languageNames: languageNames,
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  systemLocales: systemLocales,
  currency: currency,
  preview: preview,
  messages: messages,
  enabled: enabled,
  disabledReason: disabledReason,
  name: 'locale',
  onFocusChange: onFocusChange,
);

final Finder _input = find.byType(EditableText);
final Finder _rows = find.byType(OptionRow);
Finder _option(String name) => find.ancestor(of: find.text(name, findRichText: true).first, matching: _rows).first;

String _name(OptionRow row) => row.label.string.split(',').first;
List<String> _names(WidgetTester tester) => [for (final row in tester.widgetList<OptionRow>(_rows)) _name(row)];
List<String> _selected(WidgetTester tester) => [
  for (final row in tester.widgetList<OptionRow>(_rows))
    if (row.isSelected) _name(row),
];
List<String> _active(WidgetTester tester) => [
  for (final row in tester.widgetList<OptionRow>(_rows))
    if (row.isActive) _name(row),
];
bool _isInView(WidgetTester tester, String name) {
  final row = find.ancestor(of: find.text(name, findRichText: true), matching: _rows);
  if (row.evaluate().isEmpty) return false;
  final list = tester.getRect(find.ancestor(of: _rows.first, matching: find.byType(ClipRRect)).first);
  final Rect(:top, :bottom) = tester.getRect(row.first);
  return top >= list.top && bottom <= list.bottom;
}

String _query(WidgetTester tester) => tester.widget<EditableText>(_input).controller.text;
bool _hasFocus(WidgetTester tester) => tester.widget<EditableText>(_input).focusNode.hasPrimaryFocus;
String _regionText(WidgetTester tester) => tester
    .widget<DirectedText>(
      find.descendant(of: find.byType(MonoSelect<String>), matching: find.byType(DirectedText)).at(1),
    )
    .data;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_input, text);
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _region(WidgetTester tester, String name) async {
  await _tap(tester, find.descendant(of: find.byType(MonoSelect<String>), matching: find.byType(FieldBox)));
  await tester.tap(find.ancestor(of: find.text(name).last, matching: _rows).last);
  await tester.pumpAndSettle();
}

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => _picker(currency: 'EUR'),
    'long': (_) =>
        _picker(languages: const [Locale('en'), _tlh], languageNames: const {'tlh': _long}, initialValue: _tlh),
    'disabled': (_) => _picker(enabled: false, disabledReason: _long),
  };
  sizeTests('locale-picker', samples);
  targetTests('locale-picker', samples);
  contrastTests('locale-picker', {...samples}..remove('disabled'));

  group('locale-picker: the two choices', () {
    testWidgets('locale-picker/two-choices: a new language keeps the region, and a new region keeps the language', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpMono(
        _picker(initialValue: const Locale('en', 'DE'), onChanged: (locale) => changes.add(locale.toLanguageTag())),
      );
      await _tap(tester, _option('Fran\u00e7ais'));
      await _region(tester, 'Ghana');
      expect(changes, ['fr-DE', 'fr-GH']);
      expect(_selected(tester), ['Fran\u00e7ais']);
      expect(find.text('The region sets the formats. It does not change the language.'), findsOneWidget);
    });

    testWidgets('locale-picker/value: one tag, and the form sends it', (tester) async {
      final form = TestForm();
      Widget page(Locale value) => FormScope(
        registry: form,
        child: _picker(value: value),
      );
      await tester.pumpMono(page(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans', countryCode: 'DE')));
      expect(
        [form.values, form.fields.length],
        [
          {'locale': 'zh-Hans-DE'},
          1,
        ],
      );
      expect(_selected(tester), ['\u7b80\u4f53\u4e2d\u6587']);
      // The app owns the value.
      await _tap(tester, _option('Deutsch'));
      await tester.pump();
      expect(form.values, {'locale': 'zh-Hans-DE'});
      await tester.pumpMono(page(const Locale('de', 'GH')));
      expect(
        [form.values, _selected(tester)],
        [
          {'locale': 'de-GH'},
          ['Deutsch'],
        ],
      );
    });

    testWidgets('locale-picker/value: a tag with no script selects the language with the same script', (tester) async {
      final changes = <String>[];
      Widget page(Locale value) => _picker(
        languages: const [Locale('en'), _hans, _hant],
        value: value,
        onChanged: (locale) => changes.add(locale.toLanguageTag()),
      );
      await tester.pumpMono(page(const Locale('zh', 'CN')));
      expect(_selected(tester), ['\u7b80\u4f53\u4e2d\u6587']);
      await tester.pumpMono(page(const Locale('zh', 'TW')));
      expect(_selected(tester), ['\u7e41\u9ad4\u4e2d\u6587']);
      // A press on the selected language is no change. A new region keeps the language of the list.
      await _tap(tester, _option('\u7e41\u9ad4\u4e2d\u6587'));
      expect(changes, isEmpty);
      await _region(tester, 'Ghana');
      expect(changes, ['zh-Hant-GH']);
    });

    testWidgets('locale-picker/two-choices: a region in which people write a different script keeps the language', (
      tester,
    ) async {
      const latin = Locale.fromSubtags(languageCode: 'sr', scriptCode: 'Latn');
      const chinese = '\u4e2d\u6587';
      const serbian = '\u0421\u0440\u043f\u0441\u043a\u0438';
      for (final (languages, value, own, region, tag) in [
        (
          const [Locale('zh'), Locale('zh', 'TW')],
          const Locale('zh', 'CN'),
          chinese,
          'Hong Kong SAR China',
          'zh-Hans-HK',
        ),
        (const [Locale('en'), Locale('zh')], const Locale('zh', 'CN'), chinese, 'United States', 'zh-Hans-US'),
        (const [Locale('en'), Locale('sr'), latin], const Locale('sr', 'RS'), serbian, 'Montenegro', 'sr-Cyrl-ME'),
      ]) {
        final changes = <String>[];
        await tester.pumpMono(
          _picker(
            key: UniqueKey(),
            languages: languages,
            regions: const ['US', 'HK', 'ME'],
            initialValue: value,
            onChanged: (locale) => changes.add(locale.toLanguageTag()),
          ),
        );
        expect(_selected(tester), [own]);
        await _region(tester, region);
        expect((_selected(tester).join(), changes.join(' ')), (own, tag));
      }
      // The language comes after the region.
      final changes = <String>[];
      await tester.pumpMono(
        _picker(
          key: UniqueKey(),
          languages: const [Locale('en'), Locale('zh')],
          initialValue: const Locale('en', 'US'),
          onChanged: (locale) => changes.add(locale.toLanguageTag()),
        ),
      );
      await _tap(tester, _option(chinese));
      expect((_selected(tester).join(), changes.join(' ')), (chinese, 'zh-Hans-US'));
    });

    testWidgets('locale-picker/value: zh, zh-Hans, and zh-Hant of an app are two languages', (tester) async {
      final changes = <String>[];
      await tester.pumpMono(
        _picker(
          languages: const [Locale('en'), Locale('zh'), _hans, _hant],
          systemLocales: const [],
          initialValue: const Locale('en', 'DE'),
          onChanged: (locale) => changes.add(locale.toLanguageTag()),
        ),
      );
      expect(_names(tester), ['English', '\u7b80\u4f53\u4e2d\u6587', '\u7e41\u9ad4\u4e2d\u6587']);
      await _tap(tester, _option('\u7b80\u4f53\u4e2d\u6587'));
      expect((_selected(tester).join(), changes.join(' ')), ('\u7b80\u4f53\u4e2d\u6587', 'zh-Hans-DE'));
    });

    testWidgets('locale-picker/value: a region that the app does not have stays, one time in the list', (tester) async {
      await tester.pumpMono(_picker(initialValue: const Locale('en', 'GB')));
      expect(_regionText(tester), 'United Kingdom');
      await _tap(tester, find.descendant(of: find.byType(MonoSelect<String>), matching: find.byType(FieldBox)));
      final names = [
        for (final row in tester.widgetList<OptionRow>(_rows))
          if (!_languageNames.contains(_name(row))) _name(row),
      ];
      expect(names, ['Egypt', 'Germany', 'Ghana', 'United Kingdom', 'United States']);
    });

    testWidgets('locale-picker/value: a tag with no region gets the usual region of its language', (tester) async {
      final form = TestForm();
      Future<Object?> sent(Locale value, {List<Locale> system = const [Locale('en', 'GH')]}) async {
        await tester.pumpMono(
          FormScope(
            registry: form,
            child: _picker(
              key: UniqueKey(),
              languages: const [Locale('en'), _tlh],
              value: value,
              systemLocales: system,
            ),
          ),
        );
        return form.values['locale'];
      }

      expect(await sent(const Locale('de')), 'de-DE');
      expect(await sent(_tlh), 'tlh-GH');
      expect(await sent(_tlh, system: const []), 'tlh-US');
    });

    testWidgets('locale-picker/system: a picker with no value goes into a form with the choices of the device', (
      tester,
    ) async {
      final form = MonoFormController();
      addTearDown(form.dispose);
      final device = tester.platformDispatcher..localesTestValue = const [Locale('de', 'DE')];
      addTearDown(device.clearLocalesTestValue);
      await tester.pumpMono(
        MonoForm(controller: form, onSubmit: (_) => null, children: [_picker(systemLocales: null)]),
      );
      expect(form.values, {'locale': 'de-DE'});
      // The user changes the languages of the device while the page is open. This is not a change in the form.
      device.localesTestValue = const [Locale('fr', 'GH'), Locale('de', 'DE')];
      await tester.pumpAndSettle();
      expect((form.values['locale'], form.isChanged), ('fr-GH', false));
    });

    testWidgets('locale-picker/system: the first language and the first region of the device that the app has', (
      tester,
    ) async {
      final form = TestForm();
      Future<Object?> sent(List<Locale>? system) async {
        await tester.pumpMono(
          FormScope(
            registry: form,
            child: _picker(systemLocales: system),
          ),
        );
        return form.values['locale'];
      }

      expect(await sent(const [Locale('fr', 'CA'), Locale('de', 'DE')]), 'fr-DE');
      expect(await sent(const [Locale('zh', 'CN'), Locale('en', 'US')]), 'zh-Hans-US');
      // zh-TW has a different script. The app has no region of the device, but the first one is still the region of the user.
      expect(await sent(const [Locale('zh', 'TW'), Locale('ja')]), 'en-TW');
      expect(await sent(const [Locale('und'), Locale('c')]), 'en-US');
      expect(await sent(const []), 'en-US');
      tester.platformDispatcher.localesTestValue = const [Locale('ar', 'EG')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      expect(await sent(null), 'ar-EG');
      tester.platformDispatcher.localesTestValue = const [Locale('de', 'GH')];
      await tester.pumpAndSettle();
      expect(form.values, {'locale': 'de-GH'});
    });

    testWidgets('locale-picker/system: the region of the device also counts when the app does not have it', (
      tester,
    ) async {
      for (final (regions, value, system, name) in [
        // Klingon and Esperanto have no usual region.
        (const ['US', 'DE'], _tlh, const [Locale('en', 'KE')], 'Kenya'),
        (const ['US', 'DE'], const Locale('eo'), const [Locale('en', 'KE'), Locale('de', 'DE')], 'Germany'),
        (const ['GH'], null, const [Locale('eo')], 'Ghana'),
        (const <String>[], null, const [Locale('de', 'DE')], 'Germany'),
        (const <String>[], null, const <Locale>[], 'United States'),
      ]) {
        await tester.pumpMono(
          _picker(
            key: UniqueKey(),
            languages: const [Locale('en'), Locale('eo'), _tlh],
            regions: regions,
            value: value,
            systemLocales: system,
          ),
        );
        expect(_regionText(tester), name, reason: '$value with $regions on $system');
      }
    });

    testWidgets('locale-picker/value: an area with a number has a name', (tester) async {
      for (final (value, name) in [
        (const Locale('es', '419'), 'Latin America'),
        (const Locale('en', '001'), 'World'),
        (const Locale('en', '150'), 'Europe'),
      ]) {
        await tester.pumpMono(_picker(value: value));
        expect(_regionText(tester), name);
      }
    });

    testWidgets('locale-picker/value: a language that the app does not have stays, and the list shows no selection', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <String>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(initialValue: const Locale('it'), onChanged: (locale) => changes.add(locale.toLanguageTag())),
        ),
      );
      expect((_selected(tester).length, form.values['locale']), (0, 'it-IT'));
      await _region(tester, 'Ghana');
      await _tap(tester, _option('Deutsch'));
      expect((changes.join(' '), _selected(tester).join()), ('it-GH de-GH', 'Deutsch'));
    });

    testWidgets('locale-picker/value: a region code in small letters is an error of the app', (tester) async {
      await tester.pumpMono(_picker(regions: const ['de', 'US']));
      expect('${tester.takeException()}', contains('A region has two capital letters or three digits'));
      await tester.pumpMono(_picker(key: UniqueKey(), regions: const ['DE', '419']));
      expect(tester.takeException(), isNull);
    });

    testWidgets('locale-picker/system: a language with two codes, for example Norwegian', (tester) async {
      Future<(String, String)> page(List<Locale> languages, {Locale? value, List<Locale> system = const []}) async {
        await tester.pumpMono(_picker(key: UniqueKey(), languages: languages, value: value, systemLocales: system));
        final first = tester.widget<OptionRow>(_rows.first).label.string;
        return (_selected(tester).join(' '), first);
      }

      const english = Locale('en');
      const no = Locale('no');
      const nb = Locale('nb');
      const system = [Locale('nb', 'NO')];
      const note = 'Language of the system';
      expect(await page(const [english, no], system: system), ('Norsk', 'Norsk, Norwegian, $note'));
      expect(await page(const [english, no, nb], system: system), (
        'Norsk bokm\u00e5l',
        'Norsk bokm\u00e5l, Norwegian Bokm\u00e5l, $note',
      ));
      expect(await page(const [english, nb], value: const Locale('no', 'NO')), (
        'Norsk bokm\u00e5l',
        'English, English, en',
      ));
      expect((await page(const [english, Locale('fil')], value: const Locale('tl', 'PH'))).$1, 'Filipino');
    });

    testWidgets('locale-picker/preview: the formats of the two choices, and the currency of the app', (tester) async {
      Map<String, String> rows() => {
        for (final item in tester.widget<MonoKeyValueList>(find.byType(MonoKeyValueList)).items)
          item.label: item.value ?? (item.child! as DirectedText).data,
      };
      await tester.pumpMono(_picker(value: const Locale('de', 'DE'), currency: 'EUR'));
      expect(rows(), {
        'Locale tag, BCP 47': 'de-DE',
        'Date': '15. November 2026',
        'Time': '18:30',
        'Number': '1.234.567,5',
        'Amount in EUR': '1.234,50\u00a0\u20ac',
        'Week starts': 'Montag',
      });
      await tester.pumpMono(_picker(value: const Locale('en', 'US'), currency: 'EUR'));
      expect(
        [rows()['Date'], rows()['Number'], rows()['Amount in EUR'], rows()['Week starts']],
        ['November 15, 2026', '1,234,567.5', '\u20ac1,234.50', 'Sunday'],
      );
      await tester.pumpMono(_picker(value: const Locale('en', 'US')));
      expect(rows().keys, isNot(contains(startsWith('Amount'))));
      await tester.pumpMono(_picker(preview: false));
      expect(find.byType(MonoKeyValueList), findsNothing);
    });

    testWidgets('locale-picker/two-choices, locale-picker/preview: an app can change each text of one picker', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final messages = MonoLocalePickerMessages(
        count: (count, amount) => 'Count $count of $amount',
        empty: 'Empty',
        search: 'Search',
        system: 'System',
        region: 'Region',
        regionHelp: 'Region help',
        preview: 'Preview',
        tag: 'Tag',
        date: 'Date of the app',
        time: 'Time of the app',
        number: 'Number of the app',
        amount: (currency) => 'Price in $currency',
        week: 'Week',
      );
      await tester.pumpMono(_picker(messages: messages, currency: 'EUR'));
      expect(find.bySemanticsLabel('Preview'), findsOneWidget);
      for (final text in ['Count 6 of 6', 'Search', 'System', 'Region', 'Region help']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(
        [for (final item in tester.widget<MonoKeyValueList>(find.byType(MonoKeyValueList)).items) item.label],
        ['Tag', 'Date of the app', 'Time of the app', 'Number of the app', 'Price in EUR', 'Week'],
      );
      await _type(tester, 'zzz');
      expect(find.text('Empty'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('locale-picker: the list', () {
    testWidgets('locale-picker/own-name: the own name with its language, and the name in the language of the app', (
      tester,
    ) async {
      await tester.pumpMono(
        _picker(languages: const [Locale('de'), Locale('ar'), _tlh], languageNames: const {'tlh': 'Sample'}),
      );
      final rows = tester.widgetList<OptionRow>(_rows).toList();
      expect(
        [for (final row in rows) row.label.string.split(',').take(2).join(' /')],
        ['Deutsch / German', '\u0627\u0644\u0639\u0631\u0628\u064a\u0629 / Arabic', 'Sample / Sample'],
      );
      expect(
        [for (final row in rows) (row.label.attributes.single as LocaleStringAttribute).locale],
        const [Locale('de'), Locale('ar'), _tlh],
      );
      final arabic = tester.widget<RichText>(
        find.text('\u0627\u0644\u0639\u0631\u0628\u064a\u0629', findRichText: true),
      );
      expect([arabic.locale, arabic.textDirection], [const Locale('ar'), TextDirection.rtl]);
    });

    testWidgets('locale-picker/own-name: the names of the app also have the tag of its language with a region', (
      tester,
    ) async {
      await tester.pumpMono(
        _picker(
          languages: const [Locale('tlh', 'US'), Locale('zh'), _hans, _hant, Locale('de')],
          languageNames: const {'tlh-US': 'Sample', 'zh': 'Plain', 'zh-TW': 'Traditional', 'x': 'No tag'},
          systemLocales: const [],
        ),
      );
      expect(_names(tester), ['Sample', 'Plain', 'Traditional', 'Deutsch']);
    });

    testWidgets(
      'locale-picker/sequence, locale-picker/no-flag: the language of the system, then the codes, and no flag',
      (tester) async {
        await tester.pumpMono(_picker(), around: const Around(size: Size(390, 1200)));
        final spoken = [for (final row in tester.widgetList<OptionRow>(_rows)) row.label.string];
        expect(spoken.first, 'Fran\u00e7ais, French, Language of the system');
        expect([for (final text in spoken.skip(1)) text.split(', ').last], ['en', 'de', 'ar', 'zh-Hans', 'ak']);
        expect(spoken.join(), isNot(matches(RegExp(r'\p{Regional_Indicator}', unicode: true))));
        expect(find.descendant(of: _rows, matching: find.byType(Image)), findsNothing);
      },
    );

    testWidgets('locale-picker/sequence: a locale with a region is one language', (tester) async {
      await tester.pumpMono(
        _picker(languages: const [Locale('en', 'US'), Locale('en', 'GB'), Locale('zh', 'TW')], systemLocales: const []),
      );
      expect(
        [for (final row in tester.widgetList<OptionRow>(_rows)) row.label.string.split(', ').last],
        ['en', 'zh-Hant'],
      );
    });

    testWidgets('locale-picker/search: the own name, the name in the current language, and the start of the code', (
      tester,
    ) async {
      await tester.pumpMono(_picker());
      for (final (query, result) in [
        ('francais', ['Fran\u00e7ais']),
        ('german', ['Deutsch']),
        ('zh', ['\u7b80\u4f53\u4e2d\u6587']),
        ('AR', ['\u0627\u0644\u0639\u0631\u0628\u064a\u0629']),
        ('system', <String>[]),
      ]) {
        await _type(tester, query);
        expect(_names(tester), result, reason: query);
      }
      expect(find.text('No language matches. Search by the name or by the code, for example de.'), findsOneWidget);
      expect(find.text('1 language'), findsNothing);
    });

    testWidgets('locale-picker/search: the start of the code comes first, and then the full name', (tester) async {
      await tester.pumpMono(
        _picker(
          languages: const [Locale('ckb'), Locale('ku'), Locale('sma'), Locale('se'), Locale('sv')],
          languageNames: const {'sma': 'Sample'},
          systemLocales: const [],
        ),
      );
      List<String> codes() => [
        for (final row in tester.widgetList<OptionRow>(_rows)) row.label.string.split(', ').last,
      ];
      await _type(tester, 'kurdish');
      expect(codes(), ['ku', 'ckb']);
      await _type(tester, 's');
      expect(codes().take(3), ['sma', 'se', 'sv']);
    });

    testWidgets('locale-picker/search: a full code comes before a longer code', (tester) async {
      final changes = <String>[];
      await tester.pumpMono(
        _picker(
          languages: const [Locale('fil'), Locale('fi'), _hant, _hans, Locale('zu')],
          systemLocales: const [],
          onChanged: (locale) => changes.add(locale.languageCode),
        ),
        around: _desktop,
      );
      for (final (query, names) in [
        ('fi', ['Suomi', 'Filipino']),
        ('FIL', ['Filipino']),
        ('zh', ['\u7e41\u9ad4\u4e2d\u6587', '\u7b80\u4f53\u4e2d\u6587']),
        ('zh-hans', ['\u7b80\u4f53\u4e2d\u6587']),
      ]) {
        await _type(tester, query);
        // "Simplified Chinese" also has the letters "fi".
        expect(_names(tester).take(names.length), names, reason: query);
      }
      await _type(tester, 'fi');
      await _press(tester, _enter);
      expect(changes, ['fi']);
    });

    testWidgets('locale-picker/search: a query with no letter and no digit finds no language', (tester) async {
      final changes = <Locale>[];
      await tester.pumpMono(_picker(onChanged: changes.add), around: _desktop);
      for (final query in ["'", '\u2019', "''"]) {
        await _type(tester, query);
        expect(_rows, findsNothing, reason: query);
        await _press(tester, _enter);
      }
      expect(changes, isEmpty);
      // Spaces are no query.
      await _type(tester, '  ');
      expect((_names(tester).length, _active(tester).length), (_languages.length, 0));
    });

    testWidgets('locale-picker/keyboard: the arrows and Enter select, and Escape removes the query only', (
      tester,
    ) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(initialValue: const Locale('en', 'US')),
        ),
        around: _desktop,
      );
      await tester.click(_input);
      await tester.pumpAndSettle();
      expect(_hasFocus(tester), isTrue);
      // With no active option, Enter changes nothing.
      await _press(tester, _enter);
      expect([form.values['locale'], form.submits], ['en-US', 0]);
      // The first key starts at the selected language.
      await _press(tester, _down);
      expect(_active(tester), ['English']);
      await _press(tester, _down);
      expect(
        [_active(tester), _selected(tester), _hasFocus(tester)],
        [
          ['Deutsch'],
          ['English'],
          true,
        ],
      );
      await _press(tester, _up);
      await _press(tester, _down);
      await _press(tester, _enter);
      expect(
        [_selected(tester), form.values['locale']],
        [
          ['Deutsch'],
          'de-US',
        ],
      );
      await _type(tester, 'fra');
      await _press(tester, _enter);
      expect([form.values['locale'], _query(tester)], ['fr-US', 'fra']);
      await _press(tester, _escape);
      expect([_query(tester), _names(tester).length > 1, form.values['locale']], ['', true, 'fr-US']);
      await _type(tester, 'zzz');
      await _press(tester, _enter);
      expect([_query(tester), form.values['locale'], form.submits], ['zzz', 'fr-US', 0]);
      await _press(tester, _escape);
      await _press(tester, _tab);
      expect(_hasFocus(tester), isFalse);
      await _press(tester, _down);
      expect(_rows, findsNWidgets(_languages.length + _regions.length));
    });

    testWidgets('locale-picker/keyboard: a mouse that went over the list has no effect on Enter', (tester) async {
      final changes = <String>[];
      await tester.pumpMono(
        _picker(
          initialValue: const Locale('en', 'US'),
          onChanged: (locale) => changes.add(locale.languageCode),
          systemLocales: const [],
        ),
        around: _desktop,
      );
      await _tap(tester, _input);
      final mouse = await tester.hover(_option('Deutsch'));
      await mouse.moveBy(const Offset(3, 0));
      await tester.pump();
      expect(_active(tester), ['Deutsch']);
      await mouse.moveTo(tester.getCenter(_input));
      await tester.pumpAndSettle();
      expect(_active(tester), isEmpty);
      await _press(tester, _enter);
      expect((changes.length, _hasFocus(tester)), (0, true));
      // With a query, the first result is the active one again.
      await _type(tester, 'a');
      final [first, second, ...] = _names(tester);
      expect(_active(tester), [first]);
      await mouse.moveTo(tester.getCenter(_option(second)));
      await tester.pump();
      expect(_active(tester), [second]);
      await mouse.moveTo(tester.getCenter(_input));
      await tester.pumpAndSettle();
      expect(_active(tester), [first]);
      // An option from a key stays.
      await _press(tester, _down);
      await mouse.moveTo(tester.getCenter(find.textContaining('languages')));
      await tester.pumpAndSettle();
      expect(_active(tester), [second]);
    });

    testWidgets('locale-picker/keyboard: the list does not move when the mouse goes out of it', (tester) async {
      final changes = <Locale>[];
      await tester.pumpMono(
        _picker(languages: _many, onChanged: changes.add),
        around: _desktop,
      );
      await _type(tester, 'an');
      final list = tester.state<ScrollableState>(
        find.ancestor(of: _rows.first, matching: find.byType(Scrollable)).first,
      );
      final mouse = await tester.hover(_rows.at(1));
      await tester.sendEventToBinding(
        PointerScrollEvent(position: tester.getCenter(_rows.at(1)), scrollDelta: const Offset(0, 150)),
      );
      await tester.pumpAndSettle();
      await mouse.moveBy(const Offset(3, 0));
      await tester.pump();
      final place = list.position.pixels;
      expect([place > 0, _active(tester)], [true, hasLength(1)]);
      await mouse.moveTo(tester.getCenter(_input));
      await tester.pumpAndSettle();
      expect([list.position.pixels, _active(tester)], [place, isEmpty]);
      // The first result is out of view, thus Enter does not select it.
      await tester.showKeyboard(_input);
      await _press(tester, _enter);
      expect(changes, isEmpty);
    });

    testWidgets('locale-picker/own-name: a screen reader hears each active language in its own voice', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: const Locale('fr', 'US'), systemLocales: const []),
        around: _desktop,
      );
      await tester.click(_input);
      await _press(tester, _down);
      await tester.pump(const Duration(seconds: 2));
      await tester.sendKeyEvent(_down);
      await tester.pump();
      expect(
        [for (final message in messagesNow(tester)) (message.string, voicesOf(message).join())],
        [('\u0627\u0644\u0639\u0631\u0628\u064a\u0629, Arabic, ar', '\u0627\u0644\u0639\u0631\u0628\u064a\u0629 ar')],
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('locale-picker/keyboard: a screen reader hears that Enter selected the language', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: const Locale('en', 'US'), systemLocales: const []),
        around: _desktop,
      );
      await tester.click(_input);
      await _press(tester, _down);
      await _press(tester, _down);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      await tester.sendKeyEvent(_enter);
      await tester.pump();
      expect(
        [for (final message in messagesNow(tester)) (message.string, voicesOf(message).join())],
        [('Deutsch, German, de, Selected', 'Deutsch de')],
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));
      // A press tells nothing, because the screen reader is on the option. Enter with no active option also tells nothing.
      final said = listen(tester);
      await _tap(tester, _option('Fran\u00e7ais'));
      await _press(tester, _escape);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(said, isEmpty);
    });

    testWidgets('locale-picker/keyboard: Escape with no query goes to the container', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(context: key.currentContext!, title: 'Settings', builder: (_) => _picker());
      await tester.pumpAndSettle();
      await _type(tester, 'fra');
      await _press(tester, _escape);
      expect([_query(tester), find.text('Settings')], ['', findsOneWidget]);
      await _press(tester, _escape);
      expect(find.text('Settings'), findsNothing);
      await sheet;
    });

    testWidgets('locale-picker/keyboard: the keys of an input method do not change the list', (tester) async {
      final changes = <Locale>[];
      await tester.pumpMono(_picker(onChanged: changes.add), around: _desktop);
      await tester.showKeyboard(_input);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'de',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pumpAndSettle();
      final active = _active(tester);
      for (final key in [_enter, _escape, _down]) {
        await _press(tester, key);
      }
      expect([_query(tester), changes, _active(tester)], ['de', isEmpty, active]);
    });

    testWidgets('locale-picker/role: a text with the name Language, a list, and the selected state', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_picker(initialValue: const Locale('de', 'DE')));
      final entry = tester.getSemantics(_input);
      expect([entry.label, entry.flagsCollection.isTextField], ['Language', true]);
      final row = tester.getSemantics(_option('Deutsch'));
      expect('${row.flagsCollection.isSelected}', contains('True'));
      expect('${tester.getSemantics(_option('English')).flagsCollection.isSelected}', contains('False'));
      final check = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.check);
      expect(find.descendant(of: _option('Deutsch'), matching: check), findsOneWidget);
      expect(check, findsOneWidget);
      expect(find.bySemanticsLabel('Preview of the formats'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('locale-picker/quiet: a screen reader hears the number only after the user types', (tester) async {
      final semantics = tester.ensureSemantics();
      final said = listen(tester);
      await tester.pumpMono(_picker());
      await tester.pump(const Duration(seconds: 3));
      await _tap(tester, _option('Deutsch'));
      await tester.pump(const Duration(seconds: 3));
      expect(said, isEmpty);
      await _type(tester, 'fra');
      await tester.pump(const Duration(seconds: 3));
      expect(said, ['1 language']);
      await _type(tester, '');
      await tester.pump(const Duration(seconds: 3));
      expect(said, ['1 language']);
      semantics.dispose();
    });

    testWidgets('locale-picker/list: 330 px or less, and only the list scrolls to the selected language', (
      tester,
    ) async {
      const many = [
        Locale('en'),
        Locale('de'),
        Locale('fr'),
        Locale('es'),
        Locale('pt'),
        Locale('it'),
        Locale('nl'),
        Locale('pl'),
        Locale('cs'),
        Locale('da'),
        Locale('fi'),
        Locale('sv'),
      ];
      final page = ScrollController();
      addTearDown(page.dispose);
      Widget build(Locale value) => SingleChildScrollView(
        controller: page,
        child: Column(
          children: [
            const SizedBox(height: 700),
            _picker(languages: many, value: value),
          ],
        ),
      );
      await tester.pumpMono(build(const Locale('fi', 'DE')));
      Rect list() => tester.getRect(find.ancestor(of: _rows.first, matching: find.byType(ClipRRect)).first);
      final row = tester.getRect(_option('Suomi'));
      expect([list().height, page.offset], [330, 0]);
      expect([row.top >= list().top, row.bottom <= list().bottom], [true, true]);
      expect(find.text('12 languages'), findsOneWidget);
      // A new value of the app, and the end of a search.
      await tester.pumpMono(build(const Locale('en', 'DE')));
      await tester.pumpAndSettle();
      expect(tester.getRect(_option('English')).top, greaterThan(list().top));
      await tester.pumpMono(build(const Locale('sv', 'DE')));
      await tester.pumpAndSettle();
      expect(tester.getRect(_option('Svenska')).bottom, lessThanOrEqualTo(list().bottom));
      expect(page.offset, 0);
      await tester.pumpMono(_picker(languages: const [Locale('en'), Locale('fr')]));
      expect(list().height, lessThan(330));
    });

    testWidgets('locale-picker/list: the selected language stays in view when the app gives more languages', (
      tester,
    ) async {
      Widget page(List<Locale> languages) =>
          _picker(languages: languages, value: const Locale('sv', 'DE'), systemLocales: const []);
      await tester.pumpMono(page(const [Locale('sv')]));
      expect(_isInView(tester, 'Svenska'), isTrue);
      await tester.pumpMono(page(_many));
      await tester.pumpAndSettle();
      expect((_isInView(tester, 'Svenska'), _isInView(tester, 'English')), (true, false));
      // With a query, the list shows the first results.
      await _type(tester, 'n');
      await tester.pumpMono(page([..._many.reversed]));
      await tester.pumpAndSettle();
      expect(_isInView(tester, _names(tester).first), isTrue);
    });

    testWidgets('locale-picker/layout: two columns from 592 px, else one column with the languages first', (
      tester,
    ) async {
      for (final (width, isWide) in [(592.0, true), (591.0, false)]) {
        await tester.pumpMono(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: _picker()),
          ),
          around: _desktop,
        );
        final languages = tester.getRect(find.byType(FieldBox).first);
        final region = tester.getRect(find.byType(FieldBox).last);
        expect(region.top == languages.top, isWide);
        expect(isWide ? region.left - languages.right : region.top - languages.bottom, isWide ? 32 : greaterThan(300));
      }
    });

    testWidgets('locale-picker/layout: a new width keeps the query and the focus', (tester) async {
      await tester.pumpMono(_picker(), around: _desktop);
      await _type(tester, 'fra');
      await tester.pumpMono(_picker(), around: const Around(density: MonoDensity.pointer));
      await tester.pumpAndSettle();
      expect([_query(tester), _hasFocus(tester)], ['fra', true]);
    });

    testWidgets('locale-picker/density: 14 px and 16 px, and a language is 44 px high or more', (tester) async {
      for (final (around, size) in [(_desktop, 14.0), (const Around(), 16.0)]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(), around: around);
        final name = tester.widget<RichText>(find.text('Deutsch', findRichText: true));
        expect(name.text.style!.fontSize, size);
        expect(tester.getSize(_option('Deutsch')).height, greaterThanOrEqualTo(44));
      }
      // The note goes below the name when there is no space.
      await tester.pumpMono(
        SingleChildScrollView(child: _picker()),
        around: const Around(size: Size(320, 900), textSize: 2),
      );
      final note = tester.getRect(find.text('Language of the system'));
      expect(note.top, greaterThan(tester.getRect(find.text('Fran\u00e7ais', findRichText: true)).bottom));
    });

    testWidgets('locale-picker/direction: the names start at the right', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: const Locale('de', 'DE')),
        around: const Around(direction: TextDirection.rtl),
      );
      final row = tester.getRect(_option('Deutsch'));
      final code = tester.getRect(find.descendant(of: _option('Deutsch'), matching: find.text('de')));
      final check = tester.getRect(find.byWidgetPredicate((w) => w is MonoIcon && w.icon == MonoIcons.check));
      final name = tester.getRect(find.text('German'));
      expect([name.right > row.center.dx, code.center.dx < row.center.dx, check.right < code.left], [true, true, true]);
    });
  });

  group('locale-picker: the field', () {
    testWidgets('locale-picker/moment, locale-picker/no-direct-feedback: only a different language gives select', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final moments = await tester.pumpMono(_picker(), around: _desktop);
      await _type(tester, 'd');
      await _type(tester, '');
      await _press(tester, _down);
      await _press(tester, _enter);
      await _tap(tester, _option('Fran\u00e7ais'));
      expect(moments, isEmpty);
      await _tap(tester, _option('Deutsch'));
      expect([for (final event in moments) (event.moment, event.source)], [(MonoMoment.select, 'locale-picker')]);
      expect(calls, isEmpty);
    });

    testWidgets('locale-picker/disabled: no selection, no value, and the cause', (tester) async {
      final form = TestForm();
      final changes = <Locale>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(enabled: false, disabledReason: 'The texts are in work', onChanged: changes.add),
        ),
      );
      await tester.tap(_option('Deutsch'), warnIfMissed: false);
      await tester.tap(find.byType(FieldBox).last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([changes, form.values, find.text('The texts are in work')], [isEmpty, isEmpty, findsOneWidget]);
      expect(_rows, findsNWidgets(tester.widgetList(_rows).length));
      expect(tester.widget<MonoSelect<String>>(find.byType(MonoSelect<String>)).enabled, isFalse);
    });

    testWidgets('locale-picker/disabled-focus: the picker keeps the focus, and Enter sends nothing', (tester) async {
      final form = TestForm();
      final told = <bool>[];
      Widget page({required bool enabled}) => FormScope(
        registry: form,
        child: _picker(enabled: enabled, onFocusChange: told.add),
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await _type(tester, 'de');
      await tester.pumpMono(page(enabled: false), around: _desktop);
      await tester.pumpAndSettle();
      await _press(tester, _enter);
      expect(
        [_hasFocus(tester), told, form.values, form.submits],
        [
          true,
          [true],
          isEmpty,
          0,
        ],
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await _press(tester, _enter);
      expect(
        [form.values, told],
        [
          {'locale': 'de-DE'},
          [true],
        ],
      );
    });

    testWidgets('locale-picker/field-focus: the languages, the region, and its list are one field', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
              _picker(preview: false, onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
            ],
          ),
          around: around,
        );
        await _tap(tester, _input.at(0));
        await _tap(tester, _input.at(1));
        await _region(tester, 'Ghana');
        await _tap(tester, _input.at(1));
        await _region(tester, 'Egypt');
        expect(told, ['B in', 'B out', 'A in'], reason: '${around.size}');
        await _tap(tester, _input.at(0));
        expect(told, ['B in', 'B out', 'A in', 'A out', 'B in'], reason: '${around.size}');
        await _tap(tester, _input.at(1));
        await _tap(tester, _input.at(0));
        expect(told.skip(5), ['B out', 'A in', 'A out', 'B in'], reason: '${around.size}');
      }
    });

    testWidgets(
      'locale-picker/value: an error of the server shows below the languages, and a new language removes it',
      (tester) async {
        final form = TestForm();
        await tester.pumpMono(FormScope(registry: form, child: _picker()));
        form.serverErrors = {'locale': 'Select a different language'};
        await tester.pumpAndSettle();
        expect(find.text('Select a different language'), findsOneWidget);
        await _tap(tester, _option('Deutsch'));
        expect(find.text('Select a different language'), findsNothing);
      },
    );

    testWidgets('locale-picker/reset: the selected language is in view, and no language is active', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(languages: _many, systemLocales: const [], initialValue: const Locale('en', 'US')),
        ),
        around: _desktop,
      );
      // The user only scrolled the list.
      await tester.drag(_rows.first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(_isInView(tester, 'English'), isFalse);
      form.reset();
      await tester.pumpAndSettle();
      expect(_isInView(tester, 'English'), isTrue);
      // An option from the time before the reset is not active: Enter does not select it again.
      await tester.click(_input);
      for (final key in [_down, _down, _down, _enter]) {
        await _press(tester, key);
      }
      expect((_active(tester).join(), form.values['locale']), ('Fran\u00e7ais', 'fr-US'));
      form.reset();
      await tester.pumpAndSettle();
      expect((_active(tester).length, form.values['locale']), (0, 'en-US'));
      await _press(tester, _enter);
      expect(form.values['locale'], 'en-US');
    });

    testWidgets('locale-picker/reset: the first choices come back, the query goes away, and there is no moment', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <String>[];
      Widget page(Key key, Locale? first) => FormScope(
        registry: form,
        child: _picker(key: key, initialValue: first, onChanged: (locale) => changes.add(locale.toLanguageTag())),
      );
      final moments = await tester.pumpMono(page(const ValueKey(1), const Locale('en', 'US')), around: _desktop);
      Future<void> change() async {
        await _type(tester, 'deu');
        await _press(tester, _enter);
        await _region(tester, 'Ghana');
        expect(form.values, {'locale': 'de-GH'});
        changes.clear();
        moments.clear();
        form.reset();
        await tester.pumpAndSettle();
      }

      await change();
      expect(
        [form.values, _query(tester), _selected(tester)],
        [
          {'locale': 'en-US'},
          '',
          ['English'],
        ],
      );
      expect(
        [changes, moments],
        [
          ['en-US'],
          isEmpty,
        ],
      );
      // With no first value, the languages of the device come back.
      await tester.pumpMono(page(const ValueKey(2), null), around: _desktop);
      await change();
      expect(
        [form.values, changes],
        [
          {'locale': 'fr-DE'},
          ['fr-DE'],
        ],
      );
      // A reset that changes no choice tells nothing.
      await _tap(tester, _option('Deutsch'));
      await _tap(tester, _option('Fran\u00e7ais'));
      changes.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [form.values, changes],
        [
          {'locale': 'fr-DE'},
          isEmpty,
        ],
      );
    });
  });
}

const _languageNames = [
  'English',
  'Deutsch',
  'Fran\u00e7ais',
  '\u0627\u0644\u0639\u0631\u0628\u064a\u0629',
  '\u7b80\u4f53\u4e2d\u6587',
  'Akan',
];
