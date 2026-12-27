import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_text.dart';

/// A change by the input method: [text] in place of the characters between [from] and [to].
typedef Delta = ({int from, int to, String text, TextRange composing});

/// The input method of a phone or of a computer: it keeps its own text, and it sends each change to the editor.
extension Typing on WidgetTester {
  EditorTextState get editor => state(find.byType(EditorText));

  RenderProseText get prose =>
      renderObject(find.descendant(of: find.byType(EditorText), matching: find.byType(ProseText)));

  /// Saves a picture of the full window with its open surfaces, only when the tests run with `--dart-define=PICTURES=true`.
  Future<void> pictureOfWindow(String name) async {
    if (!const bool.fromEnvironment('PICTURES')) return;
    final view = binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer; // ignore: invalid_use_of_protected_member
    final ratio = this.view.devicePixelRatio;
    await runAsync(() async {
      final image = await layer.toImage(Offset.zero & (view.size * ratio), pixelRatio: 2 / ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('build/pictures/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }

  /// The text of the input method.
  TextEditingValue get remote => TextEditingValue.fromJSON(testTextInput.editingState!);

  /// Sends one change. [old] is a text of before, for a slow device.
  Future<void> send(int from, int to, String text, {TextRange? composing, TextEditingValue? old, bool pumps = true}) =>
      sendAll([(from: from, to: to, text: text, composing: composing ?? TextRange.empty)], old: old, pumps: pumps);

  /// Sends more than one change in one message, for example a word and the space after it.
  Future<void> sendAll(List<Delta> deltas, {TextEditingValue? old, bool pumps = true}) async {
    var now = old ?? remote;
    final message = <Map<String, Object?>>[];
    for (final (:from, :to, :text, :composing) in deltas) {
      final next = TextEditingValue(
        text: now.text.replaceRange(from, to, text),
        selection: TextSelection.collapsed(offset: from + text.length),
        composing: composing,
      );
      message.add({
        'oldText': now.text,
        'deltaText': text,
        'deltaStart': from == to && text.isEmpty ? -1 : from,
        'deltaEnd': from == to && text.isEmpty ? -1 : to,
        'selectionBase': next.selection.baseOffset,
        'selectionExtent': next.selection.extentOffset,
        'selectionAffinity': 'TextAffinity.downstream',
        'selectionIsDirectional': false,
        'composingBase': composing.start,
        'composingExtent': composing.end,
      });
      now = next;
    }
    int given() => testTextInput.log.where((call) => call.method == 'TextInput.setEditingState').length;
    final sent = given();
    final id = (testTextInput.log.lastWhere((call) => call.method == 'TextInput.setClient').arguments as List).first;
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.updateEditingStateWithDeltas', [
          id,
          {'deltas': message},
        ]),
      ),
      (_) {},
    );
    // The next change starts from the text that the editor gives back, or from this one.
    if (given() == sent) testTextInput.editingState = now.toJSON();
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
