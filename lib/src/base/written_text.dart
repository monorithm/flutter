import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A text that the user can write in, for shared code: the arrow keys then move the caret, a sheet goes up, and Escape can be
/// for the input method.
///
/// It is a text field of Flutter, or an entry that does not use [EditableText] and has a [TextMark], for example the rich
/// text editor.
abstract interface class WrittenText {
  /// The text at the place of [node], or null when this focus is not in a text.
  static WrittenText? of(FocusNode? node) {
    final place = node?.context;
    final field = place?.findAncestorStateOfType<EditableTextState>();
    return field != null ? _FieldText(field) : place?.getInheritedWidgetOfExactType<_TextScope>()?.text;
  }

  /// The text that has the focus now, or null.
  static WrittenText? get focused => of(FocusManager.instance.primaryFocus);

  /// True while the keys are for an input method, because it composes a word of the text with the focus. On Android, a keyboard
  /// composes each word, also a Latin one, thus the keys are for the app.
  static bool get isForMethod => defaultTargetPlatform != TargetPlatform.android && (focused?.isComposing ?? false);

  /// The result of a text for [event] when no part of the text uses the key. An Escape for the input method removes only its word:
  /// a sheet or a dialog around the text does not get it, because the user then loses the full text.
  static KeyEventResult pass(KeyEvent event) => event.logicalKey == LogicalKeyboardKey.escape && isForMethod
      ? KeyEventResult.skipRemainingHandlers
      : KeyEventResult.ignored;

  /// True when [path], the result of a hit test, has a text.
  static bool isIn(Iterable<HitTestTarget> path) =>
      path.any((part) => part is RenderEditable || part is RenderMetaData && part.metaData is WrittenText);

  /// The place in the tree.
  BuildContext get context;

  /// True: the user can read and select the text, and not change it.
  bool get isReadOnly;

  /// True while the input method composes a word.
  bool get isComposing;

  /// The box of the part of the text that shows.
  RenderBox? get box;

  /// The line of the caret in [box]. Null: the full box, for a text field of Flutter.
  Rect? get lineOfCaret;
}

/// Goes around the focus of a text entry that does not use [EditableText]. Thus [WrittenText] finds it.
class TextMark extends StatelessWidget {
  /// Marks [child] as [text].
  const TextMark({super.key, required this.text, required this.child});

  /// The state of the entry.
  final WrittenText text;

  /// The entry with its focus.
  final Widget child;

  @override
  Widget build(BuildContext context) => _TextScope(
    text: text,
    child: MetaData(metaData: text, child: child),
  );
}

class _TextScope extends InheritedWidget {
  const _TextScope({required this.text, required super.child});

  final WrittenText text;

  @override
  bool updateShouldNotify(_TextScope oldWidget) => text != oldWidget.text;
}

class _FieldText implements WrittenText {
  const _FieldText(this._field);

  final EditableTextState _field;

  @override
  BuildContext get context => _field.context;

  @override
  bool get isReadOnly => _field.widget.readOnly;

  @override
  bool get isComposing => _field.textEditingValue.composing.isValid;

  @override
  RenderBox? get box => _field.context.findRenderObject() as RenderBox?;

  @override
  Rect? get lineOfCaret => null;
}
