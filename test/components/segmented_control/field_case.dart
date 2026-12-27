import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'segmented-control',
  first: 'list',
  second: 'map',
  hasValidator: false,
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
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    segments: const [
      MonoSegment(value: 'list', label: 'List'),
      MonoSegment(value: 'map', label: 'Map'),
    ],
  ),
);
