import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

Future<void> _pressEnd(WidgetTester tester, Finder field) => tester.tapAt(
  tester.getRect(find.descendant(of: field, matching: find.byType(RawGestureDetector))).centerRight -
      const Offset(2, 0),
);

Future<void> _endKey(WidgetTester tester, Finder field) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyEvent(LogicalKeyboardKey.end);
}

/// The field for the common tests of all fields.
final fieldCase = FieldCase<double>(
  'slider',
  first: 50,
  second: 100,
  hasValidator: false,
  enter: _pressEnd,
  other: _endKey,
  build: (props) => MonoSlider(
    label: props.label,
    max: 100,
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
  ),
);

/// The slider with two thumbs.
final rangeCase = FieldCase<MonoSliderValues>(
  'slider',
  first: (start: 20, end: 50),
  second: (start: 20, end: 100),
  formValue: (value) => [value.start, value.end],
  hasValidator: false,
  enter: _pressEnd,
  other: (tester, field) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _endKey(tester, field);
  },
  build: (props) => MonoSliderRange(
    label: props.label,
    max: 100,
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
  ),
);
