import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/option_row.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<Locale>(
  'locale-picker',
  first: const Locale('en', 'DE'),
  second: const Locale('fr', 'DE'),
  enter: (tester, field) async {
    final option = find.descendant(of: field, matching: find.byType(OptionRow)).at(1);
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
  },
  other: (tester, field) async {
    await tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), 'fra');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  },
  formValue: (value) => value.toLanguageTag(),
  build: (props) => MonoLocalePicker(
    label: props.label,
    languages: const [Locale('en'), Locale('fr')],
    regions: const ['DE', 'US'],
    systemLocales: const [Locale('en', 'US')],
    preview: false,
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
