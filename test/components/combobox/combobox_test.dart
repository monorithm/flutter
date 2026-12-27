import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../base/announcements.dart';
import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

// n/a combobox/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a combobox/early-text: only for the web. The program runs before the user can type.
// n/a combobox/tv: only for a TV.
// n/a combobox/car: only for a car display.
// n/a combobox/watch: only for a watch.
// n/a combobox/xr: only for a headset.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

const _options = [
  MonoComboboxOption(value: 'totes', label: 'Shopping totes', path: 'Bags'),
  MonoComboboxOption(value: 'packs', label: 'Backpacks', path: 'Bags'),
  MonoComboboxOption(value: 'hand', label: 'Handbags', path: 'Clothing > Accessories'),
  MonoComboboxOption(
    value: 'dress',
    label: 'Dresses',
    path: 'Clothing',
    enabled: false,
    disabledReason: 'Approval needed',
  ),
  MonoComboboxOption(value: 'cafe', label: 'Caf\u00e9 tables', path: 'Furniture'),
];

const _cities = [
  MonoComboboxOption(value: 'lima', label: 'Lima'),
  MonoComboboxOption(value: 'lisbon', label: 'Lisbon'),
  MonoComboboxOption(value: 'oslo', label: 'Oslo'),
];

MonoCombobox<String> _combobox({
  Key? key,
  String label = 'Category',
  List<MonoComboboxOption<String>> options = _options,
  List<MonoComboboxGroup<String>>? suggestions,
  MonoComboboxSearch<String>? onSearch,
  String? value,
  String? initialValue,
  ValueChanged<String?>? onChanged,
  bool enabled = true,
  bool isRequired = false,
  String? help,
  String? error,
  String? disabledReason,
  String? name,
  Iterable<String> autofillHints = const [],
  ValueChanged<bool>? onFocusChange,
}) => MonoCombobox(
  key: key,
  label: label,
  options: options,
  suggestions: suggestions,
  onSearch: onSearch,
  placeholder: 'Search',
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  enabled: enabled,
  isRequired: isRequired,
  help: help,
  error: error,
  disabledReason: disabledReason,
  name: name,
  autofillHints: autofillHints,
  onFocusChange: onFocusChange,
);

final Finder _box = find.byType(SearchBox).first;
final Finder _input = find.byType(EditableText);
final Finder _rows = find.byType(OptionRow);

Finder _button(String name) => find.byWidgetPredicate((widget) => widget is SearchBoxButton && widget.name == name);
final Finder _clear = _button('Clear');
final Finder _toggle = _button('Show the options');

/// The server of the tests. Each question waits for its answer.
class _Server {
  final Map<String, Completer<List<MonoComboboxOption<String>>>> asks = {};
  final List<String> cancelled = [];

