import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../prose/prose_read.dart';
import '../prose/prose_write.dart';
import 'document.dart';
import 'typing.dart';

/// What a change is, for the steps of undo.
enum ChangeKind {
  /// Letters. Letters with a short time between them are one step.
  typing,

  /// Backspace and Delete. They are one step in the same way.
  deleting,

  /// A step of its own.
  step,
}

/// The text of one editor with its history. The field has one, and the full-screen editor has a different one for its draft.
class EditorModel extends ChangeNotifier {
  /// Makes the model with a text of the app, as Markdown.
  EditorModel(String markdown) : _value = EditorValue(ProseDocument(parseProse(markdown))), _given = markdown {
    _written = writeProse(_value.document.blocks);
  }

  /// The number of changes that undo keeps.
  static const int steps = 50;

  /// Letters that the user types with less time between them are one change.
  static const Duration stepTime = Duration(seconds: 1); // ignore-rule: a time of the input, not a motion

  /// The app can give a text back for this time after the last change of the user. An older text after it is a new one.
  static const Duration answerTime = Duration(seconds: 2); // ignore-rule: a time of the app, not a motion

  /// Called at each change of the text by the user, with the Markdown.
  ValueChanged<String>? onChanged;

  /// Called after a change of a format, for a screen reader.
  void Function(EditorFormat format, {required bool on})? onFormat;

  EditorValue _value;

  /// The text, the selection, and the formats of the next letters.
  EditorValue get value => _value;

  /// The Markdown of the app, and the Markdown of the text on the screen.
  String _given;
  late String _written;

  /// The texts that the app got and did not give back yet.
  final List<String> _sent = [];
  Timer? _answers;

  final List<EditorValue> _undo = [];
  final List<EditorValue> _redo = [];
  ChangeKind _last = ChangeKind.step;
  Timer? _pause;

  /// True when there is a change to remove.
  bool get canUndo => _undo.isNotEmpty;

  /// True when there is a change to bring back.
  bool get canRedo => _redo.isNotEmpty;

  /// The text as Markdown.
  String get markdown => _written;

  /// The number of characters that the reader sees.
  int get count => _value.document.count;

  /// The formats of the selection.
  FormatState get formats => _formats ??= _value.formats;
  FormatState? _formats;

  @override
  void dispose() {
    _pause?.cancel();
    _answers?.cancel();
    super.dispose();
  }

  /// Moves the selection. The next letter then starts a new step of undo.
  void select(TextSelection selection) {
    final next = _value.select(selection);
    if (next == _value) return;
    _endStep();
    _show(next);
  }

  /// A change by the user. [tells] is false when the change tells its result itself.
  void change(EditorValue next, {ChangeKind kind = ChangeKind.step, bool tells = true}) {
    if (next.document == _value.document) {
      if (next.marks != _value.marks) _endStep();
      return _show(next);
    }
    final before = formats;
    if (kind == ChangeKind.step || kind != _last || _undo.isEmpty) {
      _undo.add(_value);
      if (_undo.length > steps) _undo.removeAt(0);
    }
    _redo.clear();
    _last = kind;
    _pause?.cancel();
    if (kind != ChangeKind.step) _pause = Timer(stepTime, () => _last = ChangeKind.step);
    _show(next, tellsChange: true);
    // A typed mark, or a key that goes out of a list, also changes the format of the block.
    if (!tells) return;
    final format =
        EditorFormat.blocks.where((name) => formats.on.contains(name) && !before.on.contains(name)).firstOrNull ??
        EditorFormat.blocks.where((name) => before.on.contains(name) && !formats.on.contains(name)).firstOrNull;
    if (format != null) onFormat?.call(format, on: formats.on.contains(format));
  }

  /// The user typed a character: a mark at the caret becomes a format. The marks are one step of undo.
  void afterTyping() {
    if (typedMark(_value) case final next?) change(next);
  }

  /// Enter.
  void enter({bool soft = false}) =>
      change((soft ? null : typedFence(_value)) ?? (soft ? _value.breakLine() : _value.enter()));

  /// Sets or removes a format. The result is null if the format is not available.
  bool? toggle(EditorFormat format) {
    final result = _value.toggle(format);
    if (result == null) return null;
    final (next, :on) = result;
    change(next, tells: false);
    onFormat?.call(format, on: on);
    return on;
  }

  /// Removes the last change.
  void undo() => _step(_undo, _redo);

  /// Brings the last change back.
  void redo() => _step(_redo, _undo);

  void _step(List<EditorValue> from, List<EditorValue> to) {
    if (from.isEmpty) return;
    to.add(_value);
    _endStep();
    _show(from.removeLast(), tellsChange: true);
  }

  void _endStep() {
    _pause?.cancel();
    _last = ChangeKind.step;
  }

  /// Removes the history.
  void forget() {
    _undo.clear();
    _redo.clear();
    _endStep();
    notifyListeners();
  }

  /// Ends the time for late answers of the app, for example when the user leaves the field.
  void endAnswers() {
    _answers?.cancel();
    _sent.clear();
  }

  /// Shows a text of the app, if it is a new one. It is not a change by the user, and it removes the history.
  void show(String markdown) {
    // An app can give a text back late, for example after it is saved. The user has typed more by then: the text stays.
    final echo = _sent.lastIndexOf(markdown);
    if (echo >= 0) return _sent.removeRange(0, echo + 1);
    if (markdown == _given) return;
    load(markdown);
  }

  /// Shows a text of the app with no history. The caret goes to the end if the user is in the text.
  void load(String markdown) {
    _given = markdown;
    endAnswers();
    final document = ProseDocument(parseProse(markdown));
    _written = writeProse(document.blocks);
    _show(_value.isActive ? EditorValue.caret(document, document.length) : EditorValue(document));
    forget();
  }

  void _show(EditorValue next, {bool tellsChange = false}) {
    if (next == _value) return;
    final isNew = !identical(next.document, _value.document);
    _value = next;
    _formats = null;
    final before = _written;
    if (isNew) _written = writeProse(next.document.blocks);
    if (tellsChange && _written != before) {
      _given = _written;
      _sent.add(_written);
      if (_sent.length > steps) _sent.removeAt(0);
      _answers?.cancel();
      _answers = Timer(answerTime, _sent.clear);
      onChanged?.call(_written);
    }
    notifyListeners();
  }
}
