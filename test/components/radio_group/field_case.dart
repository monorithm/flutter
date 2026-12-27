import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'radio-group',
  first: 'pickup',
  second: 'delivery',
  enter: (tester, field) => tester.tap(find.descendant(of: field, matching: find.text('Delivery'))),
  other: (tester, field) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
  },
  build: (props) => MonoRadioGroup<String>(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue,
    onChanged: props.onChanged == null ? null : (value) => props.onChanged!(value!),
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (value) => value == null ? null : props.validator!(value),
    options: const [
      MonoRadioGroupOption(value: 'pickup', label: 'Pickup'),
      MonoRadioGroupOption(value: 'delivery', label: 'Delivery'),
    ],
  ),
);
