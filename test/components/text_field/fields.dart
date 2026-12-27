import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

import '../../common/field_tests.dart';

/// Puts a field in the form of the common tests.
extension AroundForm on TestForm {
  /// Gives the form to [child].
  Widget around(Widget child) => FormScope(registry: this, child: child);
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
