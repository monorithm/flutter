import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<int>(
  'stepper',
  first: 1,
  second: 2,
  enter: (tester, field) => tester.tap(find.descendant(of: field, matching: find.byType(Pressable)).last),
  other: (tester, field) async {
    // The decrease button, then the increase button.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  },
  build: (props) => MonoStepper<int>(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue,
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
