import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// A row of stars, for a [MonoFormField]. It is the example in the comment of the class.
Widget stars(BuildContext context, MonoFormFieldState<int> field) => Row(
  children: [
    for (var star = 1; star <= 5; star++)
      MonoIconButton(
        label: '$star of 5',
        icon: MonoIcon(MonoIcons.star, color: star <= (field.value ?? 0) ? context.mono.color.accent : null),
        pressed: star == field.value,
        onPressed: () => field.didChange(star),
      ),
  ],
);

/// The button of the star with this number.
Finder starOf(int number) =>
    find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == '$number of 5');

/// The field for the common tests of all fields: a field that the app draws.
final fieldCase = FieldCase<int>(
  'form',
  first: 2,
  second: 4,
  enter: (tester, field) => tester.tap(find.descendant(of: field, matching: starOf(4))),
  other: (tester, field) async {
    for (var star = 1; star <= 4; star++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  },
  build: (props) => MonoFormField<int>(
    label: props.label,
    value: props.value,
    initialValue: props.initialValue,
    onChanged: (value) {
      if (value != null) props.onChanged?.call(value);
    },
    name: props.name,
    form: props.form,
    focusNode: props.focusNode,
    autofocus: props.autofocus,
    onFocusChange: props.onFocusChange,
    enabled: props.enabled,
    error: props.error,
    validator: props.validator == null ? null : (value) => value == null ? null : props.validator!(value),
    builder: stars,
  ),
);
