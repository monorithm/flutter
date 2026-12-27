import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/clock.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_surface.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/date_picker/calendar.dart';
import 'package:monorithm_ui/src/components/date_picker/date_texts.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import '../../common/common_tests.dart';

// n/a date-range-picker/forced-colors: Flutter has no forced colors on Android and iOS.
// n/a date-range-picker/tv: only for a TV.
// n/a date-range-picker/car: only for a car display.
// n/a date-range-picker/watch: only for a watch.
// n/a date-range-picker/xr: only for a headset.

const _long = 'A text that is much longer than the space, as a translation can have it';
const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _tablet = Around(size: Size(800, 900));
const _british = Locale('en', 'GB');
const _today = MonoDate(2026, 10, 28);

MonoDate _on(int month, int day) => MonoDate(2026, month, day);
MonoDateRange _days(int month, int first, int last) => MonoDateRange(_on(month, first), _on(month, last));
final MonoDateRange _october = _days(10, 1, 27);

MonoDateRangePicker _picker({
  Key? key,
  String label = 'Period',
  MonoDateRange? value,
  MonoDateRange? initialValue,
  ValueChanged<MonoDateRange?>? onChanged,
  String? startName,
  String? endName,
  MonoDate? min,
  MonoDate? max,
  List<MonoDateRangePreset>? presets,
  Locale locale = _british,
  String? help,
  String? error,
  String? disabledReason,
  bool enabled = true,
  bool isRequired = false,
  ValueChanged<bool>? onFocusChange,
}) => MonoDateRangePicker(
  key: key,
  label: label,
  today: _today,
  value: value,
  initialValue: initialValue,
  onChanged: onChanged,
  startName: startName,
  endName: endName,
  min: min,
  max: max,
  presets: presets,
  locale: locale,
  help: help,
  error: error,
  disabledReason: disabledReason,
  enabled: enabled,
  isRequired: isRequired,
  onFocusChange: onFocusChange,
);

final Finder _trigger = find.byType(FieldBox).first;
final Finder _calendar = find.byType(Calendar);

const _down = LogicalKeyboardKey.arrowDown;
const _enter = LogicalKeyboardKey.enter;
const _escape = LogicalKeyboardKey.escape;
const _tab = LogicalKeyboardKey.tab;

Finder _labelled(String label) =>
    find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.label == label);
Finder _day(String name) => find.descendant(of: _calendar, matching: _labelled(name));
Finder _preset(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is Pressable && widget.source == 'date-range-picker' && widget.label == label) ||
      (widget is MonoChip && widget.label == label),
);

/// The labels of the selected presets.
List<String> _on_(WidgetTester tester) => [
  for (final widget in tester.widgetList<Pressable>(
    find.byWidgetPredicate((widget) => widget is Pressable && widget.source == 'date-range-picker'),
  ))
    if (widget.selected ?? false) widget.label!,
  for (final chip in tester.widgetList<MonoChip>(find.byType(MonoChip)))
    if (chip.pressed ?? false) chip.label,
];

Focus _focusOf(WidgetTester tester) => tester.widget(
  find
      .ancestor(of: _trigger, matching: find.byWidgetPredicate((widget) => widget is Focus && widget.focusNode != null))
      .first,
);
bool _hasFocus(WidgetTester tester) => _focusOf(tester).focusNode!.hasPrimaryFocus;
BoxDecoration _box(WidgetTester tester) => tester.widget<SmoothBox>(find.byType(SmoothBox).first).decoration;
Color _line(WidgetTester tester) => (_box(tester).border! as Border).top.color;
String _summary(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((text) => text.data ?? '')
    .lastWhere((text) => text.contains('\u00b7') || text.startsWith('Select the first'));
MonoButton _button(WidgetTester tester, String label) => tester.widget(find.widgetWithText(MonoButton, label));

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_trigger);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
  await tester.pumpAndSettle();
}

/// The texts that a screen reader hears, each one time. Call it before the change.
List<String> _heard(WidgetTester tester) {
  final heard = <String>[];
  var last = '';
  void read(Duration _) {
    final live = tester
        .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
        .where((widget) => widget.properties.liveRegion ?? false)
        .map((widget) => widget.properties.label ?? '')
        .firstOrNull;
    if (live != null && live != last) {
      last = live;
      if (live.isNotEmpty) heard.add(live);
    }
  }

  WidgetsBinding.instance.addPersistentFrameCallback(read);
  return heard;
}

final Finder _apply = find.widgetWithText(MonoButton, 'Apply');

