import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'field_tests.dart';

Future<void> _tap(WidgetTester tester, Finder field) => tester.tap(field);

Future<void> _space(WidgetTester tester, Finder field) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyEvent(LogicalKeyboardKey.space);
}

/// Each field of the package. The tests of `all_fields_test.dart` fail when a field is not in this list.
final List<FieldCase<Object>> fieldCases = [
  FieldCase<bool>(
    'switch',
    first: false,
    second: true,
    formValue: (value) => value ? true : null,
    hasValidator: false,
    enter: _tap,
    other: _space,
    build: (props) => MonoSwitch(
      label: props.label,
      value: props.value,
      initialValue: props.initialValue ?? false,
      onChanged: props.onChanged,
      name: props.name,
      enabled: props.enabled,
      error: props.error,
    ),
  ),
  FieldCase<bool>(
    'checkbox',
    first: false,
    second: true,
    formValue: (value) => value ? true : null,
    enter: _tap,
    other: _space,
    build: (props) => MonoCheckbox(
      label: props.label,
      value: props.value,
      initialValue: props.initialValue ?? false,
      onChanged: props.onChanged,
      name: props.name,
      enabled: props.enabled,
      error: props.error,
      validator: props.validator,
    ),
  ),
  FieldCase<String>(
    'segmented-control',
    first: 'list',
    second: 'map',
    hasError: false,
    enter: (tester, field) => tester.tap(find.descendant(of: field, matching: find.text('Map')).last),
    other: (tester, field) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    },
    build: (props) => MonoSegmentedControl<String>(
      label: props.label,
      value: props.value,
      initialValue: props.initialValue,
      onChanged: props.onChanged,
      name: props.name,
      enabled: props.enabled,
      segments: const [
        MonoSegment(value: 'list', label: 'List'),
        MonoSegment(value: 'map', label: 'Map'),
      ],
    ),
  ),
];