  Future<List<MonoComboboxOption<String>>> search(String query, Future<void> cancel) {
    unawaited(cancel.then((_) => cancelled.add(query)));
    return (asks[query] = Completer()).future;
  }
}

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => const MonoCombobox<String>(label: _long, options: _options, placeholder: _long, help: _long),
    'value': (_) => const MonoCombobox(
      label: 'Category',
      options: [MonoComboboxOption(value: 1, label: _long, path: _long)],
      initialValue: 1,
      optional: true,
    ),
    'error': (_) => _combobox(error: _long),
    'disabled': (_) => _combobox(initialValue: 'totes', enabled: false, disabledReason: _long),
  };
  sizeTests('combobox', samples);
  targetTests('combobox', samples);
  contrastTests('combobox', {...samples}..remove('disabled'));

  BoxDecoration box(WidgetTester tester) =>
      tester.widget<SmoothBox>(find.descendant(of: _box, matching: find.byType(SmoothBox)).first).decoration;
  Color line(WidgetTester tester) => (box(tester).border! as Border).top.color;
  String text(WidgetTester tester) => tester.widget<EditableText>(_input.last).controller.text;
  List<OptionRow> rows(WidgetTester tester) => tester.widgetList<OptionRow>(_rows).toList();
  String nameOf(OptionRow row) => row.label.string.split(',').first;
  List<String> names(WidgetTester tester) => rows(tester).map(nameOf).toList();
  String? active(WidgetTester tester) => rows(tester).where((row) => row.isActive).map(nameOf).firstOrNull;
  Finder option(String name) => find.byWidgetPredicate((widget) => widget is OptionRow && nameOf(widget) == name);
  bool focused(WidgetTester tester) => tester.widget<EditableText>(_input.last).focusNode.hasPrimaryFocus;
  String message(WidgetTester tester) => tester
      .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
      .firstWhere((semantics) => semantics.properties.liveRegion ?? false)
      .properties
      .label!;

  Future<void> open(WidgetTester tester) async {
    await tester.tap(_box);
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String query) async {
    await tester.enterText(_input.last, query);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  const enter = LogicalKeyboardKey.enter;
  const escape = LogicalKeyboardKey.escape;
  const down = LogicalKeyboardKey.arrowDown;

  group('combobox: the field', () {
    testWidgets('combobox/role: a text field with a name, a value, and the open state, and a list of options', (
      tester,
    ) async {
      await tester.pumpMono(_combobox(initialValue: 'packs'), around: _desktop);
      var node = tester.semanticsOf(_input);
      expect([node.label, node.value], ['Category', 'Backpacks']);
      expect([node.flagsCollection.isTextField, node.flagsCollection.isExpanded], [true, Tristate.isFalse]);
      await open(tester);
      node = tester.semanticsOf(_input);
      expect(node.flagsCollection.isExpanded, Tristate.isTrue);
      final packs = tester.semanticsOf(option('Backpacks'));
      expect([packs.label, packs.flagsCollection.isSelected], ['Backpacks, Bags', Tristate.isTrue]);
      expect(tester.semanticsOf(option('Handbags')).flagsCollection.isSelected, Tristate.isFalse);
    });

    testWidgets('combobox/field: the look of a text field, the search icon, and the two buttons', (tester) async {
      await tester.pumpMono(_combobox(initialValue: 'packs'), around: _desktop);
      final mono = tester.monoAt(_box);
      expect(box(tester).color, mono.color.surface);
      expect(box(tester).borderRadius, BorderRadius.circular(mono.radius.md));
      expect([line(tester), tester.getSize(_box).height], [mono.color.fieldLine, mono.size.controlMd]);
      expect(tester.getTopLeft(_box).dy - tester.getBottomLeft(find.text('Category')).dy, closeTo(6, 0.5));
      final icons = tester.widgetList<MonoIcon>(find.descendant(of: _box, matching: find.byType(MonoIcon)));
      expect(icons.map((icon) => icon.icon), [MonoIcons.search, MonoIcons.close, MonoIcons.chevron]);
      final rect = tester.getRect(_box);
      expect(tester.getRect(find.byType(MonoIcon).first).left - rect.left, 11);
      expect(tester.getRect(_clear).left, greaterThan(rect.center.dx));
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_combobox(), around: _desktop);
      expect(_clear, findsNothing);
    });

    testWidgets('combobox/value: the name shows at rest, and it comes back after a text with no selection', (
      tester,
    ) async {
      final changes = <String?>[];
      Widget page({List<MonoComboboxOption<String>> options = _options}) =>
          _combobox(initialValue: 'packs', options: options, onChanged: changes.add);
      await tester.pumpMono(page(), around: _desktop);
      expect(text(tester), 'Backpacks');
      await open(tester);
      await write(tester, 'caf');
      await press(tester, escape);
      expect([text(tester), changes], ['Backpacks', isEmpty]);
      await write(tester, 'caf');
      await tester.tap(find.text('Category'));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect([text(tester), changes], ['Backpacks', isEmpty]);
      await tester.pumpMono(
        page(
          options: const [MonoComboboxOption(value: 'packs', label: 'Rucksacks')],
        ),
        around: _desktop,
      );
      expect(text(tester), 'Rucksacks');
      await write(tester, '');
      expect(changes, [null]);
      await press(tester, escape);
      expect(text(tester), '');
    });

    testWidgets('combobox/value: a value with no option stays, and the field shows it', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(
        _combobox(value: 'old', onChanged: changes.add),
        around: _desktop,
      );
      expect(text(tester), 'old');
      await open(tester);
      await press(tester, escape);
      expect([text(tester), changes], ['old', isEmpty]);
    });

    testWidgets('combobox/value: a new name from the app replaces the name in the answer of the server', (
      tester,
    ) async {
      Widget page(String name) => _combobox(
        options: [MonoComboboxOption(value: 'lisbon', label: name)],
        onSearch: (_, _) async => _cities,
      );
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(page('Lisbon'), around: around);
        await open(tester);
        await write(tester, 'lis');
        await tester.tap(option('Lisbon'));
        await tester.pumpAndSettle();
        await tester.pumpMono(page('Lisboa'), around: around);
        expect(
          find.descendant(of: _box, matching: find.text('Lisboa')),
          findsOneWidget,
          reason: '$around',
        );
      }
    });

    testWidgets('combobox: the clear button removes the value, keeps the focus, and does not open the list', (
      tester,
    ) async {
      final changes = <String?>[];
      await tester.pumpMono(
        Column(
          children: [
            const MonoTextField(label: 'Next'),
            _combobox(initialValue: 'packs', onChanged: changes.add),
          ],
        ),
        around: _desktop,
      );
      await tester.click(_clear);
      await tester.pumpAndSettle();
      expect(
        [text(tester), changes, focused(tester)],
        [
          '',
          [null],
          true,
        ],
      );
      expect(_rows, findsNothing);
      await tester.tab();
      expect(tester.widget<EditableText>(_input.first).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('combobox/density: the text, the options, and the buttons have the sizes of the density', (
      tester,
    ) async {
      for (final (around, size, height, plain, target) in [
        (_desktop, 14.0, 44.0, 36.0, 32.0),
        (const Around(size: Windows.tablet), 16.0, 44.0, 44.0, 44.0),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          _combobox(
            options: [
              ..._options,
              const MonoComboboxOption(value: 'x', label: 'Xylophones'),
            ],
          ),
          around: around,
        );
        await open(tester);
        await write(tester, 'x');
        expect(tester.widget<EditableText>(_input).style.fontSize, size);
        expect(tester.getSize(option('Xylophones')).height, plain);
        await write(tester, 'backpacks');
        expect(tester.getSize(option('Backpacks')).height, greaterThanOrEqualTo(height));
        final side = tester.semanticsOf(_toggle).rect.size;
        expect(side.shortestSide, greaterThanOrEqualTo(tester.monoAt(_box).size.targetMin));
        expect(target, greaterThanOrEqualTo(tester.monoAt(_box).size.targetMin));
      }
    });

    testWidgets('combobox/density: a long name wraps in the field and in the list', (tester) async {
      await tester.pumpMono(
        SizedBox(
          width: 300,
          child: _combobox(
            options: const [
              MonoComboboxOption(value: 'a', label: _long, path: _long, enabled: false, disabledReason: _long),
            ],
            initialValue: 'a',
          ),
        ),
        around: _desktop.copyWith(textSize: 2),
      );
      final entry = tester.state<EditableTextState>(_input).renderEditable;
      expect(entry.size.height, greaterThan(tester.monoAt(_box).size.controlMd));
      expect(tester.getSize(_box).height, greaterThanOrEqualTo(entry.size.height));
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_rows).height, greaterThan(200));
    });

    testWidgets('combobox/density: at 200 %, the placeholder of the search has all its lines', (tester) async {
      for (final size in [Windows.phone, Windows.tablet]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const SizedBox(
            width: 340,
            child: MonoCombobox<String>(label: 'Category', placeholder: 'Search the categories', options: _options),
          ),
          around: Around(size: size, textSize: 2),
        );
        await open(tester);
        final example = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text('Search the categories').last, matching: find.byType(RichText)),
        );
        final lines = example.getMaxIntrinsicHeight(example.size.width);
        expect([example.size.height, lines > 80], [lines, true], reason: '$size');
        expect(tester.getSize(find.byType(SearchBox).last).height, greaterThanOrEqualTo(lines));
      }
    });

    testWidgets(
      'combobox/density, combobox/no-result: in a small window with a large text, a long query and its message '
      'scroll',
      (tester) async {
        const query =
            'A sentence that the user copied from a message, with much more text than the name of a category has';
        for (final around in [
          const Around(size: Windows.narrow, textSize: 2),
          const Around(size: Windows.narrow, textSize: 2, keyboard: 260),
          const Around(size: Windows.narrow, textSize: 2, direction: TextDirection.rtl, keyboard: 260),
          const Around(size: Windows.landscape, textSize: 2, keyboard: 210),
          const Around(size: Windows.landscape, keyboard: 210),
        ]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(_combobox(), around: around);
          await open(tester);
          await write(tester, query);
          expect(tester.takeException(), isNull, reason: '$around');
          final free = around.size.height - around.keyboard;
          expect(tester.getRect(find.byType(SearchBar)).bottom, lessThanOrEqualTo(free / 2), reason: '$around');
          final message = find.textContaining('No option matches');
          await tester.drag(
            find.ancestor(of: message, matching: find.byType(Scrollable)).first,
            const Offset(0, -2000),
          );
          await tester.pumpAndSettle();
          expect(tester.getRect(message).bottom, lessThanOrEqualTo(free), reason: '$around');
        }
      },
    );

    testWidgets('combobox/direction: in a right-to-left layout, the icon is at the right', (tester) async {
      await tester.pumpMono(
        _combobox(initialValue: 'packs'),
        around: _desktop.copyWith(direction: TextDirection.rtl),
      );
      final rect = tester.getRect(_box);
      expect(rect.right - tester.getRect(find.byType(MonoIcon).first).right, 11);
      expect(tester.getRect(_toggle).left - rect.left, lessThan(10));
      await open(tester);
      final check = find.descendant(of: option('Backpacks'), matching: find.byType(MonoIcon));
      expect(tester.getRect(check).left - tester.getRect(option('Backpacks')).left, lessThan(20));
    });

    testWidgets('combobox/direction: in a right-to-left layout, a calling code keeps its sign before the number', (
      tester,
    ) async {
      await tester.pumpMono(
        const MonoCombobox<String>(
          label: 'Country',
          options: [MonoComboboxOption(value: 'gb', label: 'United Kingdom', detail: '+44')],
        ),
        around: const Around(direction: TextDirection.rtl),
      );
      await open(tester);
      final code = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('+44'), matching: find.byType(RichText)),
      );
      double left(int at) => code.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1)).single.left;
      expect(left(0), lessThan(left(1)));
    });

    testWidgets('combobox/language: a name has its language, and a query has the language of the page', (tester) async {
      const arabic = '\u0627\u0644\u0639\u0631\u0628\u064a\u0629';
      await tester.pumpMono(
        _combobox(
          options: const [
            MonoComboboxOption(value: 'en', label: 'English'),
            MonoComboboxOption(value: 'ar', label: arabic, locale: Locale('ar')),
          ],
          initialValue: 'ar',
        ),
        around: _desktop,
      );
      EditableText entry() => tester.widget(_input);
      expect([entry().locale, entry().textDirection], [const Locale('ar'), TextDirection.rtl]);
      // A screen reader reads the name with the voice of its language, and the label with the voice of the page.
      final field = tester.semanticsOf(_input);
      expect([field.value, field.locale], [arabic, const Locale('ar')]);
      expect(field.label, 'Category');
      expect((field.attributedLabel.attributes.single as LocaleStringAttribute).locale, const Locale('en'));
      // The box keeps the layout of the page.
      expect(tester.getRect(find.byType(MonoIcon).first).left - tester.getRect(_box).left, 11);
      await open(tester);
      final voice = tester.semanticsOf(option(arabic)).attributedLabel.attributes.single as LocaleStringAttribute;
      expect(voice.locale, const Locale('ar'));
      // The focus stays in the text, thus a screen reader hears the active option as a message.
      await tester.pump(const Duration(seconds: 2));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(messagesNow(tester).expand(voicesOf), ['$arabic ar']);
      await tester.pumpAndSettle();
      await write(tester, 'eng');
      expect([entry().locale, entry().textDirection], [null, TextDirection.ltr]);
    });

    testWidgets('combobox/disabled: the list does not open, and the help text tells the cause', (tester) async {
      await tester.pumpMono(
        _combobox(enabled: false, disabledReason: 'An order uses it', error: 'Wrong', initialValue: 'packs'),
        around: _desktop,
      );
      expect([find.text('An order uses it'), find.text('Wrong')], [findsOneWidget, findsNothing]);
      expect(box(tester).color, tester.monoAt(_box).color.bg);
      expect(_clear, findsNothing);
      await open(tester);
      await tester.click(_toggle);
      await tester.pumpAndSettle();
      expect(_rows, findsNothing);
      expect(tester.semanticsOf(_input).flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('combobox/disabled-focus: the field keeps the focus, closes its list, and sends nothing', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <String?>[];
      final told = <bool>[];
      Widget page({required bool enabled}) => FormScope(
        registry: form,
        child: _combobox(
          initialValue: 'packs',
          name: 'category',
          enabled: enabled,
          onChanged: changes.add,
          onFocusChange: told.add,
        ),
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await open(tester);
      await tester.pumpMono(page(enabled: false), around: _desktop);
      expect(
        [_rows, focused(tester), told],
        [
          findsNothing,
          true,
          [true],
        ],
      );
      await press(tester, escape);
      await press(tester, down);
      await press(tester, enter);
      expect([changes, _rows, form.submits], [isEmpty, findsNothing, 0]);
      expect(form.values, isEmpty);
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await write(tester, 'caf');
      expect(active(tester), 'Caf\u00e9 tables');
    });

    testWidgets('combobox/error: the error replaces the help text, and the line has the danger color', (tester) async {
      await tester.pumpMono(
        _combobox(help: 'Try bag', error: 'Select a category'),
        around: _desktop,
      );
      expect([find.text('Try bag'), find.text('Select a category')], [findsNothing, findsOneWidget]);
      expect(line(tester), tester.monoAt(_box).color.danger);
      final node = tester.semanticsOf(_input);
      expect(node.hint, contains('Select a category'));
      expect(node.validationResult, SemanticsValidationResult.invalid);
    });

    testWidgets('combobox/required: a screen reader tells it, and the platform examines nothing', (tester) async {
      await tester.pumpMono(_combobox(isRequired: true), around: _desktop);
      expect(tester.semanticsOf(_input).flagsCollection.isRequired, Tristate.isTrue);
      expect(find.byType(SearchBox), findsOneWidget);
    });

    testWidgets('combobox/field: a screen reader hears the word optional with the label', (tester) async {
      for (final around in [const Around(), _desktop]) {
        for (final (optionalLabel, name) in [
          (null, 'Category (optional)'),
          ('(if you want)', 'Category (if you want)'),
        ]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(
            MonoCombobox(label: 'Category', options: _options, optional: true, optionalLabel: optionalLabel),
            around: around,
          );
          expect(tester.spoken().first, startsWith(name), reason: '$around');
        }
      }
    });

    testWidgets('combobox/focus: with autofocus, the field has the focus at the start, and the list stays closed', (
      tester,
    ) async {
      Widget page() => const MonoCombobox(label: 'Category', options: _options, autofocus: true);
      await tester.pumpMono(page(), around: _desktop);
      expect(focused(tester), isTrue);
      expect(_rows, findsNothing);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page());
      expect(tester.spoken().first, startsWith('Category'));
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<SearchBox>(), isNotNull);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(_input, findsNothing);
      // The user leaves the field and opens a foldable phone: the keyboard does not open by itself.
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await tester.pumpMono(page(), around: const Around(size: Windows.tablet));
      expect(_input, findsOneWidget);
      expect(focused(tester), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });
  });

  group('combobox: the search', () {
    testWidgets('combobox/match: the sequence of the results, with no accents and with each word', (tester) async {
      const countries = [
        MonoComboboxOption(value: 'io', label: 'British Indian Ocean Territory'),
        MonoComboboxOption(value: 'in', label: 'India'),
        MonoComboboxOption(value: 'gb', label: 'United Kingdom', keywords: ['UK']),
        MonoComboboxOption(value: 'ua', label: 'Ukraine'),
        MonoComboboxOption(value: 'pl', label: '\u0141\u00f3d\u017a', path: 'Cities'),
      ];
      await tester.pumpMono(_combobox(options: countries), around: _desktop);
      await open(tester);
      for (final (query, result) in [
        ('india', ['India', 'British Indian Ocean Territory']),
        ('uk', ['United Kingdom', 'Ukraine']),
        ('lodz', ['\u0141\u00f3d\u017a']),
        ('cities lo', ['\u0141\u00f3d\u017a']),
        ('ocean british', ['British Indian Ocean Territory']),
      ]) {
        await write(tester, query);
        expect(names(tester), result, reason: query);
        expect(active(tester), result.first);
      }
    });

    testWidgets('combobox/enter: a query with no letter and no digit makes no option active', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_combobox(onChanged: changes.add), around: _desktop);
      await open(tester);
      final all = names(tester);
      await write(tester, "'");
      expect([names(tester), active(tester)], [all, null]);
      await press(tester, LogicalKeyboardKey.enter);
      expect([changes, focused(tester)], [isEmpty, true]);
      await write(tester, "'p");
      expect(active(tester), names(tester).first);
    });

    testWidgets('combobox/match-sign: the part that matches is bold and strong', (tester) async {
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      await write(tester, 'bag');
      final mono = tester.monoAt(_box);
      final name = tester.widget<Text>(find.descendant(of: option('Handbags'), matching: find.byType(Text)).first);
      final parts = (name.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(parts.map((part) => part.text), ['Hand', 'bag', 's']);
      expect(parts[1].style!.fontWeight, mono.fontWeight.bold);
      expect(parts[1].style!.color, mono.color.fgStrong);
      expect([parts[0].style, parts[2].style], [null, null]);
    });

    testWidgets('combobox/path: the path is below the name, and it is the help text of the value', (tester) async {
      await tester.pumpMono(_combobox(help: 'Try bag'), around: _desktop);
      await open(tester);
      final mono = tester.monoAt(_box);
      Text path(String name, String path) =>
          tester.widget(find.descendant(of: option(name), matching: find.text(path)));
      expect(path('Handbags', 'Clothing > Accessories').style!.color, mono.color.fgMuted);
      expect(path('Handbags', 'Clothing > Accessories').style!.fontSize, 12);
      await write(tester, 'hand');
      expect(path('Handbags', 'Clothing > Accessories').style!.color, mono.color.fg2);
      await press(tester, enter);
      expect([find.text('Clothing > Accessories'), find.text('Try bag')], [findsOneWidget, findsNothing]);
    });

    testWidgets('combobox/role: the button tells that the list is open, and the name of a group is a heading', (
      tester,
    ) async {
      await tester.pumpMono(
        const MonoCombobox<int>(
          label: 'Category',
          options: [MonoComboboxOption(value: 1, label: 'Backpacks')],
          suggestions: [
            MonoComboboxGroup(
              label: 'Recent',
              options: [MonoComboboxOption(value: 1, label: 'Backpacks')],
            ),
          ],
        ),
        around: _desktop,
      );
      expect(tester.semanticsOf(_toggle), isSemantics(hasExpandedState: true, isExpanded: false, value: 'Closed'));
      await tester.click(_toggle);
      await tester.pumpAndSettle();
      expect(tester.semanticsOf(_toggle), isSemantics(hasExpandedState: true, isExpanded: true, value: 'Open'));
      expect(tester.semanticsOf(find.text('Recent')).headingLevel, 3);
    });

    testWidgets('combobox/empty-query: the suggestions in groups, or all options, or the text that tells to type', (
      tester,
    ) async {
      await tester.pumpMono(
        _combobox(
          suggestions: const [
            MonoComboboxGroup(
              label: 'Recent',
              options: [MonoComboboxOption(value: 'packs', label: 'Backpacks')],
            ),
            MonoComboboxGroup(
              label: 'Popular',
              options: [MonoComboboxOption(value: 'packs', label: 'Backpacks')],
            ),
          ],
        ),
        around: _desktop,
      );
      await open(tester);
      expect(names(tester), ['Backpacks', 'Backpacks']);
      expect([find.text('Recent'), find.text('2 results')], [findsOneWidget, findsNothing]);
      await press(tester, down);
      expect(rows(tester).map((row) => row.isActive), [true, false]);
      await write(tester, 'caf');
      expect([find.text('Recent'), find.text('1 result')], [findsNothing, findsOneWidget]);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      expect([names(tester).length, find.text('5 results')], [5, findsOneWidget]);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        _combobox(options: const [], onSearch: _Server().search),
        around: _desktop,
      );
      await open(tester);
      expect(find.text('Type to search.'), findsOneWidget);
    });

    testWidgets(
      'combobox/empty-query, combobox/list-error: after a failed search, an empty text shows the options again',
      (tester) async {
        await tester.pumpMono(
          _combobox(options: _cities, onSearch: (_, _) async => throw Exception('No connection')),
          around: _desktop,
        );
        await open(tester);
        expect(names(tester), ['Lima', 'Lisbon', 'Oslo']);
        await tester.enterText(_input, 'li');
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect([find.text('Cannot load the options.'), _rows], [findsOneWidget, findsNothing]);
        await write(tester, '');
        expect(find.text('Cannot load the options.'), findsNothing);
        expect(names(tester), ['Lima', 'Lisbon', 'Oslo']);
      },
    );

    testWidgets('combobox/no-result: before the answer of the server, the list does not tell a number of results', (
      tester,
    ) async {
      final server = _Server();
      await tester.pumpMono(
        _combobox(options: const [], onSearch: server.search),
        around: _desktop,
      );
      await open(tester);
      await tester.enterText(_input, 'x');
      await tester.pump(const Duration(milliseconds: 100));
      expect([find.text('No results'), find.text('Type to search.')], [findsNothing, findsOneWidget]);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 310));
      expect(
        [find.text('Searching'), find.text('No results'), find.text('Type to search.')],
        [findsOneWidget, findsNothing, findsNothing],
      );
      server.asks['x']!.complete(const []);
      await tester.pumpAndSettle();
      // The last answer stays until the next one.
      await tester.enterText(_input, 'xy');
      await tester.pump(const Duration(milliseconds: 100));
      expect([find.textContaining('\u201cx\u201d'), find.text('No results')], [findsOneWidget, findsNothing]);
      await tester.pump(const Duration(milliseconds: 200));
      server.asks['xy']!.complete(const []);
      await tester.pumpAndSettle();
      expect(find.textContaining('\u201cxy\u201d'), findsOneWidget);
    });

    testWidgets(
      'combobox/loading: after a failed search, the last results stay during the next one, and the row of the '
      'activity stays while the user types',
      (tester) async {
        final server = _Server();
        await tester.pumpMono(
          _combobox(options: const [], onSearch: server.search),
          around: _desktop,
        );
        await open(tester);
        Future<void> ask(String query) async {
          await tester.enterText(_input, query);
          await tester.pump(const Duration(milliseconds: 210));
        }

        await ask('l');
        server.asks['l']!.complete(_cities.sublist(0, 2));
        await tester.pumpAndSettle();
        await ask('li');
        server.asks['li']!.completeError(Exception('No connection'));
        await tester.pumpAndSettle();
        expect([find.text('Cannot load the options.'), _rows], [findsOneWidget, findsNothing]);
        await ask('lis');
        expect(
          [names(tester), find.text('Cannot load the options.')],
          [
            ['Lima', 'Lisbon'],
            findsNothing,
          ],
        );
        await tester.pump(const Duration(milliseconds: 310));
        expect(find.text('Searching'), findsOneWidget);
        await tester.enterText(_input, 'lisb');
        await tester.pump(const Duration(milliseconds: 10));
        expect(find.text('Searching'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 210));
        server.asks['lisb']!.complete(_cities.sublist(1, 2));
        await tester.pumpAndSettle();
        expect(
          [names(tester), find.text('Searching')],
          [
            ['Lisbon'],
            findsNothing,
          ],
        );
      },
    );

    testWidgets('combobox/loading: 200 ms after the last key, a row after 300 ms, and the last results stay', (
      tester,
    ) async {
      final server = _Server();
      final changes = <String?>[];
      await tester.pumpMono(
        _combobox(options: const [], onSearch: server.search, onChanged: changes.add),
        around: _desktop,
      );
      await open(tester);
      await tester.enterText(_input, 'l');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.enterText(_input, 'li');
      await tester.pump(const Duration(milliseconds: 190));
      expect(server.asks, isEmpty);
      await tester.pump(const Duration(milliseconds: 20));
      expect(server.asks.keys, ['li']);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(Spinner), findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      expect([find.byType(Spinner), find.text('Searching')], [findsOneWidget, findsOneWidget]);
      server.asks['li']!.complete(_cities.sublist(0, 2));
      await tester.pump();
      await tester.pump();
      expect(
        [find.byType(Spinner), names(tester), active(tester)],
        [
          findsNothing,
          ['Lima', 'Lisbon'],
          'Lima',
        ],
      );
      await tester.enterText(_input, 'lis');
      await tester.pump(const Duration(milliseconds: 250));
      expect(names(tester), ['Lima', 'Lisbon']);
      await tester.sendKeyEvent(enter);
      await tester.pump();
      expect(
        [changes, names(tester)],
        [
          isEmpty,
          ['Lima', 'Lisbon'],
        ],
      );
      server.asks['lis']!.complete(_cities.sublist(1, 2));
      await tester.pumpAndSettle();
      await press(tester, enter);
      expect(
        [changes, text(tester)],
        [
          ['lisbon'],
          'Lisbon',
        ],
      );
      expect(server.cancelled, isEmpty);
    });

    testWidgets('combobox/loading: the next key cancels the question', (tester) async {
      final server = _Server();
      await tester.pumpMono(
        _combobox(options: const [], onSearch: server.search),
        around: _desktop,
      );
      await open(tester);
      await tester.enterText(_input, 'l');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(_input, 'li');
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        [server.asks.keys.toList(), server.cancelled],
        [
          ['l', 'li'],
          ['l'],
        ],
      );
      await tester.sendKeyEvent(escape);
      await tester.pumpAndSettle();
      expect(server.cancelled, ['l', 'li']);
    });

    testWidgets('combobox/value: the name of an answer of the server stays after the close', (tester) async {
      final server = _Server();
      await tester.pumpMono(
        _combobox(options: const [], onSearch: server.search),
        around: _desktop,
      );
      await open(tester);
      await tester.enterText(_input, 'os');
      await tester.pump(const Duration(milliseconds: 250));
      server.asks['os']!.complete(_cities.sublist(2));
      await tester.pumpAndSettle();
      await press(tester, enter);
      await open(tester);
      await press(tester, escape);
      expect(text(tester), 'Oslo');
    });

    testWidgets('combobox/no-result: the list repeats the query', (tester) async {
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      await write(tester, 'zebra');
      expect(find.textContaining('zebra'), findsWidgets);
      expect([_rows, find.text('No results')], [findsNothing, findsNothing]);
    });

    testWidgets('combobox/list-error: the list tells it, and the button or Enter tries again', (tester) async {
      final server = _Server();
      await tester.pumpMono(
        _combobox(options: const [], onSearch: server.search),
        around: _desktop,
      );
      await open(tester);
      Future<void> fail() async {
        server.asks.remove('li')!.completeError(Exception('No connection'));
        await tester.pumpAndSettle();
        expect(find.text('Cannot load the options.'), findsOneWidget);
        expect([text(tester), focused(tester)], ['li', true]);
      }

      await tester.enterText(_input, 'li');
      await tester.pump(const Duration(milliseconds: 250));
      await fail();
      await tester.sendKeyEvent(enter);
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      await fail();
      await tester.click(find.text('Try again'));
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      server.asks['li']!.complete(_cities.sublist(0, 2));
      await tester.pumpAndSettle();
      expect(
        [names(tester), focused(tester)],
        [
          ['Lima', 'Lisbon'],
          true,
        ],
      );
    });

    testWidgets('combobox/locked: the arrows reach the option, and nothing selects it', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_combobox(onChanged: changes.add), around: _desktop);
      await open(tester);
      await write(tester, 'dres');
      expect(active(tester), 'Dresses');
      final icons = tester.widgetList<MonoIcon>(
        find.descendant(of: option('Dresses'), matching: find.byType(MonoIcon)),
      );
      expect(icons.map((icon) => icon.icon), [MonoIcons.lock]);
      await press(tester, enter);
      await tester.click(option('Dresses'));
      await tester.pumpAndSettle();
      expect([changes, find.text('Approval needed'), text(tester)], [isEmpty, findsOneWidget, 'dres']);
      final node = tester.semanticsOf(option('Dresses'));
      expect([node.hint, node.flagsCollection.isEnabled], ['Approval needed', Tristate.isFalse]);
    });

    testWidgets('combobox/field: the box makes space for a placeholder with two lines', (tester) async {
      await tester.pumpMono(
        const MonoCombobox<String>(label: 'Category', placeholder: 'Search for a category', options: []),
        around: const Around(size: Size(320, 700), textSize: 2, density: MonoDensity.pointer),
      );
      final box = tester.getRect(find.byType(SearchBox));
      final text = tester.getRect(find.text('Search for a category'));
      expect([text.height > 60, box.top <= text.top, box.bottom >= text.bottom], [true, true, true]);
    });

    testWidgets('combobox/count: a screen reader gets the number of results after the user stops', (tester) async {
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      final before = message(tester);
      await tester.enterText(_input, 'b');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(_input, 'ba');
      await tester.pump(const Duration(milliseconds: 100));
      expect(message(tester), before);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(message(tester), contains('results'));
      await press(tester, down);
      // Each message stays for one second.
      final told = <String>[];
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        told.add(message(tester));
      }
      expect(told, contains(startsWith(active(tester)!)));
    });

    testWidgets('combobox/count: an app that builds the page all the time does not stop the message', (tester) async {
      final builds = ValueNotifier(0);
      addTearDown(builds.dispose);
      await tester.pumpMono(
        ListenableBuilder(listenable: builds, builder: (_, _) => _combobox()),
        around: _desktop,
      );
      await open(tester);
      await tester.enterText(_input, 'ba');
      final told = <String>{};
      for (var i = 0; i < 30; i++) {
        builds.value++;
        await tester.pump(const Duration(milliseconds: 50));
        told.add(message(tester));
      }
      expect(told, contains('${rows(tester).length} results'));
    });

    testWidgets('combobox/loading: the app gives a server or takes it away while the list is open', (tester) async {
      final server = _Server();
      final search = ValueNotifier<MonoComboboxSearch<String>?>(null);
      addTearDown(search.dispose);
      final changes = <String?>[];
      await tester.pumpMono(
        ListenableBuilder(
          listenable: search,
          builder: (_, _) => _combobox(options: _cities, onSearch: search.value, onChanged: changes.add),
        ),
        around: _desktop,
      );
      await open(tester);
      await write(tester, 'li');
      expect(names(tester), ['Lima', 'Lisbon']);
      search.value = server.search;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 210));
      expect(server.asks.keys, ['li']);
      server.asks['li']!.complete(const [MonoComboboxOption(value: 'lille', label: 'Lille')]);
      await tester.pumpAndSettle();
      expect(names(tester), ['Lille']);
      expect(active(tester), 'Lille');
      // The question for the next text waits, and the row for the activity shows.
      await tester.enterText(_input, 'lis');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.pump(const Duration(milliseconds: 310));
      expect(find.byType(Spinner), findsOneWidget);
      search.value = null;
      await tester.pumpAndSettle();
      expect(server.cancelled, contains('lis'));
      expect(find.byType(Spinner), findsNothing);
      expect(names(tester), ['Lisbon']);
      expect(active(tester), 'Lisbon');
      // An old answer changes nothing.
      server.asks['lis']!.complete(const []);
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.enter);
      expect(changes, ['lisbon']);
      // The problem of a server goes away with it.
      search.value = server.search;
      await tester.pump();
      await open(tester);
      await tester.enterText(_input, 'os');
      await tester.pump(const Duration(milliseconds: 210));
      server.asks['os']!.completeError(Exception('No connection'));
      await tester.pumpAndSettle();
      expect(rows(tester), isEmpty);
      search.value = null;
      await tester.pumpAndSettle();
      expect(names(tester), ['Oslo']);
      expect(find.text('Try again'), findsNothing);
    });
  });

  group('combobox: the keyboard', () {
    testWidgets('combobox/keyboard: on macOS, Tab goes out of the open list, also when an input method sends it', (
      tester,
    ) async {
      await tester.pumpMono(
        Column(
          children: [
            const MonoTextField(label: 'Before'),
            _combobox(),
            const MonoTextField(label: 'Next'),
          ],
        ),
        around: _desktop,
      );
      for (final byCommand in [false, true]) {
        for (final (back, place) in [(false, 'Next'), (true, 'Before')]) {
          focusIn(tester, _input.at(1));
          await tester.pump();
          await press(tester, down);
          expect(_rows, findsWidgets);
          await tester.step(back: back, byCommand: byCommand);
          expect([_rows, focusedName], [findsNothing, place], reason: 'With no key: $byCommand');
        }
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('combobox/keyboard: the arrows open the list and move, and the focus stays in the input', (
      tester,
    ) async {
      final changes = <String?>[];
      await tester.pumpMono(
        Column(
          children: [
            _combobox(onChanged: changes.add),
            const MonoTextField(label: 'Next'),
          ],
        ),
        around: _desktop,
      );
      await tester.tab();
      expect(_rows, findsNothing);
      await press(tester, down);
      expect(
        (active(tester), tester.widget<EditableText>(_input.first).focusNode.hasPrimaryFocus),
        ('Shopping totes', true),
      );
      await press(tester, down);
      expect(active(tester), 'Backpacks');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(active(tester), 'Shopping totes');
      await tester.tab();
      await tester.pumpAndSettle();
      expect([_rows, changes], [findsNothing, isEmpty]);
      expect(tester.widget<EditableText>(_input.last).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('combobox/keyboard: a key of an input method changes nothing in the list', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_combobox(onChanged: changes.add), around: _desktop);
      await open(tester);
      for (final key in [down, enter, escape]) {
        // The text of an input method that is not complete.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'ba',
            selection: TextSelection.collapsed(offset: 2),
            composing: TextRange(start: 0, end: 2),
          ),
        );
        await tester.pumpAndSettle();
        await press(tester, key);
        expect([active(tester), changes, text(tester)], ['Backpacks', isEmpty, 'ba'], reason: '$key');
      }
    });

    testWidgets(
      'combobox/keyboard: a composition that ends with an empty text keeps the value until the next key or the '
      'end of the focus',
      (tester) async {
        final changes = <String?>[];
        Future<void> compose() async {
          await tester.pumpMono(const SizedBox());
          changes.clear();
          await tester.pumpMono(
            Column(
              children: [
                _combobox(options: _cities, initialValue: 'lisbon', onChanged: changes.add),
                const MonoTextField(label: 'Name'),
              ],
            ),
            around: _desktop,
          );
          await open(tester);
          for (final value in [
            const TextEditingValue(
              text: '\u306b',
              selection: TextSelection.collapsed(offset: 1),
              composing: TextRange(start: 0, end: 1),
            ),
            const TextEditingValue(selection: TextSelection.collapsed(offset: 0)),
          ]) {
            tester.testTextInput.updateEditingValue(value);
            await tester.pumpAndSettle();
          }
          expect(changes, isEmpty);
        }

        await compose();
        await press(tester, down);
        expect(changes, [null], reason: 'the next key');
        await compose();
        await tester.tab();
        await tester.pumpAndSettle();
        expect(changes, [null], reason: 'the end of the focus');
        await compose();
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(text: 'o', selection: TextSelection.collapsed(offset: 1)),
        );
        await tester.pumpAndSettle();
        expect(changes, [null], reason: 'a character with no composition');
        await compose();
        for (final composing in [const TextRange(start: 0, end: 1), TextRange.empty]) {
          tester.testTextInput.updateEditingValue(
            TextEditingValue(text: '\u306b', selection: const TextSelection.collapsed(offset: 1), composing: composing),
          );
          await tester.pumpAndSettle();
        }
        await press(tester, escape);
        expect(changes, isEmpty, reason: 'the next composition');
        expect(tester.widget<EditableText>(_input.first).controller.text, 'Lisbon');
      },
    );

    testWidgets('combobox/enter: Enter selects, or changes nothing, or sends the form', (tester) async {
      final form = TestForm();
      final changes = <String?>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _combobox(onChanged: changes.add, name: 'category'),
        ),
        around: _desktop,
      );
      await open(tester);
      await write(tester, 'zebra');
      await press(tester, enter);
      expect([changes, text(tester), form.submits], [isEmpty, 'zebra', 0]);
      await write(tester, 'caf');
      await press(tester, enter);
      expect(
        [changes, text(tester), _rows, form.submits],
        [
          ['cafe'],
          'Caf\u00e9 tables',
          findsNothing,
          0,
        ],
      );
      await press(tester, enter);
      expect(form.submits, 1);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect([form.submits, focused(tester)], [2, true]);
    });

    testWidgets('combobox/enter: a directional pad and a game controller select, and do not send the form', (
      tester,
    ) async {
      for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
        final form = TestForm();
        final changes = <String?>[];
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          FormScope(
            registry: form,
            child: _combobox(onChanged: changes.add, name: 'category'),
          ),
          around: _desktop,
        );
        await tester.tab();
        await press(tester, down);
        await press(tester, down);
        await press(tester, key);
        expect([changes.length, text(tester), _rows], [1, 'Backpacks', findsNothing], reason: '$key');
        await press(tester, key);
        expect(form.submits, 0, reason: 'only Enter sends the form');
      }
    });

    testWidgets('combobox/escape: it closes, then it removes the value, then it goes to the container', (tester) async {
      final key = GlobalKey<NavigatorState>();
      final changes = <String?>[];
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(
        context: key.currentContext!,
        title: 'Filter',
        builder: (_) => _combobox(initialValue: 'packs', onChanged: changes.add),
      );
      await tester.pumpAndSettle();
      await open(tester);
      await press(tester, escape);
      expect([_rows, text(tester), changes], [findsNothing, 'Backpacks', isEmpty]);
      await press(tester, escape);
      expect(
        [text(tester), changes, find.text('Filter')],
        [
          '',
          [null],
          findsOneWidget,
        ],
      );
      await press(tester, escape);
      expect(find.text('Filter'), findsNothing);
      await sheet;
    });

    testWidgets('combobox/escape: on a phone, the same steps, and a key that the user holds closes only the search', (
      tester,
    ) async {
      final changes = <String?>[];
      var dismissed = 0;
      await tester.pumpMono(
        Actions(
          actions: {DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => dismissed++)},
          child: _combobox(initialValue: 'packs', onChanged: changes.add),
        ),
      );
      await open(tester);
      await tester.sendKeyDownEvent(escape);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(escape);
      await tester.sendKeyUpEvent(escape);
      expect([find.byType(SearchBar), changes, dismissed], [findsNothing, isEmpty, 0]);
      await press(tester, escape);
      expect(
        [changes, dismissed],
        [
          [null],
          0,
        ],
      );
      await press(tester, escape);
      expect(dismissed, 1);
    });

    testWidgets('combobox/enter: on a phone, a key that the user holds does not open the search again', (tester) async {
      await tester.pumpMono(_combobox(options: _cities));
      await open(tester);
      await write(tester, 'os');
      await tester.sendKeyDownEvent(enter);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(enter);
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(enter);
      expect([find.byType(SearchBar), find.text('Oslo')], [findsNothing, findsOneWidget]);
    });

    testWidgets('combobox/active-option: the fill and a line, and the selected option has a check', (tester) async {
      await tester.pumpMono(_combobox(initialValue: 'packs'), around: _desktop);
      await open(tester);
      expect(active(tester), 'Backpacks');
      await press(tester, down);
      final mono = tester.monoAt(_box);
      final looks = [
        for (final element in find.descendant(of: option('Handbags'), matching: find.byType(DecoratedBox)).evaluate())
          (element.widget as DecoratedBox).decoration as BoxDecoration,
      ];
      expect(looks.any((look) => look.color == mono.color.selected), isTrue);
      expect(looks.any((look) => look.border == Border.all(color: mono.color.lineStrong)), isTrue);
      final icon = tester.widget<MonoIcon>(find.descendant(of: option('Backpacks'), matching: find.byType(MonoIcon)));
      expect([icon.icon, icon.color], [MonoIcons.check, mono.color.accentText]);
    });
  });

  group('combobox: the list', () {
    testWidgets('combobox/list: 4 px from the box, as wide as the box, and eight options', (tester) async {
      final many = [for (var i = 0; i < 40; i++) MonoComboboxOption(value: '$i', label: 'Option $i')];
      Future<Rect> surface(WidgetTester tester, Alignment alignment) async {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          SizedBox(width: 300, child: _combobox(options: many)),
          around: _desktop,
          alignment: alignment,
        );
        await open(tester);
        return tester.getRect(find.byType(RaisedBox));
      }

      var list = await surface(tester, Alignment.topCenter);
      final field = tester.getRect(_box);
      expect([list.top - field.bottom, list.left, list.width], [4.0, field.left, field.width]);
      expect(list.height, lessThanOrEqualTo(400));
      expect(_rows.hitTestable().evaluate().length, inInclusiveRange(8, 9));
      await write(tester, 'option 39');
      expect(tester.getRect(find.byType(RaisedBox)).width, field.width);
      await write(tester, 'zebra');
      expect(tester.getRect(find.byType(RaisedBox)).width, field.width);
      list = await surface(tester, Alignment.bottomCenter);
      expect(tester.getRect(_box).top - list.bottom, 4);
    });

    testWidgets('combobox/list: a selected option that is far down is in view, and the active one stays in view', (
      tester,
    ) async {
      final many = [for (var i = 0; i < 200; i++) MonoComboboxOption(value: '$i', label: 'Option $i')];
      await tester.pumpMono(
        _combobox(options: many, initialValue: '150'),
        around: _desktop,
      );
      await open(tester);
      expect(option('Option 150').hitTestable(), findsOneWidget);
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(down);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(option('Option 162').hitTestable(), findsOneWidget);
    });

    testWidgets('combobox/layer: above a sheet, a press outside closes only the list', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(context: key.currentContext!, title: 'Filter', builder: (_) => _combobox());
      await tester.pumpAndSettle();
      await open(tester);
      expect(_rows.hitTestable(), findsWidgets);
      // The box of the field stays available.
      await tester.click(_input);
      await tester.pumpAndSettle();
      expect(_rows, findsWidgets);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect([_rows, find.text('Filter')], [findsNothing, findsOneWidget]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });

    testWidgets('combobox/layer: above the keyboard of a small tablet, the list does not cover the box', (
      tester,
    ) async {
      for (final top in [100.0, 150.0, 200.0]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Stack(
            children: [PositionedDirectional(top: top, start: 40, width: 400, child: _combobox())],
          ),
          around: const Around(size: Size(1024, 600), keyboard: 320),
          alignment: null,
        );
        await open(tester);
        final box = tester.getRect(_box), list = tester.getRect(find.byType(RaisedBox));
        expect(list.overlaps(box), isFalse, reason: '$box $list');
        expect(list.top == box.bottom + 4 || list.bottom == box.top - 4, isTrue, reason: '$box $list');
        expect(list.bottom, lessThanOrEqualTo(280));
      }
    });

    testWidgets('combobox/motion: the list grows and fades in 150 ms, or it only fades', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_combobox(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_box);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final fade = tester.widget<FadeTransition>(
          find.ancestor(of: find.byType(RaisedBox), matching: find.byType(FadeTransition)).first,
        );
        expect(fade.opacity.value, inExclusiveRange(0, 1));
        final early = tester.getRect(find.byType(RaisedBox)).width;
        await tester.pump(const Duration(milliseconds: 140));
        final late = tester.getRect(find.byType(RaisedBox)).width;
        expect([fade.opacity.value, early], [1, reduced ? late : lessThan(late)]);
        await tester.sendKeyEvent(escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(find.byType(RaisedBox), findsNothing);
      }
    });

    testWidgets('combobox: a list that opens again while it fades out shows all options', (tester) async {
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      await write(tester, 'caf');
      await tester.sendKeyEvent(escape);
      await tester.pump(const Duration(milliseconds: 30));
      expect(names(tester), ['Caf\u00e9 tables']);
      await tester.sendKeyEvent(down);
      await tester.pumpAndSettle();
      expect(names(tester).length, 5);
    });

    testWidgets('combobox/moment: open, select, and close, and none for a move or for a text', (tester) async {
      final moments = await tester.pumpMono(_combobox(), around: _desktop);
      Iterable<MonoMoment> told() => moments.map((event) => event.moment);
      await open(tester);
      await write(tester, 'ba');
      await press(tester, down);
      expect(told(), [MonoMoment.open]);
      await press(tester, enter);
      expect(told(), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
      moments.clear();
      await tester.pumpMono(
        _combobox(error: 'Wrong'),
        around: _desktop,
        moments: moments,
      );
      expect(told(), [MonoMoment.error]);
      expect(moments.every((event) => event.source == 'combobox'), isTrue);
    });

    testWidgets('combobox/moment: the key that erases the last letter gives none, and the clear button gives select', (
      tester,
    ) async {
      final changes = <String?>[];
      final moments = await tester.pumpMono(
        _combobox(initialValue: 'packs', onChanged: changes.add),
        around: _desktop,
      );
      await open(tester);
      moments.clear();
      await write(tester, '');
      expect(
        [changes, moments],
        [
          [null],
          isEmpty,
        ],
      );
      await write(tester, 'packs');
      await press(tester, enter);
      moments.clear();
      await tester.click(_clear);
      await tester.pumpAndSettle();
      expect(
        [changes, moments.map((event) => event.moment)],
        [
          [null, 'packs', null],
          [MonoMoment.select],
        ],
      );
    });

    testWidgets('combobox/no-direct-feedback: with no listener for the moments, the platform gets no haptic', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_combobox(), around: _desktop);
      await open(tester);
      await tester.click(option('Handbags'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    });

    testWidgets('combobox/field-focus: one message in and one message out, in their sequence', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              _combobox(label: 'A', onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            ],
          ),
          around: around,
        );
        final other = find.descendant(of: find.byType(MonoTextField), matching: _input);
        await open(tester);
        await tester.tap(option('Handbags'));
        await tester.pumpAndSettle();
        expect(told, ['A in'], reason: '$around');
        await tester.tap(other);
        await tester.pumpAndSettle();
        expect(told, ['A in', 'A out', 'B in'], reason: '$around');
        await open(tester);
        expect(told, ['A in', 'A out', 'B in', 'B out', 'A in'], reason: '$around');
      }
    });
  });

  group('combobox: on a phone', () {
    testWidgets('combobox/screen: a tap opens the full-screen search, and the button closes it', (tester) async {
      final changes = <String?>[];
      const phone = Around(padding: EdgeInsets.only(top: 50, bottom: 34));
      await tester.pumpMono(
        _combobox(onChanged: changes.add, initialValue: 'packs'),
        around: phone,
      );
      final node = tester.semanticsOf(find.descendant(of: _box, matching: find.text('Backpacks')));
      expect([node.label, node.value, node.flagsCollection.isButton], ['Category', 'Backpacks, Closed', true]);
      expect(_input, findsNothing);
      await open(tester);
      expect([focused(tester), text(tester), tester.testTextInput.isVisible], [true, '', true]);
      final search = find.byType(SearchBox).last;
      expect(tester.getRect(search).top, greaterThanOrEqualTo(50));
      expect(tester.getRect(_rows.first).top, greaterThan(tester.getRect(search).bottom));
      // The space of 8 px and the line of 1 px below the field.
      expect(tester.getRect(find.byType(SearchBar)).bottom - tester.getRect(search).bottom, 9);
      await tester.tap(_button('Close'));
      await tester.pumpAndSettle();
      expect([find.byType(SearchBar), changes, tester.testTextInput.isVisible], [findsNothing, isEmpty, false]);
      await open(tester);
      await write(tester, 'caf');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(
        [changes, find.text('Caf\u00e9 tables'), _input],
        [
          ['cafe'],
          findsOneWidget,
          findsNothing,
        ],
      );
    });

    testWidgets('combobox/screen: a key that types opens the search with its character', (tester) async {
      await tester.pumpMono(_combobox());
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'a');
      await tester.pumpAndSettle();
      expect([text(tester), names(tester).first], ['ca', 'Caf\u00e9 tables']);
      await press(tester, escape);
      await tester.pumpMono(_combobox(enabled: false));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX, character: 'x');
      await tester.pumpAndSettle();
      expect(find.byType(SearchBar), findsNothing);
      await tester.pumpMono(_combobox());
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB, character: 'b');
      await tester.pumpAndSettle();
      expect(text(tester), 'b');
    });

    testWidgets('combobox/screen: the search stays with its text when the phone turns', (tester) async {
      final moments = await tester.pumpMono(_combobox());
      await open(tester);
      await write(tester, 'caf');
      await tester.pumpMono(
        _combobox(),
        around: const Around(size: Size(1000, 390)),
        moments: moments,
      );
      expect([text(tester), focused(tester), find.byType(SearchBar)], ['caf', true, findsOneWidget]);
      await press(tester, enter);
      expect([find.byType(SearchBar), find.text('Caf\u00e9 tables')], [findsNothing, findsOneWidget]);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'combobox');
    });

    testWidgets(
      'combobox/screen: a long list opens at its selected option, and it builds only the rows near its view',
      (tester) async {
        final many = [for (var i = 0; i < 300; i++) MonoComboboxOption(value: '$i', label: 'Item $i')];
        Widget field(String value) => _combobox(options: many, initialValue: value);
        final list = find.byWidgetPredicate((widget) => widget is ScrollView && widget.semanticChildCount != null);
        bool isInView(String name) =>
            tester.any(option(name)) && tester.getRect(list).contains(tester.getCenter(option(name)));
        for (final (value, last) in [('0', '8'), ('3', '8'), ('150', '150'), ('290', '290'), ('299', '299')]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpMono(field(value));
          await tester.tap(_box);
          final built = <String>{};
          for (var frame = 0; frame < 30; frame++) {
            final all = await tester.buildsAfter(() {}, time: const Duration(milliseconds: 16));
            built.addAll(all.whereType<OptionRow>().map(nameOf));
          }
          await tester.pumpAndSettle();
          expect(built.length, inInclusiveRange(1, 60), reason: value);
          expect([active(tester), isInView('Item $value'), isInView('Item $last')], ['Item $value', true, true]);
          // The view has no empty space at its end.
          final position = tester
              .state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)))
              .position;
          expect(position.pixels, inInclusiveRange(position.minScrollExtent, position.maxScrollExtent), reason: value);
        }
        // The start and the end are in reach.
        final position = tester
            .state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)))
            .position;
        position.jumpTo(position.minScrollExtent);
        await tester.pumpAndSettle();
        position.jumpTo(position.minScrollExtent);
        await tester.pumpAndSettle();
        expect([isInView('Item 0'), position.pixels], [true, position.minScrollExtent]);
        // The keys go from the active option, also over the start of the list.
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect([active(tester), isInView('Item 298')], ['Item 298', true]);
        // A query shows its results from the first one.
        await write(tester, 'Item 1');
        expect([names(tester).first, isInView('Item 1')], ['Item 1', true]);
        expect(position.pixels, 0);
        await write(tester, '');
        expect(isInView('Item 0'), isTrue);
      },
    );

    testWidgets('combobox/screen: the active option stays in view when the phone turns', (tester) async {
      final many = [for (var i = 0; i < 300; i++) MonoComboboxOption(value: '$i', label: 'Item $i')];
      Widget field() => _combobox(options: many, initialValue: '297');
      const wide = Around(size: Size(1000, 390));
      final moments = await tester.pumpMono(field(), around: wide);
      await open(tester);
      final list = find.byWidgetPredicate((widget) => widget is ScrollView && widget.semanticChildCount != null);
      void check() {
        expect(active(tester), 'Item 297');
        expect(tester.getRect(list).contains(tester.getCenter(option('Item 297'))), isTrue);
      }

      check();
      await tester.pumpMono(field(), moments: moments);
      await tester.pumpAndSettle();
      check();
    });

    testWidgets('combobox/screen: the clear button of the field removes the value and opens nothing', (tester) async {
      final changes = <String?>[];
      await tester.pumpMono(_combobox(initialValue: 'packs', onChanged: changes.add));
      await tester.tap(_clear);
      await tester.pumpAndSettle();
      expect(
        [changes, find.byType(SearchBar), find.text('Search')],
        [
          [null],
          findsNothing,
          findsOneWidget,
        ],
      );
    });

    testWidgets('combobox: a dialog that a new value opens gives the focus back to the field', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          Builder(
            builder: (context) => _combobox(
              onChanged: (_) => showMonoDialog(
                context: context,
                title: 'Change the category?',
                description: 'The items move',
                confirmLabel: 'Change',
                cancelLabel: 'Cancel',
              ),
            ),
          ),
          around: around,
        );
        await open(tester);
        await write(tester, 'caf');
        await press(tester, enter);
        expect(find.text('Change the category?'), findsOneWidget, reason: '$around');
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus!.debugLabel, 'combobox', reason: '$around');
      }
    });
  });

  backTests('combobox', page: (_) => _combobox(), open: open, surface: () => option('Backpacks'));

  testWidgets('combobox/form: a combobox in a different place belongs to its form', (tester) async {
    final form = MonoFormController();
    addTearDown(form.dispose);
    await tester.pumpMono(
      MonoCombobox(label: 'Category', name: 'category', options: _options, initialValue: 'packs', form: form),
    );
    expect(form.values, {'category': 'packs'});
  });

  testWidgets('combobox: a field can have its own texts', (tester) async {
    final server = _Server();
    final messages = MonoComboboxMessages(
      count: (count, amount) => '$count persons',
      empty: (query) => 'No person has the name $query.',
      start: 'Type a name.',
      loading: 'Looks for persons',
      error: 'No persons came.',
      retry: 'Ask again',
      clear: 'Remove the person',
      open: 'Show the persons',
      close: 'Back to the page',
    );
    Widget page() =>
        MonoCombobox<String>(label: 'Person', onSearch: server.search, initialValue: 'sam', messages: messages);
    await tester.pumpMono(page(), around: _desktop);
    expect([_button('Remove the person'), _button('Show the persons')], [findsOneWidget, findsOneWidget]);
    await open(tester);
    expect(find.text('Type a name.'), findsOneWidget);
    await tester.enterText(_input, 'a');
    await tester.pump(const Duration(milliseconds: 210));
    await tester.pump(const Duration(milliseconds: 310));
    expect(find.text('Looks for persons'), findsOneWidget);
    server.asks['a']!.completeError(Exception('No connection'));
    await tester.pumpAndSettle();
    expect([find.text('No persons came.'), find.text('Ask again')], [findsOneWidget, findsOneWidget]);
    for (final (query, options, expected) in [
      ('al', [const MonoComboboxOption(value: 'alex', label: 'Alex Kim')], '1 persons'),
      ('alx', const <MonoComboboxOption<String>>[], 'No person has the name alx.'),
    ]) {
      await tester.enterText(_input, query);
      await tester.pump(const Duration(milliseconds: 210));
      server.asks[query]!.complete(options);
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
    }
    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(page());
    await open(tester);
    expect(_button('Back to the page'), findsOneWidget);
  });

  group('combobox: the form', () {
    testWidgets('combobox/form: the form sends the value with the name', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _combobox(name: 'category', initialValue: 'packs'),
        ),
      );
      expect(form.values, {'category': 'packs'});
    });

    testWidgets('combobox/reset: the first value comes back, with no moment', (tester) async {
      for (final first in [null, 'packs']) {
        await tester.pumpMono(const SizedBox());
        final form = TestForm();
        final moments = await tester.pumpMono(
          FormScope(
            registry: form,
            child: _combobox(name: 'category', initialValue: first),
          ),
          around: _desktop,
        );
        await open(tester);
        await write(tester, 'caf');
        await press(tester, enter);
        moments.clear();
        form.reset();
        await tester.pumpAndSettle();
        expect(
          [text(tester), form.values, moments],
          [
            first == null ? '' : 'Backpacks',
            {'category': first},
            isEmpty,
          ],
        );
      }
    });

    testWidgets('combobox/autofill: the system selects an option by its value or its name, and no locked one', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        final changes = <String?>[];
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          AutofillGroup(
            child: _combobox(autofillHints: const [AutofillHints.countryName], onChanged: changes.add),
          ),
          around: around,
        );
        final group = tester.state<AutofillGroupState>(find.byType(AutofillGroup));
        final client = group.autofillClients.single;
        final configuration = client.textInputConfiguration.autofillConfiguration;
        expect(configuration.autofillHints, [AutofillHints.countryName]);
        for (final value in ['HANDBAGS', 'cafe', 'dress', 'Dresses', 'nothing', '']) {
          client.autofill(TextEditingValue(text: value));
        }
        await tester.pumpAndSettle();
        expect(
          [changes, _rows],
          [
            ['hand', 'cafe'],
            findsNothing,
          ],
          reason: '$around',
        );
        expect(find.text('Caf\u00e9 tables'), findsOneWidget);
      }
    });
  });

  changingListTests(
    'combobox',
    build: (items, onChosen) => MonoCombobox<String>(
      label: 'Category',
      options: [for (final item in items) MonoComboboxOption(value: item, label: item)],
      onChanged: (value) => onChosen(value!),
    ),
    open: (tester) async {
      await tester.tab();
      await tester.sendKeyEvent(down);
    },
    reach: (tester) async => tester.sendKeyEvent(down),
    around: _desktop,
  );

  lateAnswerTests(
    'combobox',
    build: (load) => MonoCombobox<String>(
      label: 'City',
      onSearch: (query, _) async => [
        for (final item in await load(query)) MonoComboboxOption(value: item, label: item),
      ],
    ),
    search: (tester, query) async {
      await tester.enterText(_input, query);
      await tester.pump(const Duration(milliseconds: 250));
    },
    result: option,
    around: _desktop,
  );
}
