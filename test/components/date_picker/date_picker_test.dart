import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/clock.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';
import 'package:monorithm_ui/src/components/date_picker/calendar.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../common/common_tests.dart';

// n/a date-picker/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a date-picker/early-text: only for the web. The program runs before the user can type.
// n/a date-picker/tv: only for a TV.
// n/a date-picker/car: only for a car display.
// n/a date-picker/watch: only for a watch.
// n/a date-picker/xr: only for a headset.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _british = Locale('en', 'GB');
const _saved = MonoDate(2026, 10, 14);
const _today = MonoDate(2026, 10, 28);

MonoDatePicker _picker({
  Key? key,
  String label = 'Delivery date',
  MonoDate? value,
  MonoDate? initialValue,
  ValueChanged<MonoDate?>? onChanged,
  MonoDate? min,
  MonoDate? max,
  bool Function(MonoDate)? isDateUnavailable,
  Locale locale = _british,
  int? firstDay,
  MonoCalendar calendar = MonoCalendar.gregorian,
  String? help,
  String? error,
  String? disabledReason,
  bool enabled = true,
  bool isRequired = false,
  String? name,
  Iterable<String>? autofillHints,
  ValueChanged<bool>? onFocusChange,
  ValueChanged<bool>? onOpenChanged,
}) => MonoDatePicker(
  key: key,
  label: label,
  today: _today,
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  min: min,
  max: max,
  isDateUnavailable: isDateUnavailable,
  locale: locale,
  firstDay: firstDay,
  calendar: calendar,
  help: help,
  error: error,
  disabledReason: disabledReason,
  enabled: enabled,
  isRequired: isRequired,
  name: name,
  autofillHints: autofillHints,
  onFocusChange: onFocusChange,
  onOpenChanged: onOpenChanged,
);

final Finder _input = find.byType(EditableText).first;
final Finder _button = find.byType(SearchBoxButton).first;
final Finder _calendar = find.byType(Calendar);

const _down = LogicalKeyboardKey.arrowDown;
const _up = LogicalKeyboardKey.arrowUp;
const _left = LogicalKeyboardKey.arrowLeft;
const _right = LogicalKeyboardKey.arrowRight;
const _enter = LogicalKeyboardKey.enter;
const _escape = LogicalKeyboardKey.escape;
const _tab = LogicalKeyboardKey.tab;

Finder _labelled(String label) =>
    find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.label == label);

/// A day of the calendar.
Finder _day(String name) => find.descendant(of: _calendar, matching: _labelled(name));

String _text(WidgetTester tester) => tester.widget<EditableText>(_input).controller.text;
bool _inputHasFocus(WidgetTester tester) => tester.widget<EditableText>(_input).focusNode.hasPrimaryFocus;

/// The day that gets the keys.
String? _active(WidgetTester tester) => tester
    .widgetList<Semantics>(find.descendant(of: _calendar, matching: find.byType(Semantics)))
    .where((widget) => widget.properties.focused != null)
    .where((widget) => widget.properties.button ?? false)
    .where((widget) => RegExp(r'\d{4}').hasMatch(widget.properties.label ?? ''))
    .map((widget) => widget.properties.label)
    .firstOrNull;
BoxDecoration _box(WidgetTester tester) => tester.widget<SmoothBox>(find.byType(SmoothBox).first).decoration;
Color _line(WidgetTester tester) => (_box(tester).border! as Border).top.color;
MonoIconButton _turn(WidgetTester tester, String label) => tester.widget(_turnButton(label));
Finder _turnButton(String label) =>
    find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == label);
BoxDecoration _dayLook(WidgetTester tester, String name) =>
    tester.widget<DecoratedBox>(find.descendant(of: _day(name), matching: find.byType(DecoratedBox)).last).decoration
        as BoxDecoration;

/// The days that the calendar shows as selected.
List<String> _selected(WidgetTester tester) => [
  for (final widget in tester.widgetList<Semantics>(find.descendant(of: _calendar, matching: find.byType(Semantics))))
    if (widget.properties.selected ?? false) widget.properties.label!,
];

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_button);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(_input, text);
  await tester.pump();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
  await tester.pumpAndSettle();
}

