import 'package:flutter/services.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<bool>(
  'checkbox',
  first: false,
  second: true,
  formValue: (value) => value ? true : null,
  enter: (tester, field) => tester.tap(field),
  other: (tester, field) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
  },
  build: (props) => MonoCheckbox(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue ?? false,
    onChanged: props.onChanged,
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator,
  ),
);
