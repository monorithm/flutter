import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

/// A form for the tests of the choices, with only the data and the reset. The real form has its own tests.
class ChoiceForm extends FormRegistry {
  final List<FormEntry> _fields = [];
  final Map<String, String> _errors = {};

  /// The number of times that Enter sent the form.
  int sends = 0;

  /// The data that the form sends: the fields that are enabled, have a name, and have a value.
  Map<String, Object> get data => {
    for (final field in _fields)
      if (field.isEnabled && field.name != null && field.formValue != null) field.name!: field.formValue!,
  };

  /// Brings each field back to its first value.
  void reset() {
    for (final field in [..._fields]) {
      field.reset();
    }
  }

  /// The server refuses the field [name].
  void refuse(String name, String error) {
    _errors[name] = error;
    notifyListeners();
  }

  @override
  void add(FormEntry field) => _fields.add(field);

  @override
  void remove(FormEntry field) => _fields.remove(field);

  @override
  void changed(FormEntry field) {
    if (_errors.remove(field.name) != null) notifyListeners();
  }

  @override
  String? serverErrorOf(String name) => _errors[name];

  @override
  bool get isSending => false;

  @override
  void submitFrom(FormEntry field) => sends++;

  @override
  void submit({String? action, bool validate = true}) {}
}

/// Tests that [body] starts no haptic and no sound of the platform.
Future<void> expectNoPlatformFeedback(WidgetTester tester, Future<void> Function() body) async {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    calls.add(call.method);
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  await body();
  await tester.pumpAndSettle();
  expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
}
