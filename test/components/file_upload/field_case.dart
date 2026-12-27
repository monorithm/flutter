import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/media_button.dart';

import '../../common/field_tests.dart';

const _front = MonoUploadItem(
  id: 'front',
  file: MonoUploadFile(name: 'front.jpg'),
  value: 'front',
);
const _back = MonoUploadItem(
  id: 'back',
  file: MonoUploadFile(name: 'back.jpg'),
  value: 'back',
);

/// The field for the common tests of all fields.
final fieldCase = FieldCase<List<MonoUploadItem>>(
  'file_upload',
  first: const [_front, _back],
  second: const [_front],
  enter: (tester, field) async {
    await tester.tap(find.descendant(of: field, matching: find.byType(MediaButton)).last);
    await tester.pumpAndSettle();
  },
  other: (tester, field) async {
    // The first file, its action, the second file, its action.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  },
  formValue: (items) => [for (final item in items) item.value],
  build: (props) => MonoFileUpload(
    label: props.label,
    onPick: (_) async => const [],
    onUpload: (_, _) async => null,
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
