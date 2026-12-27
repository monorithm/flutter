import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'option-group',
  first: 's',
  second: 'm',
  hasValidator: true,
  enter: (tester, field) => tester.tap(find.descendant(of: field, matching: find.text('Medium')).last),
  other: (tester, field) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
  },
  build: (props) => MonoOptionGroup<String>(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (value) {
      if (value != null) props.onChanged?.call(value);
    },
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (value) => value == null ? null : props.validator!(value),
    options: const [
      MonoOptionGroupOption(value: 's', label: 'Small'),
      MonoOptionGroupOption(value: 'm', label: 'Medium'),
    ],
  ),
);