/// Moves the focus out of the field.
Future<void> _leave(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// A Gregorian calendar of the app. Each object is different.
class _OwnCalendar extends MonoCalendar {
  _OwnCalendar(this.id);

  final int id;

  @override
  MonoCalendarDay dayOf(MonoDate date) => MonoCalendar.gregorian.dayOf(date);

  @override
  MonoDate? startOf(int year, int month) => MonoCalendar.gregorian.startOf(year, month);
}

/// A calendar with no month numbers in use.
class _NoNumbers extends MonoCalendar {
  const _NoNumbers();

  @override
  MonoCalendarDay dayOf(MonoDate date) => MonoCalendar.gregorian.dayOf(date);

  @override
  MonoDate? startOf(int year, int month) => MonoCalendar.gregorian.startOf(year, month);

  @override
  bool get hasMonthNumbers => false;
}

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => _picker(label: _long, help: _long),
    'value': (_) => _picker(initialValue: _saved),
    'error': (_) => _picker(initialValue: _saved, error: _long),
    'disabled': (_) => _picker(initialValue: _saved, enabled: false, disabledReason: _long),
  };
  sizeTests('date-picker', samples);
  targetTests('date-picker', samples);
  contrastTests('date-picker', {...samples}..remove('disabled'));
  backTests('date-picker', page: (_) => _picker(), open: _open, surface: () => _calendar);
  endTests('date-picker', build: (_) => _picker(), act: (tester) => tester.tap(_button), around: _desktop);

  testWidgets('date-picker/disabled: the focus leaves the button of the calendar after the app disabled the field', (
    tester,
  ) async {
    Widget page({required bool enabled}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MonoDatePicker(label: 'Date', enabled: enabled, today: const MonoDate(2026, 12, 27)),
        MonoButton(onPressed: () {}, child: const Text('Next')),
      ],
    );
    const around = Around(size: Size(1280, 800), density: MonoDensity.pointer);
    bool isAt(String label) => FocusManager.instance.primaryFocus?.debugLabel == label;
    await tester.pumpMono(page(enabled: true), around: around);
    for (var i = 0; i < 6 && !isAt('open the calendar'); i++) {
      await tester.tab();
    }
    expect(isAt('open the calendar'), isTrue);
    await tester.pumpMono(page(enabled: false), around: around);
    await tester.tab();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final next = Focus.of(tester.element(find.text('Next')));
    expect(next.hasPrimaryFocus, isTrue);
  });

  testWidgets('date-picker: a day builds again only when its look changes', (tester) async {
    int daysIn(List<Widget> built) => built
        .whereType<Pressable>()
        .where((day) => day.source == 'date-picker' && !day.canRequestFocus && !day.target)
        .length;
    await tester.pumpMono(_picker(initialValue: _saved));
    await tester.tap(_button);
    expect(daysIn(await tester.buildsAfter(() {})), 31);
    for (var frame = 0; frame < 6; frame++) {
      expect(daysIn(await tester.buildsAfter(() {})), lessThanOrEqualTo(1), reason: 'frame $frame');
    }
    await tester.pumpAndSettle();
    // The day before and the day after the key.
    await tester.sendKeyEvent(_right);
    expect(daysIn(await tester.buildsAfter(() {})), 2);
    // A different month has different days.
    await tester.tap(_turnButton('Next month'));
    expect(daysIn(await tester.buildsAfter(() {})), 30);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(_escape);
    for (var frame = 0; frame < 3; frame++) {
      expect(daysIn(await tester.buildsAfter(() {})), lessThanOrEqualTo(1), reason: 'close, frame $frame');
    }
    await tester.pumpAndSettle();
    expect(_calendar, findsNothing);
  });

  testWidgets('date-picker: an open calendar follows a change of the theme', (tester) async {
    Color? colorOf(String day) =>
        tester.widget<Text>(find.descendant(of: _calendar, matching: find.text(day)).first).style?.color;
    await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
    await _open(tester);
    final before = colorOf('9');
    await tester.pumpMono(
      _picker(initialValue: _saved),
      around: _desktop.copyWith(brightness: Brightness.light),
    );
    await tester.pumpAndSettle();
    expect(_calendar, findsOneWidget);
    expect(colorOf('9'), isNot(before));
    expect(colorOf('9'), tester.monoAt(_calendar).color.fg);
  });

  group('date-picker: the value', () {
    testWidgets('date-picker/value: one date in ISO 8601 for the form', (tester) async {
      final form = TestForm();
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(name: 'delivery', onChanged: changes.add),
        ),
      );
      expect(form.values, {'delivery': null});
      await _write(tester, '27/10/2026');
      expect(form.values, {'delivery': const MonoDate(2026, 10, 27)});
      expect(jsonEncode(form.values), '{"delivery":"2026-10-27"}');
      await _write(tester, '27/10/202');
      expect(form.values, {'delivery': null});
      await _write(tester, '');
      expect(changes, [const MonoDate(2026, 10, 27), null]);
    });

    testWidgets('date-picker/value: a new date of the app replaces the text of the user', (tester) async {
      await tester.pumpMono(_picker(value: _saved));
      expect(_text(tester), '14 Oct 2026');
      await tester.showKeyboard(_input);
      await _write(tester, 'next week');
      await tester.pumpMono(_picker(value: const MonoDate(2026, 11, 2)));
      await _leave(tester);
      expect(_text(tester), '2 Nov 2026');
      await tester.pumpMono(_picker());
      expect(_text(tester), '');
    });

    testWidgets('date-picker/value: during the typing, new limits change the value, and the text stays', (
      tester,
    ) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(_picker(onChanged: changes.add));
      await tester.showKeyboard(_input);
      await _write(tester, '5/10/2026');
      await tester.pumpMono(_picker(onChanged: changes.add, min: const MonoDate(2026, 10, 10)));
      await tester.pump();
      expect(_text(tester), '5/10/2026');
      await tester.pumpMono(_picker(onChanged: changes.add));
      await tester.pump();
      expect(_text(tester), '5/10/2026');
      expect(changes, [const MonoDate(2026, 10, 5), null, const MonoDate(2026, 10, 5)]);
    });

    testWidgets('date-picker/value: when new limits permit the date of the text, it is the value', (tester) async {
      final changes = <MonoDate?>[];
      Widget field({required MonoDate min, bool enabled = true}) =>
          _picker(onChanged: changes.add, min: min, enabled: enabled);
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 10)));
      await tester.showKeyboard(_input);
      await _write(tester, '5/10/2026');
      await _leave(tester);
      expect(find.text('Select 10 Oct 2026 or a later date'), findsOneWidget);
      // A disabled field changes nothing.
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 1), enabled: false));
      await tester.pumpAndSettle();
      expect([changes, _text(tester)], [isEmpty, '5/10/2026']);
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 1)));
      await tester.pumpAndSettle();
      expect(find.textContaining('a later date'), findsNothing);
      expect(
        [changes, _text(tester)],
        [
          [const MonoDate(2026, 10, 5)],
          '5 Oct 2026',
        ],
      );
    });

    testWidgets('date-picker/value: a date of the app that is not permitted stays, and the form sends it', (
      tester,
    ) async {
      final form = TestForm();
      Widget field(MonoDate? value, {MonoDate? min, MonoDate? max}) => FormScope(
        registry: form,
        child: _picker(name: 'delivery', value: value, min: min, max: max),
      );
      const min = MonoDate(2026, 10, 5);
      const max = MonoDate(2026, 10, 30);
      await tester.pumpMono(field(_saved, min: min, max: max));
      for (final day in [const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 31)]) {
        await tester.pumpMono(field(day, min: min, max: max));
        expect(
          [form.check(), form.values],
          [
            true,
            {'delivery': day},
          ],
        );
      }
      // A change of a limit that never permitted the date, and the first limits of the app.
      await tester.pumpMono(field(const MonoDate(2026, 10, 31), min: min, max: const MonoDate(2026, 10, 20)));
      expect(form.check(), isTrue);
      await tester.pumpMono(field(_saved));
      await tester.pumpMono(field(_saved, min: const MonoDate(2026, 10, 20)));
      expect(form.check(), isTrue);
    });

    testWidgets('date-picker/value, date-picker/not-permitted: a limit that moves past the date stops the form', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <MonoDate?>[];
      Widget field({required MonoDate min, String? error, bool enabled = true}) => FormScope(
        registry: form,
        child: _picker(
          name: 'delivery',
          initialValue: const MonoDate(2026, 10, 22),
          onChanged: changes.add,
          min: min,
          error: error,
          enabled: enabled,
        ),
      );
      const message = 'Select 25 Oct 2026 or a later date';
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 20)));
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 25)));
      await tester.pumpAndSettle();
      expect([_text(tester), find.text(message)], ['22 Oct 2026', findsNothing]);
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect([_text(tester), find.text(message)], ['22 Oct 2026', findsOneWidget]);
      // The error of the app is about this date: it comes first.
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 25), error: 'The end is before the start'));
      await tester.pumpAndSettle();
      expect([find.text('The end is before the start'), find.text(message)], [findsOneWidget, findsNothing]);
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 25), enabled: false));
      expect([find.text(message), form.check()], [findsNothing, true]);
      // The limits permit the date again.
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 21)));
      await tester.pumpAndSettle();
      expect([find.text(message), form.check(), changes], [findsNothing, true, isEmpty]);
    });

    testWidgets('date-picker/value: the last day of a stay stops the form when its first day moves past it', (
      tester,
    ) async {
      final form = TestForm();
      MonoDate? first = const MonoDate(2026, 10, 1);
      Widget stay() => FormScope(
        registry: form,
        child: StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _picker(label: 'Arrival', value: first, onChanged: (date) => set(() => first = date)),
              _picker(label: 'Departure', name: 'departure', initialValue: const MonoDate(2026, 10, 22), min: first),
            ],
          ),
        ),
      );
      const message = 'Select 25 Oct 2026 or a later date';
      await tester.pumpMono(stay(), around: _desktop);
      expect(form.check(), isTrue);
      await tester.showKeyboard(_input);
      // A part of a date gives no first day. Thus the last day has no limit for some time.
      await _write(tester, '25/1');
      expect(first, isNull);
      await _write(tester, '25/10/2026');
      await _leave(tester);
      expect([first, form.check()], [const MonoDate(2026, 10, 25), false]);
      await tester.pumpAndSettle();
      expect(
        [find.text(message), form.values],
        [findsOneWidget, containsPair('departure', const MonoDate(2026, 10, 22))],
      );
    });

    testWidgets('date-picker/value: each new limit stops the form for a date that the user selected', (tester) async {
      final form = TestForm();
      Widget field({MonoDate? min, bool Function(MonoDate)? isDateUnavailable}) => FormScope(
        registry: form,
        child: _picker(
          key: const ValueKey('field'),
          name: 'delivery',
          initialValue: _saved,
          min: min,
          isDateUnavailable: isDateUnavailable,
        ),
      );
      await tester.pumpMono(field());
      await tester.showKeyboard(_input);
      await _write(tester, '15/10/2026');
      await _leave(tester);
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 20)));
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Select 20 Oct 2026 or a later date'), findsOneWidget);
      // The limit moves again, and the error tells its new day.
      await tester.pumpMono(field(min: const MonoDate(2026, 10, 21)));
      await tester.pumpAndSettle();
      expect(find.text('Select 21 Oct 2026 or a later date'), findsOneWidget);
      // A saved date that the user selects again is a date of the user.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(field());
      await _open(tester);
      await _press(tester, _enter);
      expect(_calendar, findsNothing);
      await tester.pumpMono(field(isDateUnavailable: (date) => date == _saved));
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('This date is not available. Select a different date'), findsOneWidget);
    });
  });

  group('date-picker: the text', () {
    testWidgets('date-picker/format: the month as a word at rest, and the sequence as the placeholder', (tester) async {
      await tester.pumpMono(_picker());
      expect(find.text('DD/MM/YYYY'), findsOneWidget);
      await tester.showKeyboard(_input);
      await _write(tester, '7.10.2026');
      expect(_text(tester), '7.10.2026');
      await _leave(tester);
      expect(_text(tester), '7 Oct 2026');
      await tester.pumpMono(_picker(key: UniqueKey(), initialValue: _saved, locale: const Locale('fi')));
      expect(_text(tester), '14. lokakuuta 2026');
    });

    testWidgets('date-picker/not-permitted: the error tells the correction after the user moves away', (tester) async {
      await tester.pumpMono(
        _picker(
          min: const MonoDate(2026, 10, 12),
          max: const MonoDate(2026, 11, 20),
          isDateUnavailable: (date) => date.weekday > DateTime.friday,
        ),
      );
      for (final (typed, message) in [
        ('tomorrow', 'Type the date as DD/MM/YYYY'),
        ('11/10/2026', 'Select 12 Oct 2026 or a later date'),
        ('21/11/2026', 'Select 20 Nov 2026 or an earlier date'),
        ('17/10/2026', 'This date is not available. Select a different date'),
      ]) {
        await tester.showKeyboard(_input);
        await _write(tester, typed);
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing, reason: typed);
        await _leave(tester);
        expect([find.text(message), _text(tester)], [findsOneWidget, typed], reason: typed);
      }
      // A correct date removes the error at once.
      await _write(tester, '16/10/2026');
      await tester.pumpAndSettle();
      expect(find.textContaining('not available'), findsNothing);
    });

    testWidgets('date-picker/not-permitted: the form does not send, and the field gets the focus', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(name: 'delivery'),
        ),
        around: _desktop,
      );
      await _write(tester, '31/02/2026');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Type the date as DD/MM/YYYY'), findsOneWidget);
      expect(form.check(), isFalse);
      form.fields.single.takeFocus();
      await tester.pump();
      expect(_inputHasFocus(tester), isTrue);
      await _write(tester, '');
      expect(form.check(), isTrue);
    });

    testWidgets('date-picker/not-permitted, date-picker/error: the error of the app is not for a wrong text', (
      tester,
    ) async {
      const error = 'Select a date after 27 October';
      await tester.pumpMono(_picker(initialValue: _saved, error: error));
      expect(find.text(error), findsOneWidget);
      await tester.showKeyboard(_input);
      await _write(tester, '14 O');
      await tester.pumpAndSettle();
      expect(find.text(error), findsNothing);
      await _write(tester, '14 Oct 2026');
      await tester.pumpAndSettle();
      // The next correct date does not bring it back at a key.
      expect(find.text(error), findsNothing);
      await _leave(tester);
      expect(find.text(error), findsOneWidget);
    });

    testWidgets('date-picker/not-permitted, date-picker/error: a wrong text stays, also when the app keeps its date', (
      tester,
    ) async {
      const error = 'Select a date after 27 October';
      const wrong = 'Type the date as DD/MM/YYYY';
      final form = TestForm();
      Widget field(MonoDate date, {bool enabled = true}) => FormScope(
        registry: form,
        child: _picker(value: date, error: error, enabled: enabled, name: 'delivery'),
      );
      Future<void> type() async {
        await tester.showKeyboard(_input);
        await _write(tester, '31/02/2026');
        await tester.pumpAndSettle();
        expect([find.text(error), find.text(wrong)], everyElement(findsNothing));
        await _leave(tester);
        expect([_text(tester), find.text(wrong), find.text(error)], ['31/02/2026', findsOneWidget, findsNothing]);
        expect(form.check(), isFalse);
      }

      await tester.pumpMono(field(_saved));
      await type();
      // A new date of the app takes the place of the text, and the error of the app comes back.
      await tester.pumpMono(field(const MonoDate(2026, 10, 20)));
      await tester.pumpAndSettle();
      expect([_text(tester), find.text(wrong), find.text(error)], ['20 Oct 2026', findsNothing, findsOneWidget]);
      // A disabled field shows no error, thus it shows the date of the app.
      await type();
      await tester.pumpMono(field(const MonoDate(2026, 10, 20), enabled: false));
      await tester.pumpAndSettle();
      expect([_text(tester), find.text(wrong)], ['20 Oct 2026', findsNothing]);
      await tester.pumpMono(field(const MonoDate(2026, 10, 20)));
      await tester.pumpAndSettle();
      expect([_text(tester), find.text(wrong), find.text(error)], ['20 Oct 2026', findsNothing, findsOneWidget]);
    });

    testWidgets('date-picker/value: an app that keeps its date gets the date of each text one time', (tester) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, set) => _picker(
            value: _saved,
            min: const MonoDate(2026, 10, 1),
            // The app makes its calendar again in each build.
            calendar: _OwnCalendar(changes.length),
            onChanged: (date) => set(() => changes.add(date)),
          ),
        ),
      );
      await tester.showKeyboard(_input);
      for (final (text, date, rest) in [
        ('5/10/2026', const MonoDate(2026, 10, 5), '14 Oct 2026'),
        ('5/9/2026', null, '5/9/2026'),
        ('31/02/2026', null, '31/02/2026'),
      ]) {
        changes.clear();
        await _write(tester, text);
        // The app builds the field again at each call.
        await tester.pumpAndSettle();
        await _leave(tester);
        expect(
          [changes, _text(tester)],
          [
            [date],
            rest,
          ],
        );
        await tester.showKeyboard(_input);
      }
    });

    testWidgets('date-picker/value: a date that the app keeps after a text of the user is a date of the app', (
      tester,
    ) async {
      final form = TestForm();
      Widget field({bool Function(MonoDate)? isDateUnavailable}) => FormScope(
        registry: form,
        child: _picker(name: 'delivery', value: _saved, isDateUnavailable: isDateUnavailable),
      );
      await tester.pumpMono(field());
      await tester.showKeyboard(_input);
      await _write(tester, '5/10/2026');
      await _leave(tester);
      // The app gives its days that are not available after its date, thus the form sends the date.
      await tester.pumpMono(field(isDateUnavailable: (date) => date == _saved));
      expect(
        [form.check(), form.values],
        [
          true,
          {'delivery': const MonoDate(2026, 10, 14)},
        ],
      );
    });

    testWidgets('date-picker/value: after new limits permit the date of a text at rest, it is a date at rest', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <MonoDate?>[];
      Widget field(int min) => FormScope(
        registry: form,
        child: _picker(min: MonoDate(2026, 10, min), onChanged: changes.add),
      );
      await tester.pumpMono(field(10));
      await tester.showKeyboard(_input);
      await _write(tester, '5/10/2026');
      await _leave(tester);
      expect([_text(tester), changes], ['5/10/2026', isEmpty]);
      await tester.pumpMono(field(1));
      await tester.pumpAndSettle();
      expect(
        [_text(tester), changes],
        [
          '5 Oct 2026',
          [const MonoDate(2026, 10, 5)],
        ],
      );
      // The next limit does not take the date away: the form examines it.
      await tester.pumpMono(field(8));
      await tester.pumpAndSettle();
      expect(
        [_text(tester), changes],
        [
          '5 Oct 2026',
          [const MonoDate(2026, 10, 5)],
        ],
      );
      expect(form.check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Select 8 Oct 2026 or a later date'), findsOneWidget);
    });

    testWidgets('date-picker/typed: in an input method, Enter and the down arrow select only characters', (
      tester,
    ) async {
      await tester.pumpMono(_picker(), around: _desktop);
      await tester.showKeyboard(_input);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '2026\u5e74',
          selection: TextSelection.collapsed(offset: 5),
          composing: TextRange(start: 0, end: 5),
        ),
      );
      await tester.pump();
      await _press(tester, _down);
      await _press(tester, _enter);
      expect([_calendar, find.textContaining('Type the date')], [findsNothing, findsNothing]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('date-picker/typed: each keyboard has letters for the month as a word', (tester) async {
      TextInputType keyboard() => tester.widget<EditableText>(_input).keyboardType;
      await tester.pumpMono(_picker());
      // The keyboard for a date starts with digits. Only on iOS, it also has letters.
      final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
      expect(keyboard(), isIOS ? TextInputType.datetime : TextInputType.text);
      await tester.pumpMono(_picker(calendar: const _NoNumbers()));
      expect(keyboard(), TextInputType.text);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    testWidgets('date-picker/autofill: the hint of the app, and the date of an autofill', (tester) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(_picker(autofillHints: const [AutofillHints.birthday], onChanged: changes.add));
      expect(tester.widget<EditableText>(_input).autofillHints, [AutofillHints.birthday]);
      await tester.showKeyboard(_input);
      await _write(tester, '1990-05-04');
      expect(changes, [const MonoDate(1990, 5, 4)]);
    });
  });

  group('date-picker: the calendar', () {
    testWidgets('date-picker/role, date-picker/day: a text field, a dialog, and a grid with its month', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_picker(initialValue: const MonoDate(2026, 10, 27)), around: _desktop);
      final field = tester.getSemantics(_input);
      expect([field.flagsCollection.isTextField, field.label], [true, contains('Delivery date')]);
      final button = tester.getSemantics(_button);
      expect([button.label, button.flagsCollection.isButton], ['Open the calendar, Delivery date', true]);
      expect('${button.getSemanticsData().flagsCollection.isExpanded}', contains('False'));
      await _open(tester);
      final dialog = tester.widgetList<Semantics>(find.ancestor(of: _calendar, matching: _labelled('Delivery date')));
      expect(dialog.any((widget) => widget.properties.scopesRoute ?? false), isTrue);
      expect(_labelled('October 2026'), findsNWidgets(2));
      final selected = tester.getSemantics(_day('27 October 2026'));
      expect([selected.flagsCollection.isButton, '${selected.flagsCollection.isSelected}'], [true, contains('True')]);
      // The name is the full date. The day of the week is next to it.
      expect(selected.value, 'Tuesday');
      final today = tester.getSemantics(_day('28 October 2026, today'));
      expect('${today.flagsCollection.isSelected}', contains('False'));
      expect(_day('1 November 2026'), findsNothing);
      // A screen reader hears the full names of the days of the week.
      expect(find.bySemanticsLabel('Monday'), findsOneWidget);
      tester.semantics.tap(find.semantics.byLabel('5 October 2026'));
      await tester.pumpAndSettle();
      expect([_text(tester), _calendar], ['5 Oct 2026', findsNothing]);
      semantics.dispose();
    });

    testWidgets('date-picker/focus-day: the selected day, today, or the first permitted day', (tester) async {
      await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
      await _open(tester);
      expect(_active(tester), '14 October 2026');
      expect(tester.widget<Calendar>(_calendar).focusNode.hasPrimaryFocus, isTrue);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      expect(_active(tester), '28 October 2026, today');
      await tester.tap(_turnButton('Next month'));
      await tester.pumpAndSettle();
      expect(_active(tester), '1 November 2026');
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(min: const MonoDate(2027, 2, 10)), around: _desktop);
      await _open(tester);
      expect(_active(tester), '10 February 2027');
    });

    testWidgets('date-picker/focus-day, date-picker/not-permitted: with no value, no day is selected', (tester) async {
      final changes = <MonoDate?>[];
      for (final typed in ['', '31/02/2026']) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          _picker(initialValue: const MonoDate(2025, 3, 4), onChanged: changes.add),
          around: _desktop,
        );
        await _write(tester, typed);
        await _open(tester);
        expect([changes.removeLast(), _selected(tester)], [null, isEmpty], reason: typed);
        expect(_active(tester), '28 October 2026, today', reason: typed);
      }
      expect(changes, isEmpty);
    });

    testWidgets('date-picker/keyboard: the arrows, the pages, Home, End, and the keys that select', (tester) async {
      await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
      await tester.showKeyboard(_input);
      await _press(tester, _down);
      for (final (key, shift, name) in [
        (_right, false, '15 October 2026'),
        (_left, false, '14 October 2026'),
        (_down, false, '21 October 2026'),
        (_up, false, '14 October 2026'),
        (LogicalKeyboardKey.home, false, '12 October 2026'),
        (LogicalKeyboardKey.end, false, '18 October 2026'),
        (LogicalKeyboardKey.pageDown, false, '18 November 2026'),
        (LogicalKeyboardKey.pageUp, false, '18 October 2026'),
        (LogicalKeyboardKey.pageUp, true, '18 October 2025'),
        (LogicalKeyboardKey.pageDown, true, '18 October 2026'),
        (_down, false, '25 October 2026'),
        (_down, false, '1 November 2026'),
      ]) {
        await _press(tester, key, shift: shift);
        expect(_active(tester), name, reason: '$key');
      }
      expect(_labelled('November 2026'), findsNWidgets(2));
      await _press(tester, LogicalKeyboardKey.space);
      expect([_text(tester), _calendar, _inputHasFocus(tester)], ['1 Nov 2026', findsNothing, true]);
    });

    testWidgets('date-picker/keyboard: a directional pad and a game controller also select the day', (tester) async {
      for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
        await tester.showKeyboard(_input);
        await _press(tester, _down);
        await _press(tester, _right);
        await _press(tester, key);
        expect([_text(tester), _calendar], ['15 Oct 2026', findsNothing], reason: '$key');
      }
    });

    testWidgets('date-picker/keyboard, date-picker/limits: a screen reader hears the state of the day', (tester) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        _picker(
          initialValue: const MonoDate(2026, 10, 30),
          onChanged: changes.add,
          isDateUnavailable: (date) => date.weekday > DateTime.friday,
        ),
        around: _desktop,
      );
      Future<String> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
        final heard = [
          for (final Semantics(:properties) in tester.widgetList<Semantics>(find.byType(Semantics)))
            if (properties.liveRegion ?? false) ?properties.label,
        ].join();
        await tester.pump(const Duration(seconds: 3));
        return heard;
      }

      await _open(tester);
      expect(await press(_right), 'Saturday, 31 October 2026, not available');
      // Enter does nothing on this day, thus it tells the cause again.
      expect(await press(_enter), 'Saturday, 31 October 2026, not available');
      expect([_calendar, changes], [findsOneWidget, isEmpty]);
      expect(await press(_left), 'Friday, 30 October 2026, selected');
      expect(await press(_left), 'Thursday, 29 October 2026');
      expect(await press(_left), 'Wednesday, 28 October 2026, today');
      expect(await press(_enter), isEmpty);
      expect(
        [_calendar, changes],
        [
          findsNothing,
          [_today],
        ],
      );
    });

    testWidgets('date-picker/keyboard, date-picker/limits: a key at a limit moves nothing', (tester) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        _picker(
          initialValue: const MonoDate(2026, 10, 13),
          onChanged: changes.add,
          min: const MonoDate(2026, 10, 12),
          max: const MonoDate(2026, 10, 20),
          isDateUnavailable: (date) => date.weekday > DateTime.friday,
        ),
        around: _desktop,
      );
      await _open(tester);
      await _press(tester, _left);
      await _press(tester, _left);
      await _press(tester, _up);
      expect(_active(tester), '12 October 2026');
      expect([_turn(tester, 'Previous month').onPressed, _turn(tester, 'Next month').onPressed], [null, null]);
      await _press(tester, LogicalKeyboardKey.pageDown);
      expect(_active(tester), '20 October 2026');
      // The keys can go to a day that is not available, and they do not select it.
      await _press(tester, _left);
      await _press(tester, _left);
      expect(_active(tester), '18 October 2026');
      await _press(tester, _enter);
      await tester.tap(_day('17 October 2026'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([_calendar, changes], [findsOneWidget, isEmpty]);
      final mono = tester.element(_calendar).mono;
      final style = tester
          .widget<Text>(find.descendant(of: _day('17 October 2026'), matching: find.byType(Text)))
          .style!;
      expect(style.color, mono.color.fgFaint);
      final mouse = await tester.hover(_day('17 October 2026'));
      await tester.pumpAndSettle();
      expect(_dayLook(tester, '17 October 2026').color, isNull);
      await mouse.moveTo(tester.getCenter(_day('16 October 2026')));
      await tester.pumpAndSettle();
      expect(_dayLook(tester, '16 October 2026').color, mono.color.hover);
    });

    testWidgets('date-picker/limits: a first day after the last day gives a message to the developer', (tester) async {
      const first = MonoDate(2026, 11, 1);
      const last = MonoDate(2026, 10, 1);
      final message = isA<AssertionError>().having(
        (error) => '${error.message}',
        'message',
        allOf(contains('Delivery date'), contains('2026-11-01'), contains('2026-10-01')),
      );
      await tester.pumpMono(_picker(min: first, max: last));
      expect(tester.takeException(), message);
      // New limits of the app. One permitted day is correct.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(min: last, max: last));
      expect(tester.takeException(), isNull);
      await tester.pumpMono(_picker(min: first, max: last));
      expect(tester.takeException(), message);
      // The field operates again with correct limits.
      await tester.pumpMono(_picker(min: last, max: first));
      expect([tester.takeException(), _input], [isNull, findsOneWidget]);
    });

    testWidgets('date-picker/limits: with no limit, the calendar stops at the years 0000 and 9999', (tester) async {
      for (final (date, key, button) in [
        (MonoDate.last, _right, 'Next month'),
        (MonoDate.first, _left, 'Previous month'),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(initialValue: date), around: _desktop);
        await _open(tester);
        final before = _active(tester);
        await _press(tester, key);
        await _press(tester, key == _right ? LogicalKeyboardKey.pageDown : LogicalKeyboardKey.pageUp);
        expect([_active(tester), _turn(tester, button).onPressed], [before, null]);
      }
    });

    testWidgets('date-picker/escape: the down arrow opens, and Escape closes with no change', (tester) async {
      await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
      await tester.showKeyboard(_input);
      await _press(tester, _down);
      await _press(tester, _right);
      await _press(tester, _escape);
      expect([_calendar, _text(tester), _inputHasFocus(tester)], [findsNothing, '14 Oct 2026', true]);
    });

    testWidgets(
      'date-picker/select, date-picker/field-focus: a press sets the date, and the next key is for the field',
      (tester) async {
        final told = <Object?>[];
        await tester.pumpMono(
          Column(
            children: [
              _picker(onChanged: told.add, onFocusChange: told.add),
              const MonoTextField(label: 'Name'),
            ],
          ),
          around: _desktop,
        );
        await tester.click(_button);
        await tester.pumpAndSettle();
        await tester.click(_day('5 October 2026'));
        await tester.pump();
        expect([_text(tester), _inputHasFocus(tester)], ['5 Oct 2026', true]);
        expect(told, [true, const MonoDate(2026, 10, 5)]);
        // The calendar still fades out.
        await tester.pump(const Duration(milliseconds: 50));
        await tester.sendKeyEvent(_tab);
        await tester.sendKeyEvent(_tab);
        await tester.pumpAndSettle();
        final other = tester.widget<EditableText>(find.byType(EditableText).last);
        expect([other.focusNode.hasPrimaryFocus, told.last], [true, false]);
      },
    );

    testWidgets('date-picker/select: an app that does not take the date keeps its own', (tester) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        _picker(value: _saved, onChanged: changes.add),
        around: _desktop,
      );
      await _open(tester);
      await tester.click(_day('5 October 2026'));
      await tester.pumpAndSettle();
      expect(
        [changes, _text(tester)],
        [
          [const MonoDate(2026, 10, 5)],
          '14 Oct 2026',
        ],
      );
    });

    testWidgets('date-picker/value, date-picker/month: the open calendar shows the month of a new date', (
      tester,
    ) async {
      final form = TestForm();
      for (final around in [_desktop, const Around()]) {
        Widget field({MonoDate? value, MonoDate? initialValue}) => FormScope(
          registry: form,
          child: _picker(value: value, initialValue: initialValue, name: 'delivery'),
        );
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(field(value: _saved), around: around);
        await _open(tester);
        await tester.pumpMono(field(value: const MonoDate(2026, 12, 5)), around: around);
        expect(
          [find.text('December 2026'), _selected(tester)],
          [
            findsOneWidget,
            ['5 December 2026'],
          ],
        );
        // With no date, the month stays.
        await tester.pumpMono(field(), around: around);
        expect([find.text('December 2026'), _selected(tester)], [findsOneWidget, isEmpty]);
        // A reset of the form.
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(field(initialValue: _saved), around: around);
        await _open(tester);
        await _tap(tester, _turnButton('Next month'));
        await _tap(tester, _day('5 November 2026'));
        await _open(tester);
        expect(find.text('November 2026'), findsOneWidget);
        form.reset();
        await tester.pumpAndSettle();
        expect(
          [find.text('October 2026'), _selected(tester)],
          [
            findsOneWidget,
            ['14 October 2026'],
          ],
        );
      }
      // The user types while the calendar is open.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
      await _open(tester);
      await _write(tester, '3/2/2027');
      await tester.pumpAndSettle();
      expect(
        [find.text('February 2027'), _selected(tester)],
        [
          findsOneWidget,
          ['3 February 2027'],
        ],
      );
    });

    testWidgets('date-picker/day: at midnight, the open calendar has a new current day', (tester) async {
      deviceClock = () => DateTime(2026, 10, 28, 23, 59, 30);
      addTearDown(() => deviceClock = DateTime.now);
      for (final around in [_desktop, const Around()]) {
        deviceClock = () => DateTime(2026, 10, 28, 23, 59, 30);
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const MonoDatePicker(label: 'Delivery date', locale: _british),
          around: around,
        );
        await _open(tester);
        expect(_day('28 October 2026, today'), findsOneWidget);
        deviceClock = () => DateTime(2026, 10, 29, 0, 0, 30);
        await tester.pump(const Duration(minutes: 1));
        expect([_day('28 October 2026'), _day('29 October 2026, today')], [findsOneWidget, findsOneWidget]);
      }
    });

    testWidgets('date-picker/month: a swipe counts from the touch, thus 48 px turn the month', (tester) async {
      await tester.pumpMono(_picker(initialValue: _saved));
      await _open(tester);
      for (final (distance, month) in [
        (-46.0, 'October 2026'),
        (-49.0, 'November 2026'),
        (46.0, 'November 2026'),
        (49.0, 'October 2026'),
      ]) {
        await tester.timedDrag(_calendar, Offset(distance, 0), const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text(month), findsOneWidget, reason: '$distance px');
      }
      // Two fingers that go away from each other turn nothing.
      final one = await tester.startGesture(tester.getCenter(_day('14 October 2026')), pointer: 21);
      final other = await tester.startGesture(tester.getCenter(_day('22 October 2026')), pointer: 22);
      for (var step = 0; step < 10; step++) {
        await one.moveBy(const Offset(-8, 0));
        await other.moveBy(const Offset(8, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await one.up();
      await other.up();
      await tester.pumpAndSettle();
      expect(find.text('October 2026'), findsOneWidget);
    });

    testWidgets('date-picker/month: the title, the buttons, a swipe, and one height for each month', (tester) async {
      await tester.pumpMono(_picker(initialValue: _saved));
      await _open(tester);
      expect(find.text('October 2026'), findsOneWidget);
      final title = tester.getCenter(find.text('October 2026')).dx;
      expect(tester.getCenter(_turnButton('Previous month')).dx, lessThan(title));
      expect(tester.getCenter(_turnButton('Next month')).dx, greaterThan(title));
      final heights = {tester.getSize(_calendar).height};
      for (var month = 0; month < 12; month++) {
        await tester.tap(_turnButton('Next month'));
        await tester.pumpAndSettle();
        heights.add(tester.getSize(_calendar).height);
      }
      expect([heights.length, find.text('October 2027')], [1, findsOneWidget]);
      await tester.drag(_day('13 October 2027'), const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(find.text('September 2027'), findsOneWidget);
      await tester.drag(_day('13 September 2027'), const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(find.text('October 2027'), findsOneWidget);
    });

    testWidgets('date-picker/month, date-picker/density: large text keeps its names and one height', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: _saved),
        around: const Around(size: Size(320, 900), textSize: 2),
      );
      await _open(tester);
      final heights = <double>{};
      for (var month = 0; month < 12; month++) {
        heights.add(tester.getSize(_calendar).height);
        await tester.tap(_turnButton('Next month'));
        await tester.pumpAndSettle();
      }
      expect(heights.length, 1);
      expect(tester.takeException(), isNull);
      expect([find.text('Oct 2027'), find.text('Mon')], [findsOneWidget, findsNothing]);
      expect(_labelled('October 2027'), findsNWidgets(2));
    });

    testWidgets('date-picker/day-sign, date-picker/focus: the accent fill, the line of today, and the ring', (
      tester,
    ) async {
      await tester.pumpMono(_picker(initialValue: _saved), around: _desktop);
      await tester.showKeyboard(_input);
      await tester.pumpAndSettle();
      final mono = tester.element(_input).mono;
      expect(_line(tester), mono.color.ring);
      await _press(tester, _down);
      expect(_dayLook(tester, '14 October 2026').color, mono.color.accent);
      final text = tester
          .widget<Text>(find.descendant(of: _day('14 October 2026'), matching: find.byType(Text)))
          .style!;
      expect([text.color, text.fontWeight], [mono.color.accentFg, mono.fontWeight.strong]);
      final line = _dayLook(tester, '28 October 2026, today').border! as Border;
      expect([line.top.width, line.top.color], [1, mono.color.fgMuted]);
      FocusRing ring(String name) => tester.widget(find.descendant(of: _day(name), matching: find.byType(FocusRing)));
      expect([ring('14 October 2026').show, ring('15 October 2026').show], [true, false]);
      await _press(tester, _right);
      expect([ring('14 October 2026').show, ring('15 October 2026').show], [false, true]);
    });

    testWidgets('date-picker/density: a day of 36 px and of 44 px', (tester) async {
      for (final (around, size) in [(_desktop, 36.0), (const Around(), 44.0)]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(), around: around);
        expect(tester.getSize(find.byType(SmoothBox).first).height, size == 36 ? 32 : 44);
        await _open(tester);
        final day = tester.getSize(find.descendant(of: _day('5 October 2026'), matching: find.byType(FocusRing)));
        expect(day, Size(size, size));
      }
    });

    testWidgets('date-picker/density: at each text size, the days have one size and a space between them', (
      tester,
    ) async {
      final page = {
        'a phone': const Around(),
        'a narrow phone': const Around(size: Windows.narrow),
        'a folded phone': const Around(size: Size(280, 653)),
        'a computer': _desktop,
      };
      for (final MapEntry(key: name, value: around) in page.entries) {
        for (final locale in [_british, const Locale('vi'), const Locale('ar', 'EG')]) {
          for (final textSize in [1.0, 1.6, 2.0, 3.0]) {
            await tester.pumpMono(const SizedBox());
            await tester.pumpMono(
              _picker(initialValue: _saved, locale: locale),
              around: around.copyWith(textSize: textSize),
            );
            await _open(tester);
            final numbers = <RenderParagraph>[];
            final names = <RenderParagraph>[];
            for (final element in find.descendant(of: _calendar, matching: find.byType(Text)).evaluate()) {
              final text = element.widget as Text;
              final paragraph = tester.renderObject<RenderParagraph>(
                find.descendant(of: find.byWidget(text), matching: find.byType(RichText)),
              );
              if (text.semanticsLabel != null) names.add(paragraph);
              if (RegExp(r'^\p{Nd}{1,2}$', unicode: true).hasMatch(text.data!)) numbers.add(paragraph);
            }
            final reason = '$name, $locale, $textSize';
            expect([names.length, numbers.length], [7, 31], reason: reason);
            final column = tester.getSize(_calendar).width / 7;
            for (final texts in [names, numbers]) {
              final sizes = {for (final text in texts) text.textScaler.scale(10)};
              expect(sizes, hasLength(1), reason: reason);
              // The text grows to 200 %. In a very narrow column, it stops a small step before that.
              final right = textSize > 2 ? 20 : textSize * 10;
              expect(
                sizes.single,
                inInclusiveRange(right * (name == 'a folded phone' ? 0.8 : 0.95), right),
                reason: reason,
              );
              final widest = texts.map((text) => text.getMaxIntrinsicWidth(double.infinity)).reduce(math.max);
              expect(column - widest, greaterThan(widest * 0.05), reason: reason);
            }
          }
        }
      }
    });

    testWidgets('date-picker/month, date-picker/density: with the text options of the user, each text has its space', (
      tester,
    ) async {
      tester.useTextOptions();
      for (final textSize in [1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 3.0]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          // The longest name of a month.
          _picker(initialValue: const MonoDate(2026, 9, 14)),
          around: Around(size: const Size(320, 900), textSize: textSize),
        );
        await _open(tester);
        expect(tester.takeException(), isNull);
        for (final element in find.descendant(of: _calendar, matching: find.byType(Text)).evaluate()) {
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.byWidget(element.widget), matching: find.byType(RichText)),
          );
          final reason = '$textSize: ${text.text.toPlainText()}';
          final needed = text.softWrap
              ? text.getMinIntrinsicWidth(double.infinity)
              : text.getMaxIntrinsicWidth(double.infinity);
          expect(needed, lessThanOrEqualTo(text.size.width + 0.01), reason: reason);
          // The letters are in the middle of the place also when their line is higher than the day.
          final letters = text
              .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.text.toPlainText().length))
              .map((box) => box.toRect())
              .reduce((all, box) => all.expandToInclude(box));
          expect(letters.center.dy, closeTo(text.size.height / 2, 2), reason: reason);
        }
      }
    });

    testWidgets('date-picker/system-picker: on a phone, the calendar opens in a sheet, and the user can type', (
      tester,
    ) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(_picker(onChanged: changes.add));
      await _open(tester);
      expect([find.byType(RaisedBox), _calendar], [findsNothing, findsOneWidget]);
      await tester.tap(_day('5 October 2026'));
      await tester.pumpAndSettle();
      expect([_calendar, _text(tester)], [findsNothing, '5 Oct 2026']);
      // The focus is in the field, and the keyboard stays closed.
      expect(tester.widget<SearchBoxButton>(_button).focusNode!.hasPrimaryFocus, isTrue);
      await tester.showKeyboard(_input);
      await _write(tester, '6/10/2026');
      expect(changes, [const MonoDate(2026, 10, 5), const MonoDate(2026, 10, 6)]);
    });

    testWidgets('date-picker/system-picker: a function of the app opens the picker of the system', (tester) async {
      const min = MonoDate(2026, 10, 5);
      const max = MonoDate(2026, 10, 30);
      final asked = <Object?>[];
      final changes = <MonoDate?>[];
      final opens = <bool>[];
      var answer = Completer<MonoDate?>();
      Widget field() => MonoDatePicker(
        label: 'Delivery date',
        locale: _british,
        today: _today,
        initialValue: _saved,
        min: min,
        max: max,
        onChanged: changes.add,
        onOpenChanged: opens.add,
        systemPicker: (context, value, first, last) {
          asked.add((value, first, last));
          return answer.future;
        },
      );
      for (final around in [const Around(), const Around(size: Windows.tablet)]) {
        asked.clear();
        changes.clear();
        opens.clear();
        answer = Completer();
        await tester.pumpMono(const SizedBox());
        final moments = await tester.pumpMono(field(), around: around);
        await tester.showKeyboard(_input);
        // The second press does nothing, because the picker is open.
        await _open(tester);
        await _open(tester);
        expect(
          [asked, _calendar],
          [
            const [(_saved, min, max)],
            findsNothing,
          ],
        );
        // The keyboard closes, and the focus stays in the field.
        expect(tester.testTextInput.isVisible, isFalse);
        expect(tester.widget<SearchBoxButton>(_button).focusNode!.hasPrimaryFocus, isTrue);
        answer.complete(const MonoDate(2026, 10, 20));
        await tester.pumpAndSettle();
        expect(
          [_text(tester), changes, opens],
          [
            '20 Oct 2026',
            const [MonoDate(2026, 10, 20)],
            [true, false],
          ],
        );
        expect(moments.map((event) => event.moment), [MonoMoment.open, MonoMoment.select, MonoMoment.close]);
        // The user closes the picker with no change.
        answer = Completer();
        await _open(tester);
        answer.complete(null);
        await tester.pumpAndSettle();
        expect(
          [_text(tester), changes.length, asked.last],
          ['20 Oct 2026', 1, const (MonoDate(2026, 10, 20), min, max)],
        );
        expect(moments.skip(3).map((event) => event.moment), [MonoMoment.open, MonoMoment.close]);
      }
      // A computer has the calendar of the package, also in a narrow window.
      for (final size in [Windows.desktop, Windows.narrow]) {
        asked.clear();
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          field(),
          around: Around(size: size, density: MonoDensity.pointer),
        );
        await _open(tester);
        expect([asked, _calendar], [isEmpty, findsOneWidget]);
      }
    });

    testWidgets('date-picker/system-picker, date-picker/not-permitted: a date of the system that is not permitted', (
      tester,
    ) async {
      final form = TestForm();
      final changes = <MonoDate?>[];
      MonoDate? next;
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: MonoDatePicker(
            label: 'Delivery date',
            name: 'delivery',
            locale: _british,
            initialValue: _saved,
            min: const MonoDate(2026, 10, 5),
            isDateUnavailable: (date) => date.weekday > DateTime.friday,
            onChanged: changes.add,
            systemPicker: (_, _, _, _) async => next,
          ),
        ),
      );
      for (final (date, text, message) in [
        (const MonoDate(2026, 10, 1), '1 Oct 2026', 'Select 5 Oct 2026 or a later date'),
        (const MonoDate(2026, 10, 24), '24 Oct 2026', 'This date is not available. Select a different date'),
      ]) {
        next = date;
        await _open(tester);
        // The date stays as a text, and it gives no value. The error shows at once, because the edit is at its end.
        expect([_text(tester), find.text(message)], [text, findsOneWidget], reason: text);
        expect(
          [form.values, form.check()],
          [
            {'delivery': null},
            false,
          ],
          reason: text,
        );
        await _leave(tester);
        expect([_text(tester), find.text(message)], [text, findsOneWidget], reason: text);
      }
      expect(changes, [null]);
      // A date that is not permitted is not a selection. The second error replaces the first one.
      expect(moments.map((event) => event.moment), [
        ...[MonoMoment.open, MonoMoment.close, MonoMoment.error],
        ...[MonoMoment.open, MonoMoment.close],
      ]);
      next = const MonoDate(2026, 10, 20);
      await _open(tester);
      expect([_text(tester), find.textContaining('Select'), form.check()], ['20 Oct 2026', findsNothing, true]);
      expect(changes, [null, next]);
    });

    testWidgets('date-picker/system-picker: an app that does not take the date keeps its own', (tester) async {
      final changes = <MonoDate?>[];
      Widget field(MonoDate next) => MonoDatePicker(
        label: 'Delivery date',
        locale: _british,
        value: _saved,
        min: const MonoDate(2026, 10, 5),
        onChanged: changes.add,
        systemPicker: (_, _, _, _) async => next,
      );
      for (final (date, change, text) in [
        (const MonoDate(2026, 10, 20), const MonoDate(2026, 10, 20), '14 Oct 2026'),
        // A date that is not permitted stays with its error, as in a typed text.
        (const MonoDate(2026, 10, 1), null, '1 Oct 2026'),
      ]) {
        changes.clear();
        final moments = await tester.pumpMono(field(date));
        await _open(tester);
        expect(
          [_text(tester), changes],
          [
            text,
            [change],
          ],
        );
        final isWrong = change == null;
        expect(find.text('Select 5 Oct 2026 or a later date'), isWrong ? findsOneWidget : findsNothing);
        expect(moments.map((event) => event.moment).contains(MonoMoment.error), isWrong);
      }
    });

    testWidgets('date-picker/system-picker: a field that is disabled or goes away takes no date', (tester) async {
      final changes = <MonoDate?>[];
      var answer = Completer<MonoDate?>();
      Widget field({bool enabled = true}) => MonoDatePicker(
        label: 'Delivery date',
        locale: _british,
        enabled: enabled,
        initialValue: _saved,
        onChanged: changes.add,
        systemPicker: (_, _, _, _) => answer.future,
      );
      await tester.pumpMono(field());
      await _open(tester);
      await tester.pumpMono(field(enabled: false));
      answer.complete(_today);
      await tester.pumpAndSettle();
      expect([_text(tester), changes], ['14 Oct 2026', isEmpty]);
      await tester.pumpMono(field());
      answer = Completer();
      await _open(tester);
      await tester.pumpMono(const SizedBox());
      answer.complete(_today);
      await tester.pumpAndSettle();
      expect([tester.takeException(), changes], [isNull, isEmpty]);
      // After an error of the function, the next press asks it again.
      await tester.pumpMono(field());
      final errors = <Object>[];
      await runZonedGuarded(() async {
        answer = Completer();
        await _open(tester);
        answer.completeError(PlatformException(code: 'no-picker'));
        await tester.pumpAndSettle();
      }, (error, _) => errors.add(error));
      expect(errors, [isA<PlatformException>()]);
      answer = Completer()..complete(_today);
      await _open(tester);
      expect(
        [_text(tester), changes],
        [
          '28 Oct 2026',
          [_today],
        ],
      );
    });

    testWidgets('date-picker/layer: above a dialog, a press outside closes only the calendar', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(context: key.currentContext!, title: 'Delivery', builder: (_) => _picker());
      await tester.pumpAndSettle();
      await _open(tester);
      expect(_day('5 October 2026').hitTestable(), findsOneWidget);
      // The box of the field stays available.
      await tester.click(_input);
      await tester.pumpAndSettle();
      expect(_inputHasFocus(tester), isTrue);
      if (_calendar.evaluate().isEmpty) await _open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect([_calendar, find.text('Delivery')], [findsNothing, findsOneWidget]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });
  });

  group('date-picker: the locale', () {
    testWidgets('date-picker/locale, date-picker/direction: the names, the first day, and the direction', (
      tester,
    ) async {
      await tester.pumpMono(
        _picker(initialValue: _saved, locale: const Locale('ar', 'EG')),
        around: _desktop,
      );
      await _open(tester);
      final days = tester
          .widgetList<Text>(find.descendant(of: _calendar, matching: find.byType(Text)))
          .where((text) => text.semanticsLabel != null)
          .toList();
      expect(days.first.semanticsLabel, '\u0627\u0644\u0633\u0628\u062a');
      // The first day of the week is at the right.
      expect(
        tester.getCenter(find.byWidget(days.first)).dx,
        greaterThan(tester.getCenter(find.byWidget(days.last)).dx),
      );
      expect(find.text('\u0661\u0664'), findsOneWidget);
      // The left arrow goes to the next day.
      await _press(tester, _left);
      await _press(tester, _enter);
      expect(_text(tester), contains('\u0661\u0665'));
    });

    testWidgets(
      'date-picker/direction: a screen reader reads the month from right to left in a page from left to right',
      (tester) async {
        await tester.pumpMono(
          _picker(initialValue: _saved, locale: const Locale('ar', 'EG')),
          around: _desktop,
        );
        await _open(tester);
        final spoken = tester.spoken();
        final previous = spoken.indexWhere((text) => text.startsWith('Previous month'));
        expect(spoken[previous + 2], startsWith('Next month'));
        final month = tester.semantics.simulatedAccessibilityTraversal().firstWhere((node) => node.headingLevel > 0);
        expect(spoken[previous + 1], month.label);
        expect(month.headingLevel, 3);
      },
    );

    testWidgets('date-picker/locale: the app sets the first day of the week', (tester) async {
      await tester.pumpMono(_picker(firstDay: DateTime.sunday), around: _desktop);
      await _open(tester);
      expect(tester.getCenter(find.text('Sun')).dx, lessThan(tester.getCenter(find.text('Mon')).dx));
    });

    testWidgets('date-picker/direction: the icon is at the right, and the button is at the left', (tester) async {
      await tester.pumpMono(_picker(), around: const Around(direction: TextDirection.rtl));
      final icon = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.calendar);
      expect(tester.getCenter(icon).dx, greaterThan(tester.getCenter(_input).dx));
      expect(tester.getCenter(_button).dx, lessThan(tester.getCenter(_input).dx));
    });

    testWidgets('date-picker/other-calendar: the months and the years of the calendar, with the same value', (
      tester,
    ) async {
      final changes = <MonoDate?>[];
      await tester.pumpMono(
        _picker(initialValue: const MonoDate(2026, 10, 27), calendar: MonoCalendar.persian, onChanged: changes.add),
        around: _desktop,
      );
      expect(_text(tester), '5 Aban 1405 AP');
      await _open(tester);
      expect([_active(tester), find.text('Aban 1405 AP')], ['5 Aban 1405 AP', findsOneWidget]);
      await _press(tester, LogicalKeyboardKey.pageDown);
      await _press(tester, _enter);
      expect(
        [_text(tester), changes],
        [
          '5 Azar 1405 AP',
          [const MonoDate(2026, 11, 26)],
        ],
      );
      await tester.pumpMono(
        _picker(initialValue: const MonoDate(2026, 10, 27), onChanged: changes.add),
        around: _desktop,
      );
      expect(_text(tester), '26 Nov 2026');
    });
  });

  group('date-picker: the states', () {
    testWidgets('date-picker/field: the look of a text field, the icon, and the open button', (tester) async {
      await tester.pumpMono(_picker(), around: _desktop);
      final mono = tester.element(_input).mono;
      final box = _box(tester);
      expect([box.color, _line(tester)], [mono.color.surface, mono.color.fieldLine]);
      expect(box.borderRadius, BorderRadius.circular(mono.radius.md));
      final outer = tester.getRect(find.byType(SmoothBox).first);
      final icon = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.calendar);
      expect(tester.getRect(icon).left - outer.left, 13);
      expect(outer.right - tester.getRect(find.descendant(of: _button, matching: find.byType(FocusRing))).right, 5);
    });

    testWidgets('date-picker/error: the message, the icon, and the danger border', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_picker(initialValue: _saved, help: 'Help', error: 'Select a later date'));
      expect([find.text('Select a later date'), find.text('Help')], [findsOneWidget, findsNothing]);
      expect(_line(tester), tester.element(_input).mono.color.danger);
      final node = tester.getSemantics(_input);
      expect('${node.label} ${node.hint}', contains('Select a later date'));
      semantics.dispose();
    });

    testWidgets('date-picker/error, date-picker/not-permitted: the error waits for the end of the press', (
      tester,
    ) async {
      await tester.pumpMono(
        Column(
          children: [
            _picker(),
            const MonoTextField(label: 'Name'),
          ],
        ),
      );
      await tester.showKeyboard(_input);
      await _write(tester, '27/10');
      final gesture = await tester.startGesture(tester.getCenter(find.byType(EditableText).last));
      tester.widget<EditableText>(find.byType(EditableText).last).focusNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Type the date'), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('Type the date'), findsOneWidget);
    });

    testWidgets('date-picker/required: a screen reader tells it, and the form examines nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(isRequired: true, name: 'delivery'),
        ),
      );
      final node = tester.getSemantics(_input);
      expect('${node.label} ${node.value} ${node.hint} ${node.flagsCollection.isRequired}', contains('True'));
      expect(form.check(), isTrue);
      semantics.dispose();
    });

    testWidgets('date-picker/disabled: no calendar, no value, no error, and the cause', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(
            initialValue: _saved,
            name: 'delivery',
            enabled: false,
            error: 'Wrong',
            disabledReason: 'The order is complete',
          ),
        ),
      );
      final mono = tester.element(_input).mono;
      expect(_box(tester).color, mono.color.bg);
      expect(
        tester
            .widget<Opacity>(find.ancestor(of: find.byType(SmoothBox).first, matching: find.byType(Opacity)).first)
            .opacity,
        mono.opacity.disabled,
      );
      await tester.tap(_button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([_calendar, form.values, form.check()], [findsNothing, isEmpty, true]);
      expect([find.text('The order is complete'), find.text('Wrong')], [findsOneWidget, findsNothing]);
    });

    testWidgets('date-picker/disabled-focus: the field keeps the focus, and its calendar closes', (tester) async {
      final form = TestForm();
      final told = <bool>[];
      Widget page({required bool enabled}) => FormScope(
        registry: form,
        child: _picker(initialValue: _saved, name: 'delivery', enabled: enabled, onFocusChange: told.add),
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await tester.showKeyboard(_input);
      await _press(tester, _down);
      expect(_calendar, findsOneWidget);
      await tester.pumpMono(page(enabled: false), around: _desktop);
      await tester.pumpAndSettle();
      expect(
        [_calendar, _inputHasFocus(tester), told],
        [
          findsNothing,
          true,
          [true],
        ],
      );
      await _press(tester, _enter);
      await _press(tester, _down);
      expect([_calendar, form.submits, form.values], [findsNothing, 0, isEmpty]);
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await _press(tester, _down);
      expect(
        [_calendar, told],
        [
          findsOneWidget,
          [true],
        ],
      );
    });

    testWidgets('date-picker/field-focus: with autofocus, the text has the focus, and the calendar stays closed', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(const MonoDatePicker(label: 'Delivery date', autofocus: true), around: around);
        expect([_inputHasFocus(tester), _calendar], [true, findsNothing]);
      }
    });

    testWidgets('date-picker/field-focus: the input, the button, and the calendar are one field', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final told = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              _picker(onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
              MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
            ],
          ),
          around: around,
        );
        await _open(tester);
        await tester.tap(_day('5 October 2026'));
        await tester.pumpAndSettle();
        expect(told, ['A in'], reason: '$around');
        await tester.tap(find.byType(EditableText).last);
        await tester.pumpAndSettle();
        expect(told, ['A in', 'A out', 'B in'], reason: '$around');
      }
    });

    testWidgets('date-picker/field-focus: Tab goes through the calendar, and then to the next field', (tester) async {
      final told = <String>[];
      await tester.pumpMono(
        Column(
          children: [
            _picker(onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
            MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
          ],
        ),
        around: _desktop,
      );
      await tester.showKeyboard(_input);
      await _press(tester, _down);
      await _press(tester, _tab, shift: true);
      expect(
        [_calendar, told],
        [
          findsOneWidget,
          ['A in'],
        ],
      );
      await _press(tester, _tab);
      await _press(tester, _tab);
      expect(
        [_calendar, told],
        [
          findsNothing,
          ['A in', 'A out', 'B in'],
        ],
      );
      await tester.showKeyboard(_input);
      await _press(tester, _down);
      for (var stop = 0; stop < 3; stop++) {
        await _press(tester, _tab, shift: true);
      }
      expect([_calendar, _inputHasFocus(tester)], [findsNothing, true]);
    });

    testWidgets('date-picker/reset: the first date comes back with no error and no moment', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(initialValue: _saved, name: 'delivery', max: const MonoDate(2026, 10, 12)),
        ),
        around: _desktop,
      );
      await tester.showKeyboard(_input);
      await _write(tester, '31/02');
      await _leave(tester);
      expect(find.textContaining('Type the date'), findsOneWidget);
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [_text(tester), form.values, moments],
        [
          '14 Oct 2026',
          {'delivery': _saved},
          isEmpty,
        ],
      );
      // The first date counts as a date of the app.
      expect([find.textContaining('Type the date'), form.check()], [findsNothing, true]);
    });

    testWidgets('date-picker/moment: open, select, close, and error', (tester) async {
      final moments = await tester.pumpMono(_picker(), around: _desktop);
      List<MonoMoment> last() {
        final all = [for (final event in moments) event.moment];
        moments.clear();
        return all;
      }

      await tester.showKeyboard(_input);
      await _write(tester, '27/10/2026');
      await _press(tester, _down);
      expect(last(), [MonoMoment.open]);
      await _press(tester, _right);
      expect(last(), isEmpty);
      await _press(tester, _enter);
      expect(last(), [MonoMoment.select, MonoMoment.close]);
      await _write(tester, '27/10');
      await _leave(tester);
      expect(last(), [MonoMoment.error]);
      expect(moments.every((event) => event.source == 'date-picker'), isTrue);
    });

    testWidgets('date-picker/no-direct-feedback: with no listener for the moments, the platform gets no haptic', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      await tester.click(_day('5 October 2026'));
      await tester.pumpAndSettle();
      expect([_text(tester), calls], ['5 Oct 2026', isEmpty]);
    });

    testWidgets('date-picker/motion: the calendar grows and fades in 150 ms, or it only fades', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_button);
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
        await tester.sendKeyEvent(_escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(find.byType(RaisedBox), findsNothing);
      }
    });
  });

  testWidgets('date-picker/value: a change of the app from a date to null also empties a wrong text at rest', (
    tester,
  ) async {
    MonoDate? day = const MonoDate(2026, 10, 27);
    late StateSetter set;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return Column(
            children: [
              MonoDatePicker(
                label: 'Day',
                value: day,
                // The app keeps its last correct date.
                onChanged: (date) => setState(() => day = date ?? day),
              ),
              const MonoTextField(label: 'Other'),
            ],
          );
        },
      ),
    );
    final text = find.descendant(of: find.byType(MonoDatePicker), matching: find.byType(EditableText));
    String shown() => tester.widget<EditableText>(text).controller.text;
    await tester.enterText(text, '31/02/2026');
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(EditableText).last);
    await tester.pumpAndSettle();
    expect(shown(), '31/02/2026');
    set(() => day = null);
    await tester.pumpAndSettle();
    expect(shown(), '');
    expect(find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.error), findsNothing);
  });

  testWidgets(
    'date-picker/format: in a narrow field, a long date goes on the next line, also with the normal text size',
    (tester) async {
      final heights = <double>[];
      for (final width in [400.0, 160.0]) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: const MonoDatePicker(label: 'Day', initialValue: MonoDate(2026, 10, 27)),
          ),
        );
        heights.add(tester.getSize(find.byType(EditableText)).height);
      }
      expect(heights.last, heights.first * 2);
    },
  );
}
