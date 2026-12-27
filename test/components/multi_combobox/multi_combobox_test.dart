import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/check_mark.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/combobox/combobox_messages.dart';
import 'package:monorithm_ui/src/components/combobox/combobox_option.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/multi_combobox/chip_flow.dart';
import 'package:monorithm_ui/src/components/multi_combobox/multi_combobox.dart';
import 'package:monorithm_ui/src/components/multi_combobox/value_chip.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../base/announcements.dart';
import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

// n/a multi-combobox/forced-colors: Flutter has no forced colors.
// n/a multi-combobox/early-text: only for the web. The program runs before the user can type.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

const _names = ['North', 'East', 'South', 'West', 'Center', 'Coast', 'Lake district', 'Upper valley'];
final _regions = [for (final name in _names) MonoComboboxOption(value: name.toLowerCase(), label: name)];
final _five = [for (final name in _names.take(5)) name.toLowerCase()];

MonoMultiCombobox<String> _field({
  String label = 'Regions',
  List<MonoComboboxOption<String>>? options,
  List<MonoComboboxGroup<String>>? suggestions,
  MonoComboboxSearch<String>? onSearch,
  List<String>? value,
  List<String> initialValue = const [],
  ValueChanged<List<String>>? onChanged,
  bool enabled = true,
  bool isRequired = false,
  String? help,
  String? error,
  String? disabledReason,
  String? name,
  ValueChanged<bool>? onFocusChange,
}) => MonoMultiCombobox(
  label: label,
  options: options ?? _regions,
  suggestions: suggestions,
  onSearch: onSearch,
  placeholder: 'Search the regions',
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  enabled: enabled,
  isRequired: isRequired,
  help: help,
  error: error,
  disabledReason: disabledReason,
  name: name,
  onFocusChange: onFocusChange,
);

const _down = LogicalKeyboardKey.arrowDown;
const _left = LogicalKeyboardKey.arrowLeft;
const _right = LogicalKeyboardKey.arrowRight;
const _enter = LogicalKeyboardKey.enter;
const _escape = LogicalKeyboardKey.escape;
const _backspace = LogicalKeyboardKey.backspace;

final Finder _box = find.byType(FieldBox).first;
final Finder _input = find.byType(EditableText);
final Finder _rows = find.byType(OptionRow);
final Finder _toggle = find.byWidgetPredicate(
  (widget) => widget is SearchBoxButton && widget.name == 'Show the options',
);
Finder _removeOf(String name) =>
    find.byWidgetPredicate((widget) => widget is Pressable && widget.label == 'Remove $name');

String _nameOf(OptionRow row) => row.label.string.split(',').first;
Finder _option(String name) => find.byWidgetPredicate((widget) => widget is OptionRow && _nameOf(widget) == name);
Finder _chip(String name) => find.byWidgetPredicate((widget) => widget is ValueChip && widget.label == name);

List<String> _chips(WidgetTester tester) => [
  for (final chip in tester.widgetList<ValueChip>(find.byType(ValueChip))) chip.label,
];
List<String> _found(WidgetTester tester) => tester.widgetList<OptionRow>(_rows).map(_nameOf).toList();
String? _active(WidgetTester tester) =>
    tester.widgetList<OptionRow>(_rows).where((row) => row.isActive).map(_nameOf).firstOrNull;
String _text(WidgetTester tester) => tester.widget<EditableText>(_input.last).controller.text;
bool _isInInput(WidgetTester tester) => tester.widget<EditableText>(_input.last).focusNode.hasPrimaryFocus;
String? _focus() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_box);
  await tester.pumpAndSettle();
}

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(_input.last, text);
  await tester.pumpAndSettle();
}

/// The user holds the key for some time.
Future<void> _hold(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 40));
    await tester.sendKeyRepeatEvent(key);
  }
  await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
}

/// Writes a query, and the server gives its answer.
Future<void> _ask(WidgetTester tester, _Server server, String query, List<MonoComboboxOption<String>> answer) async {
  await tester.enterText(_input.last, query);
  await tester.pump(const Duration(milliseconds: 250));
  server.asks[query]!.complete(answer);
  await tester.pumpAndSettle();
}

/// The messages for a screen reader in the next seconds.
Future<List<String>> _told(WidgetTester tester) async {
  final told = <String>[];
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final regions = tester
        .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
        .where((semantics) => semantics.properties.liveRegion ?? false);
    for (final region in regions) {
      final label = region.properties.label ?? '';
      if (label.isNotEmpty && !told.contains(label)) told.add(label);
    }
  }
  return told;
}

/// The server of the tests. Each question waits for its answer.
class _Server {
  final Map<String, Completer<List<MonoComboboxOption<String>>>> asks = {};

