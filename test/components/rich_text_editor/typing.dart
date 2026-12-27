import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_text.dart';

/// The input method of a phone or of a computer: it keeps its own text, and it sends each change to the editor.
extension Typing on WidgetTester {
  EditorTextState get editor => state(find.byType(EditorText));

  RenderProseText get prose =>
      renderObject(find.descendant(of: find.byType(EditorText), matching: find.byType(ProseText)));

  /// The text of the input method.
  TextEditingValue get remote => TextEditingValue.fromJSON(testTextInput.editingState!);

  /// Sends one change. [old] is a text of before, for a slow device.
  Future<void> send(
    int from,
    int to,
    String text, {
    TextRange? composing,
    TextEditingValue? old,
    bool pumps = true,
  }) async {
    final before = old ?? remote;
    final next = TextEditingValue(
      text: before.text.replaceRange(from, to, text),
      selection: TextSelection.collapsed(offset: from + text.length),
      composing: composing ?? TextRange.empty,
    );
    int given() => testTextInput.log.where((call) => call.method == 'TextInput.setEditingState').length;
    final sent = given();
    final id = (testTextInput.log.lastWhere((call) => call.method == 'TextInput.setClient').arguments as List).first;
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.updateEditingStateWithDeltas', [
          id,
          {
            'deltas': [
              {
                'oldText': before.text,
                'deltaText': text,
                'deltaStart': from == to && text.isEmpty ? -1 : from,
                'deltaEnd': from == to && text.isEmpty ? -1 : to,
                'selectionBase': next.selection.baseOffset,
                'selectionExtent': next.selection.extentOffset,
                'selectionAffinity': 'TextAffinity.downstream',
                'selectionIsDirectional': false,
                'composingBase': next.composing.start,
                'composingExtent': next.composing.end,
              },
            ],
          },
        ]),
      ),
      (_) {},
    );
    // The next change starts from the text that the editor gives back, or from this one.
    if (given() == sent) testTextInput.editingState = next.toJSON();
    if (pumps) await pump();
  }

  /// Types [text] at the caret, letter after letter.
  Future<void> type(String text) async {
    for (final letter in text.characters) {
      await send(remote.selection.start, remote.selection.end, letter);
    }
  }

  /// Backspace on the on-screen keyboard.
  Future<void> erase([int times = 1]) async {
    for (var i = 0; i < times; i++) {
      final at = remote.selection;
      if (at.end == 0) return;
      await send(at.isCollapsed ? at.end - 1 : at.start, at.end, '');
    }
  }
}
