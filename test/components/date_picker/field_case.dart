import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<MonoDate>(
  'date-picker',
  first: const MonoDate(2026, 10, 27),
  second: const MonoDate(2026, 11, 3),
  enter: (tester, field) async {
    await tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), '3/11/2026');
    await tester.pump();
  },
  other: (tester, field) async {
    await tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), '2026-11-03');
    await tester.pump();
  },
  formValue: (value) => value.toString(),
  build: (props) => MonoDatePicker(
    label: props.label,
    locale: const Locale('en', 'GB'),
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (date) {
      if (date != null) props.onChanged?.call(date);
    },
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (date) => date == null ? null : props.validator!(date),
  ),
);
