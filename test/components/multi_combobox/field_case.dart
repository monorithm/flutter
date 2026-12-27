import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/combobox/combobox_option.dart';
import 'package:monorithm_ui/src/components/multi_combobox/multi_combobox.dart';

import '../../common/field_tests.dart';

const _options = [
  MonoComboboxOption(value: 'home', label: 'Home'),
  MonoComboboxOption(value: 'garden', label: 'Garden'),
  MonoComboboxOption(value: 'office', label: 'Office'),
];

const _first = ['home'];

Future<void> _open(WidgetTester tester, Finder field) async {
  await tester.tap(find.descendant(of: field, matching: find.byType(FieldBox)));
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MonoButton, 'Done'));
  await tester.pumpAndSettle();
}

/// The field for the common tests of all fields.
final fieldCase = FieldCase<List<String>>(
  'multi-combobox',
  first: _first,
  second: const ['home', 'garden'],
  formValue: (values) => values.isEmpty ? null : values,
  enter: (tester, field) async {
    await _open(tester, field);
    final option = find.ancestor(of: find.text('Garden', findRichText: true), matching: find.byType(OptionRow));
    await tester.tap(option);
    await _close(tester);
  },
  other: (tester, field) async {
    await _open(tester, field);
    await tester.enterText(find.byType(EditableText).last, 'gar');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _close(tester);
  },
  build: (props) => MonoMultiCombobox<String>(
    label: props.label,
    options: _options,
    value: props.value,
    initialValue: props.initialValue ?? const [],
    onChanged: props.onChanged,
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    // The app gets a list that it can change. Such a list is equal only to itself, and the common test compares the value.
    validator: props.validator == null
        ? null
        : (values) => props.validator!(listEquals(values, _first) ? _first : values),
  ),
);
