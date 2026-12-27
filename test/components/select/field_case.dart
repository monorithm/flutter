import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

import '../../common/field_tests.dart';

const _options = [
  MonoSelectOption(value: 'home', label: 'Home'),
  MonoSelectOption(value: 'garden', label: 'Garden'),
  MonoSelectOption(value: 'office', label: 'Office'),
];

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'select',
  first: 'home',
  second: 'garden',
  enter: (tester, field) async {
    await tester.tap(find.descendant(of: field, matching: find.byType(Pressable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(of: find.text('Garden', findRichText: true), matching: find.byType(OptionRow)));
    await tester.pumpAndSettle();
  },
  other: (tester, field) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  },
  build: (props) => MonoSelect<String>(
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