void main() {
  final samples = <String, WidgetBuilder>{
    'plain': (_) => _picker(label: _long, help: _long),
    'value': (_) => _picker(initialValue: MonoDateRange(_on(9, 28), _on(10, 27))),
    'error': (_) => _picker(initialValue: _october, error: _long),
    'disabled': (_) => _picker(initialValue: _october, enabled: false, disabledReason: _long),
  };
  sizeTests('date-range-picker', samples);
  targetTests('date-range-picker', samples);
  contrastTests('date-range-picker', {...samples}..remove('disabled'));
  backTests('date-range-picker', page: (_) => _picker(), open: _open, surface: () => _calendar);
  endTests('date-range-picker', build: (_) => _picker(), act: (tester) => tester.tap(_trigger), around: _desktop);

  group('date-range-picker: the range', () {
    test('date-range-picker/value: the first day is never after the last day', () {
      final range = MonoDateRange(_on(10, 27), _on(10, 1));
      expect([range, range.days, '$range'], [_october, 27, '2026-10-01/2026-10-27']);
      expect([range.contains(_on(10, 1)), range.contains(_on(10, 28))], [true, false]);
      // The clocks change in this range.
      expect(MonoDateRange(_on(10, 20), _on(11, 2)).days, 14);
    });

    test('date-range-picker/format: a month or a year that is the same shows only one time', () {
      String range(String locale, MonoDate first, MonoDate last) {
        final parts = locale.split('_');
        return DateTexts(MonoIntlFormats(Locale(parts.first, parts.last))).range(first, last);
      }

      final (first, last) = (_on(10, 1), _on(10, 7));
      final (other, next) = (_on(9, 28), const MonoDate(2027, 1, 3));
      for (final (locale, month, year, years) in [
        ('en_GB', '1\u20137 Oct 2026', '28 Sept \u2013 7 Oct 2026', '1 Oct 2026 \u2013 3 Jan 2027'),
        ('en_US', 'Oct 1\u20137, 2026', 'Sep 28 \u2013 Oct 7, 2026', 'Oct 1, 2026 \u2013 Jan 3, 2027'),
        ('de_DE', '1.\u20137. Okt. 2026', '28. Sept. \u2013 7. Okt. 2026', '1. Okt. 2026 \u2013 3. Jan. 2027'),
        (
          'ja_JP',
          '2026\u5e7410\u67081\u65e5\uff5e7\u65e5',
          '2026\u5e749\u670828\u65e5\uff5e10\u67087\u65e5',
          '2026\u5e7410\u67081\u65e5\uff5e2027\u5e741\u67083\u65e5',
        ),
      ]) {
        expect(range(locale, first, last), month);
        expect(range(locale, other, last).replaceFirst('Sep ', locale == 'en_GB' ? 'Sept ' : 'Sep '), year);
        expect(range(locale, first, next), years);
        expect(range(locale, first, first), isNot(contains('\u2013')));
      }
      final persian = DateTexts(const MonoIntlFormats(Locale('en', 'GB')), calendar: MonoCalendar.persian);
      expect(persian.range(_on(10, 27), _on(10, 30)), '5\u20138 Aban 1405 AP');
    });

    testWidgets('date-range-picker/value: the form sends each day under its own name', (tester) async {
      final form = TestForm();
      Widget page({bool enabled = true}) => FormScope(
        registry: form,
        child: _picker(startName: 'from', endName: 'to', initialValue: _october, enabled: enabled),
      );
      await tester.pumpMono(page());
      expect(form.values, {'from': const MonoDate(2026, 10, 1), 'to': const MonoDate(2026, 10, 27)});
      expect(jsonEncode(form.values), '{"from":"2026-10-01","to":"2026-10-27"}');
      form.serverErrors = {'to': 'The last day is not available'};
      await tester.pumpAndSettle();
      expect(find.text('The last day is not available'), findsOneWidget);
      await _open(tester);
      await _tap(tester, _preset('Custom'));
      await _tap(tester, _day('5 October 2026'));
      await _tap(tester, _apply);
      expect(form.values, {'from': const MonoDate(2026, 10, 5), 'to': const MonoDate(2026, 10, 5)});
      expect(find.text('The last day is not available'), findsNothing);
      await tester.pumpMono(page(enabled: false));
      expect(form.values, isEmpty);
      await tester.pumpMono(const SizedBox());
      expect(form.fields, isEmpty);
    });

    testWidgets('date-range-picker/value: a field in a different place gives its two days to its form', (tester) async {
      final form = MonoFormController();
      addTearDown(form.dispose);
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MonoDateRangePicker(
              label: 'Period',
              today: _today,
              locale: _british,
              initialValue: _october,
              startName: 'from',
              endName: 'to',
              form: form,
            ),
            MonoForm(
              controller: form,
              scrolls: false,
              onSubmit: (_) => null,
              children: const [MonoTextField(label: 'Note', name: 'note')],
            ),
          ],
        ),
        around: _desktop,
      );
      expect(form.values, {'from': const MonoDate(2026, 10, 1), 'to': const MonoDate(2026, 10, 27), 'note': ''});
      await _open(tester);
      await _tap(tester, _preset('Today'));
      await _tap(tester, _apply);
      expect(form.values, {'from': const MonoDate(2026, 10, 28), 'to': const MonoDate(2026, 10, 28), 'note': ''});
      form.reset();
      await tester.pumpAndSettle();
      expect(form.values, {'from': const MonoDate(2026, 10, 1), 'to': const MonoDate(2026, 10, 27), 'note': ''});
    });

    testWidgets('date-range-picker/value: the range of the app shows, and null empties the field', (tester) async {
      await tester.pumpMono(_picker(value: _october));
      expect(find.text('1\u201327 Oct 2026'), findsOneWidget);
      await tester.pumpMono(_picker(value: _days(11, 2, 5)));
      expect(find.text('2\u20135 Nov 2026'), findsOneWidget);
      await tester.pumpMono(_picker());
      expect(find.text('Select the dates'), findsOneWidget);
    });
  });

  group('date-range-picker: the picker', () {
    testWidgets('date-range-picker/pick, date-range-picker/summary: the first day, the last day, and a new range', (
      tester,
    ) async {
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      expect(_summary(tester), 'Select the first day');
      await _tap(tester, _day('5 October 2026'));
      expect(_summary(tester), '5 Oct 2026 \u00b7 1 day. Select the end day');
      await _tap(tester, _day('9 October 2026'));
      expect(_summary(tester), '5\u20139 Oct 2026 \u00b7 5 days');
      await _tap(tester, _day('12 October 2026'));
      expect(_summary(tester), '12 Oct 2026 \u00b7 1 day. Select the end day');
      await _tap(tester, _day('12 October 2026'));
      expect(_summary(tester), '12 Oct 2026 \u00b7 1 day');
    });

    testWidgets('date-range-picker/summary: a screen reader hears each change', (tester) async {
      await tester.pumpMono(_picker(), around: _desktop);
      final heard = _heard(tester);
      await _open(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(heard, isEmpty);
      for (final day in ['5 October 2026', '9 October 2026']) {
        await _tap(tester, _day(day));
        await tester.pump(const Duration(seconds: 3));
      }
      await _tap(tester, find.widgetWithText(MonoButton, 'Clear'));
      await tester.pump(const Duration(seconds: 3));
      expect(heard, [
        '5 Oct 2026 \u00b7 1 day. Select the end day',
        '5\u20139 Oct 2026 \u00b7 5 days',
        'Select the first day',
      ]);
      heard.clear();
      await _tap(tester, find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == 'Next month'));
      await tester.pump(const Duration(seconds: 3));
      expect(heard, ['October 2026, November 2026']);
    });

    testWidgets('date-range-picker/swap: a second day before the first day changes places with it', (tester) async {
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      await _tap(tester, _day('9 October 2026'));
      await _tap(tester, _day('5 October 2026'));
      expect(_summary(tester), '5\u20139 Oct 2026 \u00b7 5 days');
    });

    testWidgets('date-range-picker/apply, date-range-picker/escape: only Apply changes the range', (tester) async {
      final changes = <MonoDateRange?>[];
      await tester.pumpMono(_picker(onChanged: changes.add), around: _desktop);
      await _open(tester);
      expect(_button(tester, 'Apply').onPressed, isNull);
      await _tap(tester, _day('5 October 2026'));
      await _press(tester, _escape);
      expect([_calendar, changes, _hasFocus(tester)], [findsNothing, isEmpty, true]);
      await _open(tester);
      await _tap(tester, _day('5 October 2026'));
      await tester.tapAt(const Offset(1200, 700));
      await tester.pumpAndSettle();
      expect([_calendar, changes], [findsNothing, isEmpty]);
      // A press on the trigger closes it too, and a new picker has the days of the field.
      await _open(tester);
      expect(_summary(tester), 'Select the first day');
      await _open(tester);
      expect(_calendar, findsNothing);
      await _open(tester);
      await _tap(tester, _day('5 October 2026'));
      await tester.tap(_apply);
      await tester.pump(const Duration(milliseconds: 40));
      // The content stays while the picker fades out.
      expect(
        [_summary(tester), changes],
        [
          '5 Oct 2026 \u00b7 1 day. Select the end day',
          [_days(10, 5, 5)],
        ],
      );
      await tester.pumpAndSettle();
      expect([_calendar, find.text('5 Oct 2026'), _hasFocus(tester)], [findsNothing, findsOneWidget, true]);
      // The same range is no change.
      await _open(tester);
      await _tap(tester, _apply);
      expect(changes.length, 1);
    });

    testWidgets('date-range-picker/escape, date-range-picker/clear: Apply stays the same while the picker fades out', (
      tester,
    ) async {
      final range = ValueNotifier<MonoDateRange?>(_october);
      addTearDown(range.dispose);
      await tester.pumpMono(
        ValueListenableBuilder(
          valueListenable: range,
          builder: (context, value, _) => _picker(value: value, onChanged: (next) => range.value = next),
        ),
        around: _desktop,
      );
      await _open(tester);
      await _tap(tester, find.widgetWithText(MonoButton, 'Clear'));
      await tester.tap(_apply);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect([range.value, _button(tester, 'Apply').onPressed], [null, isNotNull]);
      // The next picker has no days to apply.
      await tester.pumpAndSettle();
      await _open(tester);
      expect(_button(tester, 'Apply').onPressed, isNull);
    });

    testWidgets('date-range-picker/apply: in a low window, Apply stays in view', (tester) async {
      for (final around in [
        const Around(size: Size(1280, 340), density: MonoDensity.pointer),
        const Around(size: Size(390, 420)),
      ]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(initialValue: _october), around: around);
        await _open(tester);
        expect(_apply.hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(_apply).dy, lessThanOrEqualTo(around.size.height));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('date-range-picker/clear: Apply removes the range, but not a necessary range', (tester) async {
      final changes = <MonoDateRange?>[];
      await tester.pumpMono(
        _picker(initialValue: _october, onChanged: changes.add),
        around: _desktop,
      );
      await _open(tester);
      await _tap(tester, find.widgetWithText(MonoButton, 'Clear'));
      expect([_button(tester, 'Clear').onPressed, _on_(tester), changes], [null, isEmpty, isEmpty]);
      await _tap(tester, _apply);
      expect(
        [changes, find.text('Select the dates')],
        [
          [null],
          findsOneWidget,
        ],
      );
      await tester.pumpMono(
        _picker(key: UniqueKey(), initialValue: _october, isRequired: true),
        around: _desktop,
      );
      await _open(tester);
      await _tap(tester, find.widgetWithText(MonoButton, 'Clear'));
      expect(_button(tester, 'Apply').onPressed, isNull);
    });

    testWidgets('date-range-picker/presets: each default preset, and Custom', (tester) async {
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      for (final (label, summary) in [
        ('Today', '28 Oct 2026 \u00b7 1 day'),
        ('Yesterday', '27 Oct 2026 \u00b7 1 day'),
        ('Last 7 days', '22\u201328 Oct 2026 \u00b7 7 days'),
        ('Last 30 days', RegExp('29 Sep.* \u2013 28 Oct 2026 \u00b7 30 days')),
        ('This month', '1\u201328 Oct 2026 \u00b7 28 days'),
        ('Last month', RegExp('1\u201330 Sep.* 2026 \u00b7 30 days')),
      ]) {
        await _tap(tester, _preset(label));
        expect(
          [_summary(tester), _on_(tester)],
          [
            matches(summary),
            [label],
          ],
        );
      }
      // The calendar shows the last day of the preset.
      expect(find.text('October 2026'), findsNothing);
      expect(_day('30 September 2026'), findsOneWidget);
      // A day is not from a preset. Custom keeps the days, and moves the focus to the calendar.
      await _tap(tester, _day('2 September 2026'));
      expect(_on_(tester), ['Custom']);
      await _tap(tester, _preset('Last month'));
      await _tap(tester, _preset('Custom'));
      expect(_on_(tester), ['Custom']);
      expect(_summary(tester), contains('30 days'));
      expect(tester.widget<Calendar>(_calendar).focusNode.hasPrimaryFocus, isTrue);
    });

    testWidgets('date-range-picker/presets, date-range-picker/calendar: at midnight, today is a new day', (
      tester,
    ) async {
      addTearDown(() => deviceClock = DateTime.now);
      for (final around in [_desktop, const Around()]) {
        deviceClock = () => DateTime(2026, 10, 28, 23, 59, 30);
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const MonoDateRangePicker(label: 'Period', locale: _british),
          around: around,
        );
        await _open(tester);
        await _tap(tester, _preset('Today'));
        expect(
          [_summary(tester), _on_(tester)],
          [
            '28 Oct 2026 \u00b7 1 day',
            ['Today'],
          ],
        );
        deviceClock = () => DateTime(2026, 10, 29, 0, 0, 30);
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        // The days of the user stay.
        expect(_day('29 October 2026, today'), findsOneWidget);
        expect(
          [_summary(tester), _on_(tester)],
          [
            '28 Oct 2026 \u00b7 1 day',
            ['Yesterday'],
          ],
        );
        await tester.ensureVisible(_preset('Today'));
        await _tap(tester, _preset('Today'));
        expect(
          [_summary(tester), _on_(tester)],
          [
            '29 Oct 2026 \u00b7 1 day',
            ['Today'],
          ],
        );
      }
    });

    testWidgets('date-range-picker/presets: the preset of the range is on, also with two equal presets', (
      tester,
    ) async {
      MonoDateRangePreset preset(String id, String label) =>
          MonoDateRangePreset(id: id, label: label, range: (_) => _october);
      await tester.pumpMono(
        _picker(initialValue: _october, presets: [preset('a', 'Quarter'), preset('b', 'Season')]),
        around: _desktop,
      );
      await _open(tester);
      expect(_on_(tester), ['Quarter']);
      await _tap(tester, _preset('Season'));
      expect(_on_(tester), ['Season']);
      await tester.pumpMono(
        _picker(key: UniqueKey(), presets: const []),
        around: _desktop,
      );
      await _open(tester);
      expect(_preset('Custom'), findsNothing);
    });

    testWidgets(
      'date-range-picker/presets: the selected preset is in view after the phone turns two times, and with a large text',
      (tester) async {
        final field = Align(
          alignment: Alignment.topCenter,
          child: MonoDateRangePicker(
            label: 'Days',
            initialValue: MonoDateRange(const MonoDate(2026, 3, 18), const MonoDate(2026, 4, 3)),
          ),
        );
        Future<void> check(Around around) async {
          await tester.pumpMono(field, around: around, alignment: null);
          await tester.pumpAndSettle();
          final chip = tester.getRect(find.text('Custom').last);
          expect(chip.left, greaterThanOrEqualTo(0), reason: '$around');
          expect(chip.right, lessThanOrEqualTo(around.size.width), reason: '$around');
        }

        await tester.pumpMono(field, alignment: null);
        await tester.tap(find.byType(MonoDateRangePicker));
        await tester.pumpAndSettle();
        for (final around in const [
          Around(),
          Around(size: Windows.landscape),
          Around(),
          Around(textSize: 2),
          Around(),
        ]) {
          await check(around);
        }
      },
    );

    testWidgets('date-range-picker/presets: the selected preset is in view', (tester) async {
      await tester.pumpMono(_picker(initialValue: _october));
      await _open(tester);
      final chip = tester.getRect(_preset('Custom'));
      expect(chip.right, lessThanOrEqualTo(390 - 16));
      await tester.drag(_preset('Custom'), const Offset(900, 0));
      await tester.pumpAndSettle();
      await _tap(tester, _preset('Today'));
      expect(tester.getRect(_preset('Today')).left, 16);
    });

    testWidgets('date-range-picker/calendar: the limits are also the limits of a preset', (tester) async {
      await tester.pumpMono(
        _picker(min: _on(10, 10), max: _on(10, 27)),
        around: _desktop,
      );
      await _open(tester);
      final today = tester.widget<Pressable>(_preset('Today'));
      expect([today.onPressed, tester.widget<Pressable>(_preset('Last month')).onPressed], [null, null]);
      await _tap(tester, _preset('This month'));
      expect(_summary(tester), '10\u201327 Oct 2026 \u00b7 18 days');
      await tester.tap(_day('9 October 2026'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_summary(tester), '10\u201327 Oct 2026 \u00b7 18 days');
      // The keys of the date picker.
      tester.widget<Calendar>(_calendar).focusNode.requestFocus();
      await _press(tester, _down);
      await _press(tester, _enter);
      expect(_summary(tester), '17 Oct 2026 \u00b7 1 day. Select the end day');
    });

    testWidgets('date-range-picker/months: two months from 1024 px, and one month from 768 px', (tester) async {
      await tester.pumpMono(_picker(initialValue: _october), around: _desktop);
      await _open(tester);
      expect([find.text('September 2026'), find.text('October 2026')], [findsOneWidget, findsOneWidget]);
      final next = find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == 'Next month');
      await _tap(tester, next);
      expect([find.text('October 2026'), find.text('November 2026')], [findsOneWidget, findsOneWidget]);
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(initialValue: _october), around: _tablet);
      await _open(tester);
      expect([find.text('September 2026'), find.text('October 2026')], [findsNothing, findsOneWidget]);
      expect(find.byType(RaisedBox), findsOneWidget);
      // A first month with no permitted day does not show.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_picker(min: _today), around: _desktop);
      await _open(tester);
      expect([find.text('September 2026'), find.text('November 2026')], [findsNothing, findsOneWidget]);
    });

    testWidgets('date-range-picker/sheet: chips, one month, a swipe, and Apply at the bottom edge', (tester) async {
      final changes = <MonoDateRange?>[];
      await tester.pumpMono(_picker(initialValue: _october, onChanged: changes.add));
      await _open(tester);
      expect([find.byType(RaisedBox), find.byType(MonoChip)], [findsNothing, findsNWidgets(7)]);
      expect(_day('31 October 2026').hitTestable(), findsOneWidget);
      expect(tester.getSize(_apply).width, 390 - 32);
      await tester.drag(_day('13 October 2026'), const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(find.text('September 2026'), findsOneWidget);
      await _tap(tester, _day('3 September 2026'));
      await _tap(tester, _day('4 September 2026'));
      // The phone turns, and the days stay.
      await tester.pumpMono(
        _picker(initialValue: _october, onChanged: changes.add),
        around: const Around(size: Size(844, 390)),
      );
      await tester.pumpAndSettle();
      expect(_summary(tester), contains('2 days'));
      await _tap(tester, _apply);
      expect(
        [_calendar, changes],
        [
          findsNothing,
          [_days(9, 3, 4)],
        ],
      );
    });

    testWidgets('date-range-picker/band: the two ends have the accent fill, and a band connects them', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(_picker(initialValue: _days(10, 5, 9)), around: _desktop);
      await _open(tester);
      final mono = tester.element(_trigger).mono;
      Finder bandOf(int day) => find.descendant(
        of: _calendar,
        matching: find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == mono.color.accentSoft),
      );
      expect(bandOf(5), findsNWidgets(5));
      BoxDecoration look(int day) =>
          tester
                  .widget<DecoratedBox>(
                    find.descendant(of: _day('$day October 2026'), matching: find.byType(DecoratedBox)).last,
                  )
                  .decoration
              as BoxDecoration;
      expect([look(5).color, look(7).color, look(9).color], [mono.color.accent, null, mono.color.accent]);
      for (final (day, isOn) in [(5, 'True'), (7, 'True'), (9, 'True'), (10, 'False')]) {
        final node = tester.getSemantics(_day('$day October 2026'));
        expect('${node.flagsCollection.isSelected}', contains(isOn), reason: '$day');
      }
      // The band starts in the middle of the first day.
      expect(tester.getRect(bandOf(5).first).left, tester.getCenter(_day('5 October 2026')).dx);
      await _tap(tester, _day('14 October 2026'));
      await _tap(tester, _day('14 October 2026'));
      expect(bandOf(14), findsNothing);
      semantics.dispose();
    });

    testWidgets('date-range-picker/layer: above a dialog, a press outside closes only the picker', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpMono(const SizedBox(), around: _desktop, navigatorKey: key);
      final sheet = showMonoSheet<void>(context: key.currentContext!, title: 'Report', builder: (_) => _picker());
      await tester.pumpAndSettle();
      await _open(tester);
      expect(_day('5 October 2026').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect([_calendar, find.text('Report')], [findsNothing, findsOneWidget]);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      await sheet;
    });
  });

  group('date-range-picker: the field', () {
    testWidgets('date-range-picker/role: a button with its value, a dialog, and a group of presets', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpMono(
        _picker(initialValue: _october, help: 'The days of the report'),
        around: _desktop,
      );
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('^Period')).last);
      final data = node.getSemanticsData();
      expect('${data.label} ${data.value} ${data.hint}', contains('1\u201327 Oct 2026'));
      expect('${data.label} ${data.value} ${data.hint}', contains('The days of the report'));
      expect('${data.flagsCollection.isExpanded}', contains('False'));
      await _open(tester);
      final dialogs = tester.widgetList<Semantics>(find.ancestor(of: _calendar, matching: _labelled('Period')));
      expect(dialogs.any((widget) => widget.properties.scopesRoute ?? false), isTrue);
      expect(find.bySemanticsLabel('Presets'), findsOneWidget);
      final custom = tester.getSemantics(_preset('Custom'));
      expect('${custom.flagsCollection.isSelected}', contains('True'));
      semantics.dispose();
    });

    testWidgets('date-range-picker/field, date-range-picker/density: the look of a text field', (tester) async {
      for (final (around, height, day) in [(_desktop, 32.0, 36.0), (const Around(), 44.0, 44.0)]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(), around: around);
        final mono = tester.element(_trigger).mono;
        final box = _box(tester);
        expect([box.color, _line(tester)], [mono.color.surface, mono.color.fieldLine]);
        final outer = tester.getRect(find.byType(SmoothBox).first);
        expect(outer.height, height);
        final icon = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.calendar);
        final chevron = find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.chevron);
        expect([tester.getRect(icon).left - outer.left, outer.right - tester.getRect(chevron).right], [13, 13]);
        await _open(tester);
        expect(tester.getSize(_preset('Today')).height, height);
        expect(tester.getSize(_apply).height, height);
        final ring = find.descendant(of: _day('5 October 2026'), matching: find.byType(FocusRing));
        expect(tester.getSize(ring), Size(day, day));
      }
    });

    testWidgets('date-range-picker/field: a large text goes to a second line', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: MonoDateRange(_on(9, 28), _on(10, 27))),
        around: const Around(size: Size(320, 700), textSize: 2),
      );
      expect(tester.getSize(find.byType(SmoothBox).first).height, greaterThan(80));
      await _open(tester);
      expect(tester.takeException(), isNull);
      expect(_apply.hitTestable(), findsOneWidget);
    });

    testWidgets('date-range-picker/direction: the presets are at the right, and the months go to the left', (
      tester,
    ) async {
      await tester.pumpMono(
        _picker(initialValue: _october, locale: const Locale('ar', 'EG')),
        around: _desktop.copyWith(direction: TextDirection.rtl),
      );
      await _open(tester);
      expect(tester.getCenter(_preset('Today')).dx, greaterThan(tester.getCenter(_calendar).dx));
      final titles = tester
          .widgetList<Text>(find.descendant(of: _calendar, matching: find.byType(Text)))
          .where((text) => RegExp('[\u0660-\u0669]{4}').hasMatch(text.data!))
          .toList();
      expect(titles.length, 2);
      expect(
        tester.getCenter(find.byWidget(titles.first)).dx,
        greaterThan(tester.getCenter(find.byWidget(titles.last)).dx),
      );
    });

    testWidgets('date-range-picker/direction: a screen reader reads the months from right to left', (tester) async {
      await tester.pumpMono(
        _picker(initialValue: _october, locale: const Locale('ar', 'EG')),
        around: _desktop,
      );
      await _open(tester);
      final nodes = tester.semantics.simulatedAccessibilityTraversal().toList();
      final previous = nodes.indexWhere((node) => node.label == 'Previous month');
      final next = nodes.indexWhere((node) => node.label == 'Next month');
      final months = [
        for (final (index, node) in nodes.indexed)
          if (node.headingLevel == 3) index,
      ];
      expect(months, hasLength(2));
      expect([previous < months.first, next > previous], [true, true]);
    });

    testWidgets('date-range-picker/motion: the picker grows and fades in 150 ms, or it only fades', (tester) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(_picker(), around: _desktop.copyWith(reducedMotion: reduced));
        await tester.tap(_trigger);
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

    testWidgets('date-range-picker/moment: open, one select for each press, close, and error', (tester) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        final moments = await tester.pumpMono(_picker(), around: around);
        List<MonoMoment> last() {
          final all = [for (final event in moments) event.moment];
          moments.clear();
          return all;
        }

        await _open(tester);
        expect(last(), [MonoMoment.open], reason: '$around');
        await _tap(tester, _day('5 October 2026'));
        expect(last(), [MonoMoment.select], reason: '$around');
        await _tap(tester, _preset('Last month'));
        expect(last(), [MonoMoment.select], reason: '$around');
        await _press(tester, _escape);
        expect(last(), [MonoMoment.close], reason: '$around');
        await tester.pumpMono(_picker(error: 'Select a shorter period'), around: around);
        await tester.pumpAndSettle();
      }
      final moments = await tester.pumpMono(_picker(key: const ValueKey(1)), around: _desktop);
      await tester.pumpMono(
        _picker(key: const ValueKey(1), error: 'Select a shorter period'),
        around: _desktop,
      );
      await tester.pumpMono(
        _picker(key: const ValueKey(1), error: 'A new text'),
        around: _desktop,
      );
      await tester.pumpAndSettle();
      expect(moments.where((event) => event.moment == MonoMoment.error).length, lessThanOrEqualTo(1));
    });

    testWidgets('date-range-picker/no-direct-feedback: with no listener, the platform gets no haptic', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_picker(), around: _desktop);
      await _open(tester);
      await _tap(tester, _preset('Today'));
      await _tap(tester, _apply);
      expect([find.text('28 Oct 2026'), calls], [findsOneWidget, isEmpty]);
    });
  });

  group('date-range-picker: the states', () {
    testWidgets('date-range-picker/disabled: no picker, no value, no error, and the cause', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(
            initialValue: _october,
            startName: 'from',
            endName: 'to',
            enabled: false,
            error: 'Wrong',
            disabledReason: 'The report is complete',
          ),
        ),
      );
      final mono = tester.element(_trigger).mono;
      expect(_box(tester).color, mono.color.bg);
      expect(
        tester
            .widget<Opacity>(find.ancestor(of: find.byType(SmoothBox).first, matching: find.byType(Opacity)).first)
            .opacity,
        mono.opacity.disabled,
      );
      await tester.tap(_trigger, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect([_calendar, form.values, form.check()], [findsNothing, isEmpty, true]);
      expect([find.text('The report is complete'), find.text('Wrong')], [findsOneWidget, findsNothing]);
    });

    testWidgets('date-range-picker/disabled-focus: the field keeps the focus, and its picker closes', (tester) async {
      final form = TestForm();
      final told = <bool>[];
      Widget page({required bool enabled}) => FormScope(
        registry: form,
        child: _picker(initialValue: _october, startName: 'from', enabled: enabled, onFocusChange: told.add),
      );
      await tester.pumpMono(page(enabled: true), around: _desktop);
      await tester.click(_trigger);
      await tester.pumpAndSettle();
      expect(_calendar, findsOneWidget);
      await tester.pumpMono(page(enabled: false), around: _desktop);
      await tester.pumpAndSettle();
      expect(
        [_calendar, _hasFocus(tester), told],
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

    testWidgets('date-range-picker/error: the message, the danger border, and the end of a press', (tester) async {
      final semantics = tester.ensureSemantics();
      Widget page(String? error) => _picker(help: 'Help', error: error);
      await tester.pumpMono(page('Select a shorter period'));
      expect([find.text('Select a shorter period'), find.text('Help')], [findsOneWidget, findsNothing]);
      expect(_line(tester), tester.element(_trigger).mono.color.danger);
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('^Period')).last).getSemanticsData();
      expect('${node.label} ${node.value} ${node.hint}', contains('Select a shorter period'));
      final gesture = await tester.startGesture(const Offset(200, 600));
      await tester.pumpMono(page(null));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Select a shorter period'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Select a shorter period'), findsNothing);
      semantics.dispose();
    });

    testWidgets('date-range-picker/required: a screen reader tells it, and the form examines nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(isRequired: true, startName: 'from'),
        ),
      );
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('^Period')).last).getSemanticsData();
      expect('${node.label} ${node.value} ${node.hint}', contains('Required'));
      expect(form.check(), isTrue);
      semantics.dispose();
    });

    testWidgets('date-range-picker/field-focus: the trigger and the picker are one field', (tester) async {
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
        await tester.showKeyboard(find.byType(EditableText));
        await _open(tester);
        await _tap(tester, _preset('Today'));
        await _tap(tester, _apply);
        expect(told, ['B in', 'B out', 'A in'], reason: '$around');
        await tester.tap(find.byType(EditableText));
        await tester.pumpAndSettle();
        expect(told, ['B in', 'B out', 'A in', 'A out', 'B in'], reason: '$around');
      }
    });

    testWidgets('date-range-picker/field-focus: with autofocus, the field has the focus, and the picker stays closed', (
      tester,
    ) async {
      for (final around in [_desktop, const Around()]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(
          const MonoDateRangePicker(label: 'Period', today: _today, autofocus: true),
          around: around,
        );
        expect([_hasFocus(tester), _calendar], [true, findsNothing]);
      }
    });

    testWidgets('date-range-picker/field-focus: Tab goes through the picker, and then to the next field', (
      tester,
    ) async {
      final told = <String>[];
      await tester.pumpMono(
        Column(
          children: [
            _picker(initialValue: _october, onFocusChange: (focused) => told.add(focused ? 'A in' : 'A out')),
            MonoTextField(label: 'B', onFocusChange: (focused) => told.add(focused ? 'B in' : 'B out')),
          ],
        ),
        around: _desktop,
      );
      await _press(tester, _tab);
      await _press(tester, _down);
      expect(tester.widget<Calendar>(_calendar).focusNode.hasPrimaryFocus, isTrue);
      await _press(tester, _tab);
      await _press(tester, _tab);
      expect(
        [_calendar, told],
        [
          findsOneWidget,
          ['A in'],
        ],
      );
      await _press(tester, _tab);
      expect(
        [_calendar, told],
        [
          findsNothing,
          ['A in', 'A out', 'B in'],
        ],
      );
    });

    testWidgets('date-range-picker/reset: the first range comes back with no moment', (tester) async {
      final form = TestForm();
      final moments = await tester.pumpMono(
        FormScope(
          registry: form,
          child: _picker(initialValue: _october, startName: 'from', endName: 'to'),
        ),
        around: _desktop,
      );
      await _open(tester);
      await _tap(tester, _preset('Today'));
      await _tap(tester, _apply);
      expect(form.values, {'from': const MonoDate(2026, 10, 28), 'to': const MonoDate(2026, 10, 28)});
      moments.clear();
      form.reset();
      await tester.pumpAndSettle();
      expect(
        [form.values, moments],
        [
          {'from': const MonoDate(2026, 10, 1), 'to': const MonoDate(2026, 10, 27)},
          isEmpty,
        ],
      );
    });
  });

  testWidgets('date-range-picker/error: the summary counts two wrong days of one field as one field', (tester) async {
    await tester.pumpMono(
      MonoForm(
        onSubmit: (_) => null,
        validator: (data) => {
          'from': data['from'] == null ? 'Select the first day.' : null,
          'to': data['to'] == null ? 'Select the last day.' : null,
        },
        children: [_picker(startName: 'from', endName: 'to')],
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Correct 1 field to continue'), findsOneWidget);
    expect(find.textContaining('Select the first day.', findRichText: true), findsWidgets);
    expect(find.textContaining('Select the last day.', findRichText: true), findsNothing);
  });

  for (final name in ['from', 'to']) {
    testWidgets('date-range-picker/error: an error of the form for "$name" shows when the user leaves the field', (
      tester,
    ) async {
      await tester.pumpMono(
        MonoForm(
          onSubmit: (_) => null,
          validator: (data) => {name: 'This day is a holiday.', 'other': 'Enter a value.'},
          children: [
            _picker(startName: 'from', endName: 'to', initialValue: _october),
            const MonoTextField(label: 'Other', name: 'other'),
          ],
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('This day is a holiday.'), findsNothing);
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(find.text('This day is a holiday.'), findsOneWidget);
      expect(find.text('Enter a value.'), findsNothing);
    });
  }
}
