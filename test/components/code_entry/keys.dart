import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/motion.dart';

/// The text of the system in [field].
Finder entryIn(Finder field) => find.descendant(of: field, matching: find.byType(EditableText));

/// A box of [field].
Finder boxIn(Finder field, int index) => find.descendant(of: field, matching: find.byType(SmoothBox)).at(index);

/// The on-screen keyboard.
extension CodeKeys on WidgetTester {
  /// The text that the system has now.
  TextEditingValue get systemText => widget<EditableText>(find.byType(EditableText)).controller.value;

  /// Types each character of [text] as the on-screen keyboard does it.
  Future<void> type(String text) async {
    for (final character in text.characters) {
      insert(character);
      await pump();
    }
  }

  /// Puts [text] at the selection, for example a paste or an autofill of iOS.
  void insert(String text) {
    final TextEditingValue(text: before, :selection) = systemText;
    testTextInput.updateEditingValue(
      TextEditingValue(
        text: before.replaceRange(selection.start, selection.end, text),
        selection: TextSelection.collapsed(offset: selection.start + text.length),
      ),
    );
  }

  /// Backspace of the on-screen keyboard: the character before the caret, or the selection.
  Future<void> backspace() async {
    final value = systemText;
    final TextSelection(:start, :end) = value.selection;
    final range = start == end ? TextRange(start: start - 1, end: end) : value.selection;
    testTextInput.updateEditingValue(value.replaced(range, ''));
    await pump();
  }
}
