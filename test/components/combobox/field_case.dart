import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/components/combobox/search_box.dart';

import '../../common/field_tests.dart';

const _options = [
  MonoComboboxOption(value: 'home', label: 'Home'),
  MonoComboboxOption(value: 'garden', label: 'Garden'),
  MonoComboboxOption(value: 'office', label: 'Office'),
];

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'combobox',
  first: 'home',
  second: 'garden',
  enter: (tester, field) async {
    await tester.tap(find.descendant(of: field, matching: find.byType(SearchBox)));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(of: find.text('Garden', findRichText: true), matching: find.byType(OptionRow)));
    await tester.pumpAndSettle();
  },
  other: (tester, field) async {
    await tester.tap(find.descendant(of: field, matching: find.byType(SearchBox)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'gar');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  },
  build: (props) => MonoCombobox<String>(
    label: props.label,
    options: _options,
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (value) => props.onChanged?.call(value!),
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (value) => props.validator!(value!),
  ),
);
