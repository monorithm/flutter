import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';
import 'keys.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'code-entry',
  first: '123456',
  second: '123457',
  enter: (tester, field) => tester.enterText(entryIn(field), '123457'),
  other: (tester, field) async {
    await tester.tap(boxIn(field, 5));
    await tester.pump();
    await tester.type('7');
  },
  build: (props) => MonoCodeEntry(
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
