import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<MonoDateRange>(
  'date-range-picker',
  first: MonoDateRange(const MonoDate(2026, 10, 1), const MonoDate(2026, 10, 27)),
  second: MonoDateRange(const MonoDate(2026, 10, 28), const MonoDate(2026, 10, 28)),
  enter: (tester, field) async {
    await tester.tap(find.descendant(of: field, matching: find.byType(MonoIcon)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
  },
  formValue: (value) => value.start.toString(),
  build: (props) => MonoDateRangePicker(
    label: props.label,
    locale: const Locale('en', 'GB'),
    today: const MonoDate(2026, 10, 28),
    // The preset of the current day is in view.
    presets: [MonoDateRangePreset(id: 'today', label: 'Today', range: (today) => MonoDateRange(today, today))],
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (range) {
      if (range != null) props.onChanged?.call(range);
    },
    startName: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (range) => range == null ? null : props.validator!(range),
  ),
);
