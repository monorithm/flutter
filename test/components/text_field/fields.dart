import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

/// A small form for the tests of a field.
class TestForm extends FormRegistry {
  final List<FormEntry> fields = [];
  final Map<String, String> errors = {};
  final List<FormEntry> submits = [];

  Widget around(Widget child) => FormScope(registry: this, child: child);

  /// The data that the form sends.
  Map<String, Object?> get data => {
    for (final field in fields)
      if (field.isEnabled && field.name != null) field.name!: field.formValue,
  };

  @override
  void add(FormEntry field) => fields.add(field);

  @override
  void remove(FormEntry field) => fields.remove(field);

  @override
  void changed(FormEntry field) => errors.remove(field.name);

  @override
  String? serverErrorOf(String name) => errors[name];

  void setError(String name, String error) {
    errors[name] = error;
    notifyListeners();
  }

  @override
  bool get isSending => false;

  @override
  void submitFrom(FormEntry field) => submits.add(field);

  @override
  void submit({String? action, bool validate = true}) {}
}

/// The contrast of two colors by the rule of WCAG.
double contrast(Color a, Color b) {
  final first = a.computeLuminance(), second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

/// Writes [text] with an input method editor. The user did not confirm the part [composing].
void compose(WidgetTester tester, String text, TextRange composing) => tester.testTextInput.updateEditingValue(
  TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
    composing: composing,
  ),
);
