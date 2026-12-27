import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';

import '../../common/common_tests.dart';
import 'typing.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'rich-text-editor',
  first: 'one',
  second: 'onex',
  around: const Around(size: Size(834, 1112)),
  enter: (tester, field) async {
    final text = find.descendant(of: field, matching: find.byType(EditorText));
    if (text.evaluate().isEmpty) {
      // On a phone, the field opens a full-screen editor.
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.type('x');
      await tester.tap(find.text('Done'));
      return;
    }
    tester.widget<EditorText>(text).focusNode.requestFocus();
    await tester.pumpAndSettle();
    await tester.type('x');
  },
  build: (props) => MonoRichTextEditor(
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