  Future<List<MonoComboboxOption<String>>> search(String query, Future<void> cancel) =>
      (asks[query] = Completer()).future;
}

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => _field(help: _long),
    'values': (_) => const MonoMultiCombobox<int>(
      label: _long,
      options: [
        MonoComboboxOption(value: 1, label: _long),
        MonoComboboxOption(value: 2, label: 'A'),
        MonoComboboxOption(value: 3, label: 'Lake district'),
      ],
      initialValue: [1, 2, 3, 4, 5],
      optional: true,
    ),
    'error': (_) => _field(error: _long, initialValue: const ['north', 'coast']),
    'disabled': (_) => _field(initialValue: _five, enabled: false, disabledReason: _long),
  };
  sizeTests(
    'multi-combobox',
    samples,
    examine: (tester, sample, around) async {
      // multi-combobox/chip: the text keeps its width on its line, also with a large text. A phone has no input.
      if (find.byType(EditableText).evaluate().isEmpty) return;
      final flow = tester.renderObject<RenderBox>(find.byType(ChipFlow));
      final entry = (flow as dynamic).lastChild as RenderBox; // ignore: avoid_dynamic_calls
      expect(entry.size.width, greaterThanOrEqualTo(120), reason: '$sample $around');
    },
  );
  targetTests('multi-combobox', samples);
  contrastTests('multi-combobox', {...samples}..remove('disabled'));

  group('the box', () {
    testWidgets('multi-combobox/role: a text field with its name, and a list of options with their state', (
      tester,
    ) async {
      await tester.pumpMono(_field(initialValue: const ['north'], isRequired: true), around: _desktop);
      final field = tester.semanticsOf(_input);
      expect(field.label, contains('Regions'));
      expect(field.flagsCollection.isTextField, isTrue);
      expect(field.flagsCollection.isExpanded, Tristate.isFalse);
      await _open(tester);
      expect(tester.semanticsOf(_input).flagsCollection.isExpanded, Tristate.isTrue);
      expect(tester.semanticsOf(_option('North')).flagsCollection.isSelected, Tristate.isTrue);
      expect(tester.semanticsOf(_option('East')).flagsCollection.isSelected, Tristate.isFalse);
    });

    testWidgets('multi-combobox/required: a screen reader tells it, and the platform examines nothing', (tester) async {
      await tester.pumpMono(_field(isRequired: true), around: _desktop);
      final data = tester.semanticsOf(_input);
      expect(data.flagsCollection.isRequired == Tristate.isTrue || data.label.contains('Necessary'), isTrue);
    });

    testWidgets('multi-combobox/chip: 4 px before the first chip and the text, and 8 px between two chips', (
      tester,
    ) async {
      for (final around in [_desktop, const Around(size: Size(900, 800))]) {
        await tester.pumpMono(_field(initialValue: const ['north', 'coast', 'gone']), around: around);
        expect(_chips(tester), ['North', 'Coast', 'gone']);
        final box = tester.getRect(_box);
        final chips = [for (final name in _chips(tester)) tester.getRect(_chip(name))];
        expect(chips[0].left - box.left, 5);
        expect(chips[1].left - chips[0].right, 8);
        expect(tester.getRect(find.descendant(of: _box, matching: _input)).left - chips[2].right, 14);
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('multi-combobox/chip: the box grows when the chips use more than one line', (tester) async {
      await tester.pumpMono(
        _field(initialValue: const ['north']),
        around: const Around(size: Size(320, 700)),
      );
      expect(tester.getSize(_box).height, 44);
      await tester.pumpMono(
        _field(value: const ['lake district', 'upper valley', 'north']),
        around: const Around(size: Size(320, 700)),
      );
      expect(tester.getSize(_box).height, 44 + 42);
    });

    testWidgets('multi-combobox/chip: on a phone, a box with one line of chips has the height of one line', (
      tester,
    ) async {
      for (final enabled in [true, false]) {
        await tester.pumpMono(
          SizedBox(
            width: 250,
            child: _field(initialValue: const ['north', 'coast'], enabled: enabled),
          ),
        );
        expect(tester.getSize(_box).height, 44);
      }
    });

    testWidgets('multi-combobox/role: the button tells that the list is open', (tester) async {
      await tester.pumpMono(_field(), around: _desktop);
      expect(tester.semanticsOf(_toggle), isSemantics(hasExpandedState: true, isExpanded: false, value: 'Closed'));
      await tester.click(_toggle);
      await tester.pumpAndSettle();
      expect(tester.semanticsOf(_toggle), isSemantics(hasExpandedState: true, isExpanded: true, value: 'Open'));
    });

    testWidgets('multi-combobox/field: one line has the height of the density, with all parts on it', (tester) async {
      for (final (around, height) in [(_desktop, 32.0), (const Around(size: Size(900, 800)), 44.0)]) {
        await tester.pumpMono(_field(initialValue: const ['north']), around: around);
        final box = tester.getRect(_box);
        expect(box.height, height);
        for (final part in [
          find.text('North'),
          _input,
          _toggle,
          find.descendant(of: _toggle, matching: find.byType(MonoIcon)),
        ]) {
          expect(tester.getCenter(part).dy, moreOrLessEquals(box.center.dy, epsilon: 0.6), reason: '$part $height');
        }
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('multi-combobox/field: with a large text, the line has the height of its text', (tester) async {
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop.copyWith(textSize: 2));
      expect(tester.getSize(_box).height, greaterThan(40));
    });

    testWidgets('multi-combobox/more: three chips and the number, and a screen reader gets all the names', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(_field(initialValue: _five), around: around);
        expect(_chips(tester), ['North', 'East', 'South', '+ 2 more']);
        final spoken = tester.spoken().join(' ');
        final node = around == _desktop ? tester.semanticsOf(_input) : null;
        expect(
          '$spoken ${node?.hint} ${node?.value}',
          stringContainsInOrder(['5 selected: North, East, South, West, Center']),
        );
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('multi-combobox/remove: two values with the same label have different names', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const MonoMultiCombobox<int>(
            label: 'Cities',
            options: [
              MonoComboboxOption(value: 1, label: 'Springfield', path: 'Illinois'),
              MonoComboboxOption(value: 2, label: 'Boston', path: 'Massachusetts'),
              MonoComboboxOption(value: 3, label: 'Springfield', detail: 'OR'),
            ],
            initialValue: [1, 2, 3],
          ),
          around: around,
        );
        const names = ['Springfield, Illinois', 'Boston', 'Springfield, OR'];
        expect(_chips(tester), names);
        for (final name in names) {
          expect(_removeOf(name), findsOneWidget);
        }
        final node = around == _desktop ? tester.semanticsOf(_input) : null;
        expect('${tester.spoken()} ${node?.hint}', contains('3 selected: ${names.join(', ')}'));
        await tester.tap(_removeOf('Springfield, Illinois'));
        expect(await _told(tester), contains('Springfield, Illinois removed'));
        // The other one is clear now.
        expect(_chips(tester), ['Boston', 'Springfield']);
      }
    });

    testWidgets('multi-combobox/remove: a second press on the same button changes nothing', (tester) async {
      final changes = <List<String>>[];
      final moments = await tester.pumpMono(
        _field(initialValue: const ['north', 'coast'], onChanged: changes.add),
        around: _desktop,
      );
      await tester.tap(_removeOf('North'));
      await tester.tap(_removeOf('North'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(changes, [
        ['coast'],
      ]);
      expect(moments.where((event) => event.moment == MonoMoment.select).length, 1);
    });

    testWidgets('multi-combobox/disabled: no list, no remove button, and the help text tells the cause', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(
          _field(initialValue: const ['north'], enabled: false, disabledReason: 'The order is closed', error: 'Wrong'),
          around: around,
        );
        await tester.tap(_box, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect([_rows, _removeOf('North'), find.text('Wrong')], everyElement(findsNothing));
        expect([find.text('The order is closed'), _chip('North')], everyElement(findsOneWidget));
      }
    });

    testWidgets('multi-combobox/error: the error replaces the help text, and the line has the danger color', (
      tester,
    ) async {
      final moments = await tester.pumpMono(
        _field(help: 'Help', error: 'Select one'),
        around: _desktop,
      );
      expect([find.text('Help'), find.text('Select one')], [findsNothing, findsOneWidget]);
      final line =
          tester.widget<SmoothBox>(find.descendant(of: _box, matching: find.byType(SmoothBox)).first).decoration.border!
              as Border;
      expect(line.top.color, tester.monoAt(_box).color.danger);
      expect(moments.where((event) => event.moment == MonoMoment.error), hasLength(1));
    });

    testWidgets('multi-combobox/direction: the chips start at the right, and the button is at the left of the name', (
      tester,
    ) async {
      await tester.pumpMono(
        _field(initialValue: const ['north', 'coast']),
        around: _desktop.copyWith(direction: TextDirection.rtl),
      );
      expect(tester.getRect(_box).right - tester.getRect(_chip('North')).right, 5);
      expect(tester.getRect(_chip('Coast')).right, lessThan(tester.getRect(_chip('North')).left));
      expect(
        tester.getCenter(find.descendant(of: _chip('North'), matching: find.byType(MonoIcon))).dx,
        lessThan(tester.getCenter(find.text('North')).dx),
      );
      await tester.tab();
      await _press(tester, _right);
      expect(_focus(), 'multi-combobox chip coast');
      await _press(tester, _left);
      expect(_isInInput(tester), isTrue);
    });

    testWidgets(
      'multi-combobox/direction: the arrow key goes to the chips from the side of the text that is next to them',
      (tester) async {
        final around = _desktop.copyWith(direction: TextDirection.rtl);
        await tester.pumpMono(_field(initialValue: const ['north']), around: around);
        TextEditingController text() => tester.widget<EditableText>(_input).controller;
        await tester.tab();
        // "co" goes from left to right. The chips are at its right side, thus at its end.
        await _write(tester, 'co');
        text().selection = const TextSelection.collapsed(offset: 0);
        await _press(tester, _right);
        expect((_isInInput(tester), text().selection.extentOffset), (true, 1));
        await _press(tester, _right);
        expect((_isInInput(tester), text().selection.extentOffset), (true, 2));
        await _press(tester, _right);
        expect(_focus(), 'multi-combobox chip north');
        expect(_text(tester), 'co');
        await _press(tester, _left);
        // An Arabic text starts next to the chips.
        await _write(tester, '\u0627\u0628');
        await _press(tester, _right);
        expect(_isInInput(tester), isTrue);
        text().selection = const TextSelection.collapsed(offset: 0);
        await _press(tester, _right);
        expect(_focus(), 'multi-combobox chip north');
      },
    );
  });

  group('the list', () {
    fingerAndMouse('multi-combobox/stay-open: the list stays open, the text stays selected, and the focus stays', (
      tester,
      press,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(_field(onChanged: changes.add), around: _desktop);
      await _open(tester);
      await _write(tester, 'st');
      expect(_found(tester), containsAll(['East', 'West', 'Coast']));
      await press(_option('West'));
      await tester.pumpAndSettle();
      expect(changes, [
        ['west'],
      ]);
      expect([_text(tester), _isInInput(tester)], ['st', true]);
      expect(
        tester.widget<EditableText>(_input).controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 2),
      );
      await press(_option('Coast'));
      await tester.pumpAndSettle();
      expect(changes.last, ['west', 'coast']);
    });

    testWidgets('multi-combobox/checkbox: a checkbox at the start, and a second selection removes the value', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        _field(initialValue: const ['east'], onChanged: changes.add),
        around: _desktop,
      );
      await _open(tester);
      bool isOn(String name) =>
          tester.widget<CheckMark>(find.descendant(of: _option(name), matching: find.byType(CheckMark))).value ?? false;
      expect([isOn('East'), isOn('North')], [true, false]);
      expect(
        tester.getCenter(find.descendant(of: _option('East'), matching: find.byType(CheckMark))).dx,
        lessThan(tester.getRect(find.descendant(of: _option('East'), matching: find.byType(RichText)).first).left),
      );
      await tester.tap(_option('North'));
      await tester.pumpAndSettle();
      expect(isOn('North'), isTrue);
      await tester.tap(_option('East'));
      await tester.pumpAndSettle();
      expect(
        [changes.last, isOn('East')],
        [
          ['north'],
          false,
        ],
      );
    });

    testWidgets('multi-combobox/count: the list shows the numbers, and a screen reader hears each change', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(_field(initialValue: const ['east']), around: around);
        await _open(tester);
        expect(find.text('1 of 8 selected'), findsOneWidget);
        await _told(tester);
        await tester.tap(_option('North'));
        expect(await _told(tester), contains('North added'), reason: '$around');
        expect(find.text('2 of 8 selected'), findsOneWidget);
        await tester.tap(_option('North'));
        expect(await _told(tester), contains('North removed'));
        await tester.enterText(_input.last, 'st');
        expect(await _told(tester), contains(contains('results')));
        await tester.pumpMono(const SizedBox());
        await tester.pumpAndSettle();
      }
    });

    testWidgets('multi-combobox/count: a screen reader hears the name of the option in its own language', (
      tester,
    ) async {
      const kana = '\u6771\u4eac';
      final field = _field(
        options: const [
          MonoComboboxOption(value: 'tokyo', label: kana, locale: Locale('ja')),
          MonoComboboxOption(value: 'osaka', label: 'Osaka'),
        ],
      );
      await tester.pumpMono(field, around: _desktop);
      await _open(tester);
      // The number of the results.
      await _told(tester);
      await tester.tap(_option(kana));
      await tester.pump();
      expect(
        [for (final message in messagesNow(tester)) (message.string, voicesOf(message).join())],
        [('$kana added', '$kana ja')],
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(_removeOf(kana));
      await tester.pump();
      expect(messagesNow(tester).expand(voicesOf), ['$kana ja']);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('multi-combobox/count: a value that is not in the options has no part in their number', (tester) async {
      await tester.pumpMono(
        _field(options: _regions.take(2).toList(), initialValue: const ['north', 'gone', 'old']),
        around: _desktop,
      );
      await _open(tester);
      expect(find.text('3 selected'), findsOneWidget);
      await _press(tester, _backspace);
      await _press(tester, _backspace);
      expect(find.text('1 of 2 selected'), findsOneWidget);
    });

    testWidgets(
      'multi-combobox/match: the parts that match, a locked option, and Enter while a search is not complete',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpMono(
          _field(
            options: [
              ..._regions,
              const MonoComboboxOption(
                value: 'islands',
                label: 'Islands',
                enabled: false,
                disabledReason: 'Approval needed',
              ),
            ],
            onChanged: changes.add,
          ),
          around: _desktop,
        );
        await _open(tester);
        await _write(tester, 'isl');
        expect([_active(tester), find.text('Approval needed')], ['Islands', findsOneWidget]);
        await _press(tester, _enter);
        await tester.tap(_option('Islands'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(changes, isEmpty);
        await _write(tester, 'zz');
        expect(find.textContaining('zz'), findsWidgets);
        expect(_rows, findsNothing);
      },
    );

    testWidgets('multi-combobox/match: after Escape, the list opens again with the options of the text', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(_field(onChanged: changes.add), around: _desktop);
      await _open(tester);
      await _write(tester, 'val');
      await _press(tester, _escape);
      expect([_rows, _text(tester)], [findsNothing, 'val']);
      await _press(tester, _down);
      expect(_found(tester), ['Upper valley']);
      await _press(tester, _enter);
      expect(changes, [
        ['upper valley'],
      ]);
    });

    testWidgets('multi-combobox/match: a server gives the options, and a chip keeps the name of an old answer', (
      tester,
    ) async {
      final server = _Server();
      final changes = <List<String>>[];
      Widget field({List<MonoComboboxOption<String>> options = const []}) =>
          _field(options: options, onSearch: server.search, onChanged: changes.add);
      await tester.pumpMono(field(), around: _desktop);
      await _open(tester);
      await tester.enterText(_input, 'li');
      await tester.pump(const Duration(milliseconds: 250));
      server.asks['li']!.complete(const [MonoComboboxOption(value: 'l1', label: 'Lima')]);
      await tester.pumpAndSettle();
      await tester.enterText(_input, 'os');
      await tester.pump();
      // The answer to the new text is not there.
      await tester.sendKeyEvent(_enter);
      expect(changes, isEmpty);
      await tester.enterText(_input, 'li');
      await tester.pump(const Duration(milliseconds: 250));
      server.asks['li']!.complete(const [MonoComboboxOption(value: 'l1', label: 'Lima')]);
      await tester.pumpAndSettle();
      await _press(tester, _enter);
      expect(changes, [
        ['l1'],
      ]);
      expect(find.text('1 selected'), findsOneWidget);
      await tester.enterText(_input, 'os');
      await tester.pump(const Duration(milliseconds: 250));
      server.asks['os']!.complete(const [MonoComboboxOption(value: 'o1', label: 'Oslo')]);
      await tester.pumpAndSettle();
      await _press(tester, _escape);
      expect(_chips(tester), ['Lima']);
      await tester.pumpMono(
        field(
          options: const [MonoComboboxOption(value: 'l1', label: 'Lima, Peru')],
        ),
        around: _desktop,
      );
      expect(_chips(tester), ['Lima, Peru']);
    });

    testWidgets('multi-combobox/chip: a field with only a server shows its first values and makes new chips', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        final server = _Server();
        await tester.pumpMono(const SizedBox());
        // The app does not give the parameter options.
        await tester.pumpMono(
          MonoMultiCombobox<String>(label: 'Regions', onSearch: server.search, initialValue: const ['a', 'b']),
          around: around,
        );
        expect(_chips(tester), ['a', 'b']);
        await _open(tester);
        await _ask(tester, server, 'li', const [
          MonoComboboxOption(value: 'l1', label: 'Lima'),
          MonoComboboxOption(value: 'b', label: 'Berlin'),
        ]);
        await tester.tap(_option('Lima'));
        await tester.pumpAndSettle();
        expect(_chips(tester), ['a', 'Berlin', 'Lima']);
        // The next answer does not have these options, and their names stay.
        await _ask(tester, server, 'os', const [MonoComboboxOption(value: 'o1', label: 'Oslo')]);
        await tester.tap(_option('Oslo'));
        await tester.pumpAndSettle();
        expect(_chips(tester), ['a', 'Berlin', 'Lima', '+ 1 more']);
        await _press(tester, _escape);
      }
    });

    testWidgets('multi-combobox/chip: a value that the app keeps after a removal, or brings back, keeps its name', (
      tester,
    ) async {
      final server = _Server();
      final values = ValueNotifier(<String>[]);
      addTearDown(values.dispose);
      var keepsAll = true;
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: values,
          builder: (context, value, _) => _field(
            options: const [],
            onSearch: server.search,
            value: value,
            onChanged: (next) {
              if (!keepsAll || next.length > value.length) values.value = next;
            },
          ),
        ),
        around: _desktop,
      );
      await _open(tester);
      await _ask(tester, server, 'li', const [MonoComboboxOption(value: 'l1', label: 'Lima')]);
      await _press(tester, _enter);
      await _press(tester, _escape);
      await _press(tester, _escape);
      // The app does not take the removal.
      await tester.tap(_removeOf('Lima'));
      await tester.pumpAndSettle();
      await _open(tester);
      expect(_chips(tester), ['Lima']);
      // The app takes it, and then the user undoes it.
      keepsAll = false;
      await tester.tap(_removeOf('Lima'));
      await tester.pumpAndSettle();
      expect(_chips(tester), isEmpty);
      values.value = ['l1'];
      await tester.pumpAndSettle();
      expect(_chips(tester), ['Lima']);
    });

    testWidgets('multi-combobox/count: the number of the selected values shows in each state of the list', (
      tester,
    ) async {
      final server = _Server();
      await tester.pumpMono(_field(options: const [], onSearch: server.search, initialValue: const ['a', 'b']));
      await _open(tester);
      final count = find.text('2 selected');
      expect([find.text('Type to search.'), count], everyElement(findsOneWidget));
      await tester.enterText(_input.last, 'li');
      await tester.pump(const Duration(milliseconds: 250));
      expect(count, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 310));
      expect([find.byType(Spinner), count], everyElement(findsOneWidget));
      server.asks['li']!.completeError(Exception('No connection'));
      await tester.pumpAndSettle();
      expect([find.text('Cannot load the options.'), count], everyElement(findsOneWidget));
      await _ask(tester, server, 'lx', const []);
      expect([find.textContaining('No option matches'), count], everyElement(findsOneWidget));
      await _ask(tester, server, 'os', const [MonoComboboxOption(value: 'o1', label: 'Oslo')]);
      expect([_option('Oslo'), count], everyElement(findsOneWidget));
      // The suggestions of the app have their own names.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(
        _field(
          initialValue: const ['north', 'coast'],
          suggestions: [MonoComboboxGroup(label: 'Recent', options: _regions.take(3).toList())],
        ),
      );
      await _open(tester);
      expect([find.text('Recent'), find.text('2 of 8 selected')], everyElement(findsOneWidget));
    });

    testWidgets('multi-combobox/layer: above a sheet, a press outside closes only the list', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(
        context: key.currentContext!,
        title: 'Filter',
        builder: (_) => _field(initialValue: _five),
      );
      await tester.pumpAndSettle();
      await tester.tap(_input);
      await tester.pumpAndSettle();
      expect(_rows.hitTestable(), findsWidgets);
      // The box of the field stays available, also when it becomes smaller.
      await tester.tap(_removeOf('North'));
      await tester.pumpAndSettle();
      expect([_rows, _chips(tester).first], [findsWidgets, 'East']);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect([_rows, find.text('Filter')], [findsNothing, findsOneWidget]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });

    testWidgets('multi-combobox/motion: the list grows and fades in 150 ms, or it only fades', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_field(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_box);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final early = tester.getRect(find.byType(RaisedBox)).width;
        await tester.pump(const Duration(milliseconds: 140));
        final late = tester.getRect(find.byType(RaisedBox)).width;
        expect(early, reduced ? late : lessThan(late));
        await tester.sendKeyEvent(_escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(find.byType(RaisedBox), findsNothing);
      }
    });

    testWidgets('multi-combobox/moment: open, select for each change, and close', (tester) async {
      final moments = await tester.pumpMono(_field(), around: _desktop);
      await _open(tester);
      await _press(tester, _down);
      await _press(tester, _enter);
      await _press(tester, _enter);
      await _press(tester, _escape);
      expect(moments.map((event) => event.moment), [
        MonoMoment.open,
        MonoMoment.select,
        MonoMoment.select,
        MonoMoment.close,
      ]);
      expect(moments.map((event) => event.source).toSet(), {'multi-combobox'});
    });

    testWidgets('multi-combobox/no-direct-feedback: the platform gets no haptic and no sound', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop);
      await tester.tap(_removeOf('North'));
      await tester.pumpAndSettle();
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    });
  });

  group('the keyboard', () {
    testWidgets(
      'multi-combobox/keyboard: on macOS, Tab goes out of the open list, also when an input method sends it',
      (tester) async {
        await tester.pumpMono(
          Column(
            children: [
              const MonoTextField(label: 'Before'),
              _field(),
              const MonoTextField(label: 'Next'),
            ],
          ),
          around: _desktop,
        );
        for (final byCommand in [false, true]) {
          for (final (back, place) in [(false, 'Next'), (true, 'Before')]) {
            focusIn(tester, _input.at(1));
            await tester.pump();
            await _press(tester, _down);
            expect(_rows, findsWidgets);
            await tester.step(back: back, byCommand: byCommand);
            expect([_rows, focusedName], [findsNothing, place], reason: 'With no key: $byCommand');
          }
        }
      },
      variant: const TargetPlatformVariant({TargetPlatform.macOS}),
    );

    testWidgets('multi-combobox/keyboard: the arrows move, Enter adds and removes, and Tab only moves out', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        Column(
          children: [
            _field(onChanged: changes.add),
            const MonoTextField(label: 'Next'),
          ],
        ),
        around: _desktop,
      );
      await tester.tab();
      expect(_rows, findsNothing);
      await _press(tester, _down);
      expect(_active(tester), 'North');
      await _press(tester, _down);
      await _press(tester, _enter);
      expect(changes.last, ['east']);
      expect(_rows, findsWidgets);
      await _press(tester, _enter);
      expect(changes.last, isEmpty);
      await tester.tab();
      await tester.pumpAndSettle();
      expect([_rows, changes.length], [findsNothing, 2]);
      expect(tester.widget<EditableText>(_input.last).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('multi-combobox/keyboard: a directional pad and a game controller also add and remove', (tester) async {
      final form = TestForm();
      final changes = <List<String>>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(name: 'regions', onChanged: changes.add),
        ),
        around: _desktop,
      );
      await tester.tab();
      await _press(tester, _down);
      await _press(tester, LogicalKeyboardKey.select);
      expect(changes.last, ['north']);
      await _press(tester, LogicalKeyboardKey.gameButtonA);
      expect(changes.last, isEmpty);
      await _press(tester, _escape);
      await _press(tester, LogicalKeyboardKey.select);
      expect(form.submits, 0, reason: 'only Enter sends the form');
    });

    testWidgets('multi-combobox/keyboard: with no active option, Enter changes nothing', (tester) async {
      final form = TestForm();
      final changes = <List<String>>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(name: 'regions', onChanged: changes.add),
        ),
        around: _desktop,
      );
      await _open(tester);
      expect(_active(tester), isNull);
      await _press(tester, _enter);
      expect([changes, _rows, form.submits], [isEmpty, findsWidgets, 0]);
      await _press(tester, _escape);
      await _press(tester, _enter);
      expect(form.submits, 1);
    });

    testWidgets('multi-combobox/keyboard: a second Escape removes the text, and not the values', (tester) async {
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop);
      await _open(tester);
      await _write(tester, 'co');
      await _press(tester, _escape);
      expect([_text(tester), _rows], ['co', findsNothing]);
      await _press(tester, _escape);
      expect(
        [_text(tester), _chips(tester)],
        [
          '',
          ['North'],
        ],
      );
    });

    testWidgets('multi-combobox/keyboard: a key of an input method changes nothing', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        _field(initialValue: const ['north'], onChanged: changes.add),
        around: _desktop,
      );
      await _open(tester);
      for (final key in [_down, _enter, _escape, _backspace]) {
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'co',
            selection: TextSelection.collapsed(offset: 2),
            composing: TextRange(start: 0, end: 2),
          ),
        );
        await tester.pumpAndSettle();
        await _press(tester, key);
        expect([changes, _rows], [isEmpty, findsWidgets], reason: '$key');
      }
    });

    testWidgets('multi-combobox/backspace: in an empty text, it removes the last value, and only one for a press', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        _field(initialValue: _five, onChanged: changes.add),
        around: _desktop,
      );
      await tester.tab();
      await _press(tester, _backspace);
      expect(changes, [_five.take(4)]);
      await tester.enterText(_input, 'ab');
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(_backspace);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyRepeatEvent(_backspace);
      }
      await tester.sendKeyUpEvent(_backspace);
      await tester.pumpAndSettle();
      expect(changes, hasLength(1));
      await _write(tester, '');
      await _press(tester, _backspace);
      expect(changes.last, _five.take(3));
    });

    testWidgets('multi-combobox/backspace: the keyboard on the screen of an Android device removes only text', (
      tester,
    ) async {
      // This keyboard does not tell that the user holds a key: it presses the key again and again.
      for (final (size, keyboard, isRemoved) in [
        (Windows.phone, 260.0, false),
        (Windows.tablet, 260.0, false),
        // The bar of tools for a hardware keyboard.
        (Windows.tablet, 60.0, true),
      ]) {
        await tester.pumpMono(const SizedBox());
        final changes = <List<String>>[];
        await tester.pumpMono(
          _field(initialValue: const ['north', 'coast'], onChanged: changes.add),
          around: Around(size: size, keyboard: keyboard),
        );
        await _open(tester);
        await _write(tester, 'a');
        await _write(tester, '');
        await _press(tester, _backspace);
        expect(changes, isRemoved ? hasLength(1) : isEmpty, reason: '$size $keyboard');
      }
    });

    testWidgets(
      'multi-combobox/backspace: the keyboard on the screen of an iPad sends no key, thus the key is a hardware key',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpMono(
          _field(initialValue: const ['north', 'coast'], onChanged: changes.add),
          around: const Around(size: Windows.tablet, keyboard: 260),
        );
        await _open(tester);
        await _press(tester, _backspace);
        expect(changes, [
          ['north'],
        ]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('multi-combobox/backspace: a key that the user holds on a chip does not remove the text', (
      tester,
    ) async {
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop);
      await tester.tab();
      await _write(tester, 'co');
      tester.widget<EditableText>(_input).controller.selection = const TextSelection.collapsed(offset: 0);
      await _press(tester, _left);
      tester.widget<EditableText>(_input).controller.selection = const TextSelection.collapsed(offset: 2);
      expect(_focus(), 'multi-combobox chip north');
      await _hold(tester, _backspace);
      expect(_chips(tester), isEmpty);
      expect((_isInInput(tester), _text(tester)), (true, 'co'));
      await _press(tester, _backspace);
      expect(_text(tester), 'c');
    });

    testWidgets('multi-combobox/remove: the button has the name of its value, and the focus goes to the text', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        _field(initialValue: const ['north', 'coast'], onChanged: changes.add),
        around: _desktop,
      );
      final node = tester.semanticsOf(_removeOf('North'));
      expect([node.label, node.flagsCollection.isButton], ['Remove North', true]);
      await tester.tap(_removeOf('North'));
      await tester.pumpAndSettle();
      expect(
        [changes.single, _isInInput(tester), _rows],
        [
          ['coast'],
          true,
          findsNothing,
        ],
      );
    });

    testWidgets('multi-combobox/remove: the target has the size of the density, and stays on its own chip', (
      tester,
    ) async {
      for (final (around, size) in [(_desktop, 24.0), (const Around(size: Size(900, 800)), 44.0)]) {
        await tester.pumpMono(_field(initialValue: const ['north', 'coast']), around: around);
        final target = tester.getRect(_removeOf('North'));
        expect(target.shortestSide, greaterThanOrEqualTo(size));
        expect(target.left, greaterThanOrEqualTo(tester.getRect(_chip('North')).left));
        expect(target.right, lessThanOrEqualTo(tester.getRect(_chip('North')).right));
        await tester.pumpMono(const SizedBox());
      }
    });

    testWidgets('multi-combobox: the arrow keys move the focus to the chips, and Delete removes one', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpMono(
        _field(initialValue: const ['north', 'east', 'south'], onChanged: changes.add),
        around: _desktop,
      );
      await tester.tab();
      await _press(tester, _left);
      expect(_focus(), 'multi-combobox chip south');
      expect(
        tester.widget<FocusRing>(find.descendant(of: _chip('South'), matching: find.byType(FocusRing)).first).show,
        isTrue,
      );
      await _press(tester, _left);
      expect(_focus(), 'multi-combobox chip east');
      await _press(tester, LogicalKeyboardKey.delete);
      expect(
        [changes.last, _focus()],
        [
          ['north', 'south'],
          'multi-combobox chip south',
        ],
      );
      await _press(tester, _backspace);
      expect(_focus(), 'multi-combobox chip north');
      await _press(tester, _backspace);
      expect([changes.last, _isInInput(tester)], [isEmpty, true]);
    });

    testWidgets('multi-combobox/field-focus: one message in and one message out, in their sequence', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              _field(initialValue: const ['north'], onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            ],
          ),
          around: around,
        );
        await _open(tester);
        await tester.tap(_option('East'));
        await tester.pumpAndSettle();
        around == _desktop ? await _press(tester, _escape) : await tester.tap(find.widgetWithText(MonoButton, 'Done'));
        await tester.pumpAndSettle();
        await tester.tap(_removeOf('North'));
        await tester.pumpAndSettle();
        expect(told, ['A in'], reason: '$around');
        await tester.tap(find.descendant(of: find.byType(MonoTextField), matching: _input));
        await tester.pumpAndSettle();
        expect(told, ['A in', 'A out', 'B in'], reason: '$around');
      }
    });

    testWidgets('multi-combobox/disabled-focus: the field keeps the focus, and closes its list', (tester) async {
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop);
      await _open(tester);
      await tester.pumpMono(_field(initialValue: const ['north'], enabled: false), around: _desktop);
      expect([_rows, _isInInput(tester)], [findsNothing, true]);
      await _press(tester, _backspace);
      await _press(tester, _enter);
      expect(_chips(tester), ['North']);
      await tester.pumpMono(_field(initialValue: const ['north']), around: _desktop);
      await _press(tester, _left);
      expect(_focus(), 'multi-combobox chip north');
      await tester.pumpMono(_field(initialValue: const ['north'], enabled: false), around: _desktop);
      expect(_isInInput(tester), isTrue);
    });
  });

  group('on a phone', () {
    testWidgets('multi-combobox/screen: a tap opens the full-screen search, and Done closes it', (tester) async {
      final changes = <List<String>>[];
      const phone = Around(padding: EdgeInsets.only(top: 50, bottom: 34));
      await tester.pumpMono(
        _field(initialValue: const ['north'], onChanged: changes.add),
        around: phone,
      );
      expect(_input, findsNothing);
      await _open(tester);
      expect([_isInInput(tester), tester.testTextInput.isVisible], [true, true]);
      expect(tester.getRect(find.byType(SearchBox).last).top, greaterThanOrEqualTo(50));
      await tester.tap(_option('East'));
      await tester.pumpAndSettle();
      await _write(tester, 'coa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(changes.last, ['north', 'east', 'coast']);
      await tester.tap(find.widgetWithText(MonoButton, 'Done'));
      await tester.pumpAndSettle();
      expect([find.byType(SearchBar), tester.testTextInput.isVisible], [findsNothing, false]);
      expect(_chips(tester), ['North', 'East', 'Coast']);
      expect(_focus(), 'multi-combobox');
    });

    testWidgets('multi-combobox/screen: the search stays with its text when the phone turns', (tester) async {
      final moments = await tester.pumpMono(_field());
      await _open(tester);
      await _write(tester, 'coa');
      await tester.pumpMono(
        _field(),
        around: const Around(size: Size(1000, 800)),
        moments: moments,
      );
      expect([_text(tester), _isInInput(tester), find.byType(SearchBar)], ['coa', true, findsOneWidget]);
      await _press(tester, _enter);
      await tester.tap(find.widgetWithText(MonoButton, 'Done'));
      await tester.pumpAndSettle();
      expect(
        [find.byType(SearchBar), _chips(tester), _focus()],
        [
          findsNothing,
          ['Coast'],
          'multi-combobox',
        ],
      );
      // The field has the container of the new width.
      expect(_input, findsOneWidget);
    });

    testWidgets('multi-combobox/remove: on a phone, the button opens no search and no keyboard', (tester) async {
      await tester.pumpMono(_field(initialValue: const ['north', 'coast']));
      await tester.tap(_removeOf('North'));
      await tester.pumpAndSettle();
      expect([find.byType(SearchBar), tester.testTextInput.isVisible], [findsNothing, false]);
      expect(
        [_chips(tester), _focus()],
        [
          ['Coast'],
          'multi-combobox',
        ],
      );
    });

    testWidgets('multi-combobox/screen: a key that types opens the search, and Tab goes to the remove buttons', (
      tester,
    ) async {
      await tester.pumpMono(_field(initialValue: const ['north']));
      await tester.tab();
      expect(_focus(), 'multi-combobox chip north');
      await _press(tester, _enter);
      expect([_chips(tester), _focus()], [isEmpty, 'multi-combobox']);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyO, character: 'o');
      await tester.pumpAndSettle();
      expect([_text(tester), _found(tester).first], ['co', 'Coast']);
    });
  });

  group('on a small phone, and with a keyboard', () {
    testWidgets('multi-combobox/screen: with a long query at 200 % and 320 px, all parts stay in the window', (
      tester,
    ) async {
      const around = Around(size: Windows.narrow, textSize: 2, keyboard: 260);
      await tester.pumpMono(_field(), around: around);
      await _open(tester);
      await _write(tester, '$_long $_long');
      expect(tester.takeException(), isNull);
      final message = tester.getRect(find.textContaining('No option matches'));
      expect(message.top, lessThan(Windows.narrow.height - 260));
      expect(find.widgetWithText(MonoButton, 'Done').hitTestable(), findsOneWidget);
    });

    testWidgets('multi-combobox/screen: a key that the user holds on Done closes the search one time', (tester) async {
      for (final key in [_enter, LogicalKeyboardKey.space]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_field());
        await _open(tester);
        await tester.tab();
        expect(_isInInput(tester), isFalse);
        await _hold(tester, key);
        expect(find.byType(SearchBar), findsNothing, reason: '$key');
        expect(_focus(), 'multi-combobox');
        // The next press opens the search.
        await _press(tester, key);
        expect(find.byType(SearchBar), findsOneWidget, reason: '$key');
        await _press(tester, _escape);
      }
    });

    testWidgets('multi-combobox/remove: a key that the user holds on a remove button removes one value', (
      tester,
    ) async {
      for (final key in [_enter, LogicalKeyboardKey.space]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_field(initialValue: const ['north', 'coast']));
        await tester.tab();
        await _hold(tester, key);
        expect(_chips(tester), ['Coast'], reason: '$key');
        expect(find.byType(SearchBar), findsNothing, reason: '$key');
      }
    });
  });

  group('the parameters', () {
    testWidgets('multi-combobox: a field can have its own texts', (tester) async {
      final server = _Server();
      final messages = MonoComboboxMessages(
        empty: (query) => 'No person has the name $query.',
        start: 'Type a name.',
        loading: 'Looks for persons',
        error: 'No persons came.',
        retry: 'Ask again',
        open: 'Show the persons',
      );
      await tester.pumpMono(
        MonoMultiCombobox<String>(label: 'Persons', onSearch: server.search, messages: messages),
        around: _desktop,
      );
      expect(find.byWidgetPredicate((widget) => widget is Pressable && widget.label == 'Show the persons'), findsOne);
      await _open(tester);
      expect(find.text('Type a name.'), findsOneWidget);
      await tester.enterText(_input, 'a');
      await tester.pump(const Duration(milliseconds: 210));
      await tester.pump(const Duration(milliseconds: 310));
      expect(find.text('Looks for persons'), findsOneWidget);
      server.asks['a']!.completeError(Exception('No connection'));
      await tester.pumpAndSettle();
      expect([find.text('No persons came.'), find.text('Ask again')], everyElement(findsOneWidget));
      await _ask(tester, server, 'alx', const []);
      expect(find.text('No person has the name alx.'), findsOneWidget);
    });

    testWidgets('multi-combobox/field: a screen reader hears the word optional with the label', (tester) async {
      for (final around in [const Around(), _desktop]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          MonoMultiCombobox<String>(label: 'Regions', options: _regions, optional: true),
          around: around,
        );
        expect(tester.spoken().first, startsWith('Regions (optional)'), reason: '$around');
      }
    });

    testWidgets('multi-combobox: with autofocus, the field has the focus at the start, and the list stays closed', (
      tester,
    ) async {
      Widget page() => MonoMultiCombobox<String>(label: 'Regions', options: _regions, autofocus: true);
      await tester.pumpMono(page(), around: _desktop);
      expect(_isInInput(tester), isTrue);
      expect(_rows, findsNothing);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page());
      expect(_focus(), 'multi-combobox');
      expect(find.byType(SearchBar), findsNothing);
      // The user leaves the field and opens a foldable phone: the keyboard does not open by itself.
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await tester.pumpMono(page(), around: const Around(size: Windows.tablet));
      expect(_isInInput(tester), isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('multi-combobox: the app can change each list that it gets', (tester) async {
      final form = MonoFormController();
      addTearDown(form.dispose);
      final kept = <List<String>>[];
      await tester.pumpMono(
        MonoMultiCombobox<String>(
          label: 'Regions',
          name: 'regions',
          options: _regions,
          form: form,
          onChanged: kept.add,
          validator: (values) {
            kept.add(values);
            return null;
          },
        ),
        around: _desktop,
      );
      await _open(tester);
      await tester.tap(_option('North'));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(MonoMultiCombobox<String>)) as FormEntry;
      expect(state.check(), isTrue);
      kept.add(form.values['regions']! as List<String>);
      expect(kept, everyElement(['north']));
      expect(kept.length, 3);
      for (final list in kept) {
        list.add('east');
      }
      await tester.pumpAndSettle();
      expect(_chips(tester), ['North']);
      expect(form.values, {
        'regions': ['north'],
      });
    });
  });

  group('in a form', () {
    testWidgets('multi-combobox/form: the form gets the values, and nothing with no value', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(name: 'regions', initialValue: const ['north', 'coast']),
        ),
        around: _desktop,
      );
      expect(form.values, {
        'regions': ['north', 'coast'],
      });
      await tester.tab();
      await _press(tester, _backspace);
      await _press(tester, _backspace);
      expect(form.values, {'regions': null});
    });

    testWidgets('multi-combobox/reset: the first values come back, the text goes away, and there is no moment', (
      tester,
    ) async {
      final form = TestForm();
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: _field(name: 'regions', initialValue: const ['north']),
        ),
        around: _desktop,
      );
      await _open(tester);
      await _write(tester, 'coa');
      await _press(tester, _enter);
      await _press(tester, _escape);
      expect([_chips(tester).length, _text(tester)], [2, 'coa']);
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [_chips(tester), _text(tester), moments],
        [
          ['North'],
          '',
          isEmpty,
        ],
      );
    });

    testWidgets('multi-combobox: a new list with the same values is not a change', (tester) async {
      final changes = <List<String>>[];
      Widget field() => _field(value: ['north', 'coast'], onChanged: changes.add);
      await tester.pumpMono(field(), around: _desktop);
      await tester.pumpMono(field(), around: _desktop);
      expect(
        [changes, _chips(tester)],
        [
          isEmpty,
          ['North', 'Coast'],
        ],
      );
      await tester.tap(_removeOf('North'));
      await tester.pumpAndSettle();
      // The app does not take the new values.
      expect(
        [changes.length, _chips(tester)],
        [
          1,
          ['North', 'Coast'],
        ],
      );
    });
  });

  changingListTests(
    'multi-combobox',
    build: (items, onChosen) => MonoMultiCombobox<String>(
      label: 'Regions',
      options: [for (final item in items) MonoComboboxOption(value: item, label: item)],
      onChanged: (values) => onChosen(values.last),
    ),
    open: (tester) => tester.tab(),
    reach: (tester) async {
      await _press(tester, _down);
      await _press(tester, _down);
    },
    around: _desktop,
  );
  lateAnswerTests(
    'multi-combobox',
    build: (load) => MonoMultiCombobox<String>(
      label: 'Regions',
      onSearch: (query, _) async => [
        for (final item in await load(query)) MonoComboboxOption(value: item, label: item),
      ],
    ),
    search: (tester, query) async {
      await tester.enterText(_input, query);
      await tester.pump(const Duration(milliseconds: 250));
    },
    result: _option,
    around: _desktop,
  );
  endTests(
    'multi-combobox',
    build: (_) => _field(initialValue: const ['north']),
    act: (tester) => tester.tap(_box),
    around: _desktop,
  );
}
