import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

import '../../common/common_tests.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

MonoDate _on(int day) => MonoDate(2026, 10, day);
MonoDateRange _days(int first, int last) => MonoDateRange(_on(first), _on(last));
final MonoDateRange _saved = _days(5, 20);

void main() {
  late TestForm form;
  late List<MonoDateRange?> changes;
  setUp(() {
    form = TestForm();
    changes = [];
  });

  Widget field({
    MonoDateRange? value,
    MonoDateRange? initialValue,
    int? min,
    int? max,
    String? error,
    bool enabled = true,
    ValueChanged<MonoDateRange?>? onChanged,
  }) => FormScope(
    registry: form,
    child: MonoDateRangePicker(
      label: 'Stay',
      locale: const Locale('en', 'GB'),
      today: _on(28),
      startName: 'from',
      endName: 'to',
      value: value,
      initialValue: initialValue,
      onChanged: onChanged ?? changes.add,
      min: min == null ? null : _on(min),
      max: max == null ? null : _on(max),
      error: error,
      enabled: enabled,
    ),
  );

  Future<void> show(WidgetTester tester, Widget field) => tester.pumpMono(field, around: _desktop);

  /// Selects a range in the calendar. With no days, only a press on Apply.
  Future<void> apply(WidgetTester tester, [MonoDateRange? days]) async {
    await tester.tap(find.byType(FieldBox).first);
    await tester.pumpAndSettle();
    for (final day in [?days?.start, ?days?.end]) {
      await tester.tap(
        find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.label == '${day.day} October 2026'),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(MonoButton, 'Apply'));
    await tester.pumpAndSettle();
  }

  /// Examines the form, and gives the error that shows.
  Future<String?> check(WidgetTester tester) async {
    final isCorrect = form.check();
    await tester.pumpAndSettle();
    final error = form.fields.map((field) => field.shownError).nonNulls.firstOrNull;
    expect(isCorrect, error == null);
    if (error != null) expect(find.text(error), findsOneWidget);
    return error;
  }

  const sent = {'from': MonoDate(2026, 10, 5), 'to': MonoDate(2026, 10, 20)};

  testWidgets('date-range-picker/calendar: a range of the app that is not permitted stays, and the form sends it', (
    tester,
  ) async {
    for (final (min, max) in [(10, null), (null, 15), (10, 15), (25, null), (null, 2)]) {
      await show(tester, const SizedBox());
      await show(tester, field(value: _saved, min: min, max: max));
      expect([await check(tester), form.values], [null, sent], reason: '$min to $max');
    }
    // The first limits of the app, and a change of a limit that never permitted the day.
    await show(tester, const SizedBox());
    await show(tester, field(value: _saved));
    await show(tester, field(value: _saved, min: 10, max: 15));
    await show(tester, field(value: _saved, min: 12, max: 14));
    expect([await check(tester), form.values, changes], [null, sent, isEmpty]);
  });

  testWidgets('date-range-picker/calendar: a first day after the last day gives a message to the developer', (
    tester,
  ) async {
    final message = isA<AssertionError>().having(
      (error) => '${error.message}',
      'message',
      allOf(contains('Stay'), contains('2026-10-20'), contains('2026-10-10')),
    );
    await show(tester, field(min: 20, max: 10));
    expect(tester.takeException(), message);
    // New limits of the app. One permitted day is correct.
    await show(tester, const SizedBox());
    await show(tester, field(initialValue: _days(1, 2), min: 10, max: 10));
    expect(tester.takeException(), isNull);
    await show(tester, field(initialValue: _days(1, 2)));
    await apply(tester, _saved);
    await show(tester, field(initialValue: _days(1, 2), min: 20, max: 10));
    expect(tester.takeException(), message);
    // With correct limits, the field shows again, and it still has the range of the user.
    await show(tester, field(initialValue: _days(1, 2), min: 1, max: 20));
    expect([tester.takeException(), form.values], [isNull, sent]);
    expect(find.text('5\u201320 Oct 2026'), findsOneWidget);
  });

  testWidgets('date-range-picker/calendar: a limit that moves past a day of the range stops the form', (tester) async {
    for (final (min, max, message) in [
      (10, 30, 'Select 10 Oct 2026 or a later date'),
      (25, 30, 'Select 25 Oct 2026 or a later date'),
      (1, 15, 'Select 15 Oct 2026 or an earlier date'),
      (1, 3, 'Select 3 Oct 2026 or an earlier date'),
    ]) {
      await show(tester, const SizedBox());
      await show(tester, field(value: _saved, min: 1, max: 30));
      expect(await check(tester), isNull);
      await show(tester, field(value: _saved, min: min, max: max));
      // The range stays, and the error waits for the form.
      expect([find.text('5\u201320 Oct 2026'), find.text(message)], [findsOneWidget, findsNothing]);
      expect([await check(tester), form.values, changes], [message, sent, isEmpty]);
    }
    // The first day was before the limit at the start. Then the limit moves past the last day.
    await show(tester, const SizedBox());
    await show(tester, field(value: _saved, min: 10));
    expect(await check(tester), isNull);
    await show(tester, field(value: _saved, min: 25));
    expect(await check(tester), 'Select 25 Oct 2026 or a later date');
  });

  testWidgets('date-range-picker/calendar, date-range-picker/error: the error of a limit follows the limit', (
    tester,
  ) async {
    const message = 'Select 10 Oct 2026 or a later date';
    await show(tester, field(initialValue: _saved, min: 1));
    await show(tester, field(initialValue: _saved, min: 10));
    expect(await check(tester), message);
    await show(tester, field(initialValue: _saved, min: 12));
    expect([find.text(message), find.text('Select 12 Oct 2026 or a later date')], [findsNothing, findsOneWidget]);
    // The error of the app comes first. Below it, the error of the limit goes away with the limit.
    await show(tester, field(initialValue: _saved, min: 12, error: 'The hotel is full'));
    expect([find.text('The hotel is full'), find.textContaining('a later date')], [findsOneWidget, findsNothing]);
    await show(tester, field(initialValue: _saved, min: 5, error: 'The hotel is full'));
    await show(tester, field(initialValue: _saved, min: 5));
    expect([find.textContaining('a later date'), await check(tester)], [findsNothing, null]);
    // It is the same while the field is disabled.
    await show(tester, field(initialValue: _saved, min: 10));
    expect(await check(tester), message);
    await show(tester, field(initialValue: _saved, min: 10, enabled: false));
    await show(tester, field(initialValue: _saved, min: 4, enabled: false));
    expect([find.text(message), form.check()], [findsNothing, true]);
    await show(tester, field(initialValue: _saved, min: 4));
    expect([find.text(message), await check(tester)], [findsNothing, null]);
    // The range had a first permitted day before. Thus the next one counts, also when the app had none for some time.
    await show(tester, field(initialValue: _saved));
    expect(await check(tester), isNull);
    await show(tester, field(initialValue: _saved, min: 10));
    expect([await check(tester), changes], [message, isEmpty]);
    // After a reset, it is a new range of the app.
    form.reset();
    await tester.pumpAndSettle();
    expect([await check(tester), form.values], [null, sent]);
  });

  testWidgets('date-range-picker/calendar: each new limit stops the form for a range that the user applied', (
    tester,
  ) async {
    const message = 'Select 10 Oct 2026 or a later date';
    await show(tester, field(initialValue: _days(1, 2)));
    await apply(tester, _saved);
    expect(changes, [_saved]);
    await show(tester, field(initialValue: _days(1, 2), min: 10));
    expect(await check(tester), message);
    // The first range comes back, and it is a range of the app.
    form.reset();
    await tester.pumpAndSettle();
    expect(
      [await check(tester), form.values],
      [
        null,
        const {'from': MonoDate(2026, 10, 1), 'to': MonoDate(2026, 10, 2)},
      ],
    );

    // A saved range that the user applies again is a range of the user.
    await show(tester, const SizedBox());
    await show(tester, field(initialValue: _saved));
    await apply(tester);
    await show(tester, field(initialValue: _saved, min: 10));
    expect(await check(tester), message);
    // But not when the limits do not permit it: the user changed nothing.
    await show(tester, const SizedBox());
    await show(tester, field(initialValue: _saved, min: 10));
    await apply(tester);
    expect([await check(tester), form.values], [null, sent]);
  });

  testWidgets('date-range-picker/calendar: the app gives the range of the user back, or a different range', (
    tester,
  ) async {
    const message = 'Select 10 Oct 2026 or a later date';
    final range = ValueNotifier<MonoDateRange?>(_days(1, 2));
    addTearDown(range.dispose);
    var takes = true;
    Widget page({int? min}) => ValueListenableBuilder(
      valueListenable: range,
      builder: (context, value, _) => field(
        value: value,
        min: min,
        onChanged: (next) {
          if (takes) range.value = next;
        },
      ),
    );
    await show(tester, page());
    await apply(tester, _saved);
    await show(tester, page(min: 10));
    expect([range.value, await check(tester)], [_saved, message]);
    // A new range of the app. Its limits do not permit it, and the form sends it.
    range.value = _days(1, 2);
    await tester.pumpAndSettle();
    expect(await check(tester), isNull);
    range.value = _saved;
    await tester.pumpAndSettle();
    expect(await check(tester), isNull);
    // The app refuses the range of the user, and the limit was past the range of the app before.
    await show(tester, page(min: 4));
    await show(tester, page(min: 10));
    expect(await check(tester), message);
    takes = false;
    await apply(tester, _days(12, 14));
    expect([range.value, await check(tester)], [_saved, message]);
  });
}
