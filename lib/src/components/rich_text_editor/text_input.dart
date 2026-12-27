import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';
import '../prose/prose_model.dart';
import 'clipboard.dart';
import 'document.dart';
import 'editor_model.dart';

/// The connection of the editor with the input method: the on-screen keyboard, a hardware keyboard, and dictation.
///
/// The input method gets all the blocks as one text, with a line break between two blocks. It sends its changes as deltas.
mixin EditorInput<W extends StatefulWidget> on State<W> implements DeltaTextInputClient {
  /// The text.
  EditorModel get model;

  /// The render object of the text.
  RenderBox get textBox;

  /// The line of the caret in [textBox].
  Rect get caretLine;

  /// True when the next text can be the Paste of the menu of the system.
  bool get mayPaste;

  /// Runs after each change by the input method.
  void afterInput();

  TextInputConnection? _connection;

  /// The text that the input method has.
  TextEditingValue _remote = TextEditingValue.empty;
  TextRange _composing = TextRange.empty;
  bool _isApplying = false;
  // The input method has a different text than the model tells: it must get the text again.
  bool _isLate = false;
  // A mark that the user typed while the input method composed a word. It becomes a format when the word is complete.
  bool _waitsForWord = false;
  bool _wasInCode = false;

  /// The part of the text that the input method composes.
  TextRange get composing => _composing;

  /// True while the input method composes a word.
  bool get isComposing => _composing.isValid && !_composing.isCollapsed;

  /// True while the input method is connected.
  bool get isConnected => _connection?.attached ?? false;

  /// With a format at the first block, the text of the input method starts with a line break. Without it, a phone tells
  /// nothing when the user presses Backspace at the start of the text.
  int get _lead {
    final hasKeyboard = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => true,
      _ => false,
    };
    return hasKeyboard && model.value.document.blocks.first.kind != ProseKind.paragraph ? 1 : 0;
  }

  TextInputConfiguration get _configuration {
    // A code has no words for the dictionary.
    final isCode = model.value.isInCode;
    return TextInputConfiguration(
      viewId: View.of(context).viewId,
      inputType: TextInputType.multiline,
      inputAction: TextInputAction.newline,
      autocorrect: !isCode,
      enableSuggestions: !isCode,
      smartDashesType: isCode ? SmartDashesType.disabled : SmartDashesType.enabled,
      smartQuotesType: isCode ? SmartQuotesType.disabled : SmartQuotesType.enabled,
      textCapitalization: isCode ? TextCapitalization.none : TextCapitalization.sentences,
      keyboardAppearance: context.mono.brightness,
      enableDeltaModel: true,
    );
  }

  TextEditingValue get _wanted {
    final value = model.value;
    final lead = _lead;
    TextRange shift(TextRange range) =>
        range.isValid ? TextRange(start: range.start + lead, end: range.end + lead) : TextRange.empty;
    final selection = value.selection;
    return TextEditingValue(
      text: '${'\n' * lead}${value.document.text}',
      selection: selection.isValid
          ? selection.copyWith(baseOffset: selection.baseOffset + lead, extentOffset: selection.extentOffset + lead)
          : const TextSelection.collapsed(offset: -1),
      composing: shift(_composing),
    );
  }

  /// Connects the input method and opens the on-screen keyboard.
  void openInput() {
    if (!isConnected) {
      _wasInCode = model.value.isInCode;
      _composing = TextRange.empty;
      _remote = _wanted;
      _connection = TextInput.attach(this, _configuration)
        ..setEditingState(_remote)
        ..show();
      _sendPlace();
    } else {
      _connection!.show();
    }
  }

  /// Ends the connection.
  void closeInput() {
    if (!isConnected) return;
    _connection!.close();
    _connection = null;
    _composing = TextRange.empty;
    _waitsForWord = false;
  }

  /// Gives a change that does not come from the input method to it. Call it after each change of the model.
  void syncInput() {
    if (_isApplying) return;
    if (_composing.isValid && _wanted.copyWith(selection: _remote.selection) != _remote) _composing = TextRange.empty;
    _send();
  }

  void _send() {
    if (!isConnected) return;
    if (_wasInCode != model.value.isInCode) {
      _wasInCode = model.value.isInCode;
      _connection!.updateConfig(_configuration);
    }
    final wanted = _wanted;
    if (wanted == _remote && !_isLate) return;
    _isLate = false;
    _remote = wanted;
    _connection!.setEditingState(wanted);
  }

  /// Tells the input method the place of the text and of the caret in each frame: for the list of the words, and for the
  /// menu of the system.
  void _sendPlace() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !isConnected) return;
      final box = textBox;
      if (box.hasSize && box.attached) {
        final caret = caretLine;
        _connection!
          ..setEditableSizeAndTransform(box.size, box.getTransformTo(null))
          ..setCaretRect(caret)
          ..setComposingRect(caret);
      }
      _sendPlace();
    });
  }

  @override
  TextEditingValue get currentTextEditingValue => _remote;

  @override
  AutofillScope? get currentAutofillScope => null;

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> textEditingDeltas) {
    _isApplying = true;
    var isLate = false;
    for (final delta in textEditingDeltas) {
      // One message can have more than one change. After the first one, the text can be different, for example without the
      // marks of a format. The next changes are then for a text of before.
      isLate = isLate || delta.oldText != _remote.text;
      if (isLate) {
        _applyLate(delta);
        continue;
      }
      final next = delta.apply(_remote);
      final (from, to, text) = switch (delta) {
        TextEditingDeltaInsertion() => (delta.insertionOffset, delta.insertionOffset, delta.textInserted),
        TextEditingDeltaDeletion() => (delta.deletedRange.start, delta.deletedRange.end, ''),
        TextEditingDeltaReplacement() => (delta.replacedRange.start, delta.replacedRange.end, delta.replacementText),
        _ => (0, 0, ''),
      };
      _apply(from, to, text, next);
      isLate = _wanted.text != _remote.text;
    }
    _finish();
  }

  /// A change for a text of before: the input method did not get the newest text yet, for example after the marks of a format
  /// went away on a slow device. A letter goes to the caret, and a deletion removes one character.
  void _applyLate(TextEditingDelta delta) {
    final old = TextEditingValue(text: delta.oldText);
    final (from, end, inserted) = _difference(delta.oldText, delta.apply(old).text);
    _isLate = true;
    if (from == end && inserted.isNotEmpty) {
      final at = model.value.selection;
      if (at.isValid && _change(at.start, at.end, inserted, isStart: false)) _afterTyping();
    } else if (inserted.isEmpty && end == from + 1) {
      model.change(model.value.deleteBack(), kind: ChangeKind.deleting);
    }
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    _isApplying = true;
    _applyAll(value);
    _finish();
  }

  void _finish() {
    _isApplying = false;
    _send();
    afterInput();
  }

  /// A full text in place of a change: the change is the part that is different.
  void _applyAll(TextEditingValue next) {
    final (from, end, inserted) = _difference(_remote.text, next.text);
    _apply(from, end, inserted, next);
  }

  /// More than one word.
  static final RegExp _words = RegExp(r'\S\s+\S');

  static (int, int, String) _difference(String old, String next) {
    var from = 0;
    final shorter = math.min(old.length, next.length);
    while (from < shorter && old.codeUnitAt(from) == next.codeUnitAt(from)) {
      from++;
    }
    var end = 0;
    while (end < shorter - from && old.codeUnitAt(old.length - 1 - end) == next.codeUnitAt(next.length - 1 - end)) {
      end++;
    }
    return (from, old.length - end, next.substring(from, next.length - end));
  }

  /// The characters after a composed word that waits for its end. Null when the change is a different one.
  String? _afterWord(int from, int to, String text, TextRange composing) {
    final word = _composing, caret = model.value.selection;
    if (!_waitsForWord || !word.isValid || word.isCollapsed) return null;
    if (!caret.isCollapsed || caret.extentOffset != word.end) return null;
    final end = word.end + _lead;
    // The input method goes on with the word, for example for a letter.
    if (composing.isValid && !composing.isCollapsed && composing.start < end) return null;
    final (start, rest, inserted) = _difference(_remote.text.substring(from, to), text);
    return from + start == end && from + rest == end && inserted.isNotEmpty ? inserted : null;
  }

  void _apply(int from, int to, String text, TextEditingValue next) {
    if (_afterWord(from, to, text, next.composing) case final added?) {
      // The mark at the end of the word becomes a format. Then the new character comes after it.
      _waitsForWord = false;
      final before = model.value;
      _afterTyping();
      if (!identical(model.value, before)) {
        _remote = next;
        final at = model.value.selection.extentOffset;
        if (_change(at, at, added, isStart: false)) _afterTyping();
        return;
      }
    }
    final lead = _lead;
    final isStart = lead > 0 && from < lead && to > from;
    _remote = next;
    final hadComposing = isComposing;
    final isTyped =
        (from != to || text.isNotEmpty) &&
        _change(math.max(0, from - lead), math.max(0, to - lead), text, isStart: isStart);
    // The model can have a different text now, for example after Enter in an empty item.
    final sameText = next.text == '${'\n' * lead}${model.value.document.text}';
    if (!sameText) {
      _composing = TextRange.empty;
      return;
    }
    if (next.selection.isValid) {
      final limit = model.value.document.length;
      int place(int offset) => (offset - lead).clamp(0, limit);
      model.select(
        next.selection.copyWith(
          baseOffset: place(next.selection.baseOffset),
          extentOffset: place(next.selection.extentOffset),
        ),
      );
      _composing = next.composing.isValid && next.composing.start >= lead
          ? TextRange(start: place(next.composing.start), end: place(next.composing.end))
          : TextRange.empty;
    }
    if (isComposing) {
      _waitsForWord = _waitsForWord || isTyped;
    } else if (isTyped || (hadComposing && _waitsForWord)) {
      _waitsForWord = false;
      _afterTyping();
    }
  }

  void _afterTyping() {
    final before = model.value;
    model.afterTyping();
    if (!identical(model.value, before)) _composing = TextRange.empty;
  }

  /// Changes the text of the model. The result is true for one typed character, which can complete a mark. More characters in
  /// one change come from the clipboard, a suggestion, or dictation: the marks in them stay as text.
  bool _change(int from, int to, String text, {required bool isStart}) {
    final value = model.value;
    final document = value.document;
    if (text.isEmpty) {
      final caret = value.selection;
      final EditorValue next;
      if (isStart) {
        // The hidden line break is the format of the first block. A longer deletion also removes the text after it.
        final rest = to > 0 ? value.replace(0, to, const []) : value;
        next = rest.select(const TextSelection.collapsed(offset: 0)).joinBackward();
      } else if (to == from + 1 && document.isBreak(from) && caret.isCollapsed && caret.end == to) {
        next = value.joinBackward();
      } else {
        next = value.replace(from, to, const [], marks: _marksAfter(from, to));
      }
      model.change(next, kind: ChangeKind.deleting);
      return false;
    }
    if (text == '\n') {
      model
        ..select(TextSelection(baseOffset: from, extentOffset: to))
        ..enter(soft: HardwareKeyboard.instance.isShiftPressed);
      return false;
    }
    // The menu of the system and the clipboard of a keyboard also give their text here, and nothing tells that it is a paste.
    // The words of a copy can come from a suggestion too: they get its formats only directly after the menu.
    final hasLines = text.contains('\n');
    if (hasLines || (mayPaste && _words.hasMatch(text) && isCopied(text))) {
      final at = value.select(TextSelection(baseOffset: from, extentOffset: to));
      model.change(insertPlain(at, text, isPaste: true));
      return false;
    }
    // The input method frequently replaces a full word for one letter. The other letters keep their formats.
    final (start, end, inserted) = _difference(document.text.substring(from, to), text);
    final at = value.select(TextSelection(baseOffset: from + start, extentOffset: from + end));
    model.change(at.insert(inserted), kind: ChangeKind.typing);
    return inserted.characters.length == 1;
  }

  /// After the last letter of a format goes away, the next letters keep the format, as before the deletion.
  int? _marksAfter(int from, int to) {
    final value = model.value;
    return value.marks != null && value.selection.isCollapsed && value.selection.end == to ? value.marks : null;
  }

  @override
  void performAction(TextInputAction action) {}

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void insertContent(KeyboardInsertedContent content) {
    // A picture of the keyboard does not go into the text.
  }

  @override
  void didChangeInputControl(TextInputControl? oldControl, TextInputControl? newControl) {
    if (!isConnected) return;
    oldControl?.hide();
    newControl?.show();
  }

  @override
  void insertTextPlaceholder(Size size) {}

  @override
  void removeTextPlaceholder() {}

  @override
  bool onFocusReceived() => false;

  @override
  void connectionClosed() {
    if (_connection == null) return;
    _connection!.connectionClosedReceived();
    _connection = null;
    _composing = TextRange.empty;
  }
}
