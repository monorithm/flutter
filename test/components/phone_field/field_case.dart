import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'phone-field',
  first: '+4930123456',
  second: '+4930654321',
  enter: (tester, field) async {
    await tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), '030 654321');
    await tester.pump();
  },
  other: (tester, field) async {
    await tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), '+49 (30) 65-43-21');
    await tester.pump();
  },
  build: (props) => MonoPhoneField(
    label: props.label,
    defaultCountry: 'DE',
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (value) => props.onChanged?.call(value ?? ''),
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (value) => props.validator!(value ?? ''),
  ),
);
