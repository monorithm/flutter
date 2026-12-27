import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';
import 'fields.dart' show compose;

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'text-field',
  first: 'Sam',
  second: 'Sam R',
  enter: (tester, field) => tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), 'Sam R'),
  other: (tester, field) async {
    await tester.showKeyboard(find.descendant(of: field, matching: find.byType(EditableText)));
    compose(tester, 'Sam R', const TextRange(start: 4, end: 5));
    await tester.pump();
    compose(tester, 'Sam R', TextRange.empty);
  },
  build: (props) => MonoTextField(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue ?? '',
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
