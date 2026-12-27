import 'common_words.dart';

/// The words of the rich text editor.
mixin RichTextEditorWords on CommonWords {
  /// The format bold.
  String get richTextEditorBold => 'Bold';

  /// The format italic.
  String get richTextEditorItalic => 'Italic';

  /// The format strikethrough.
  String get richTextEditorStrike => 'Strikethrough';

  /// The format inline code.
  String get richTextEditorCode => 'Inline code';

  /// The format bulleted list.
  String get richTextEditorBullets => 'Bulleted list';

  /// The format numbered list.
  String get richTextEditorNumbers => 'Numbered list';

  /// The format quote.
  String get richTextEditorQuote => 'Quote';

  /// The format code block.
  String get richTextEditorCodeBlock => 'Code block';

  /// The name of a block with no format.
  String get richTextEditorParagraph => 'Paragraph';

  /// The name of the toolbar.
  String get richTextEditorToolbar => 'Formats';

  /// The name of the menu at the selection.
  String get richTextEditorSelectionMenu => 'Text formats';

  /// The action that removes the last change.
  String get richTextEditorUndo => 'Undo';

  /// The action that brings the last change back.
  String get richTextEditorRedo => 'Redo';

  /// The button that opens undo and redo in a narrow toolbar.
  String get richTextEditorMore => commonMore;

  /// What a screen reader tells after a format starts. The default gives "Bold on".
  String richTextEditorFormatOn(String format) => '$format on';

  /// What a screen reader tells after a format ends. The default gives "Bold off".
  String richTextEditorFormatOff(String format) => '$format off';

  /// The number of the characters of a text with no limit.
  String richTextEditorCount(String count, int amount) => amount == 1 ? '$count character' : '$count characters';

  /// The number of the characters and their limit.
  String richTextEditorCountOf(String count, String limit) => commonCharacters(count, limit);

  /// The error of a text that is longer than the limit.
  String richTextEditorOverLimit(String over, int amount) => commonOverLimit(over, amount);

  /// How to go out of the text with a keyboard.
  String get richTextEditorLeave => 'Press Escape to go to the formats. Then press Tab to go to the next control.';

  /// How to go out of the full-screen editor with a keyboard.
  String get richTextEditorLeaveScreen =>
      'After a change, Escape goes to the formats, and Tab then goes to the next control. With no change, Escape closes the editor.';

  /// The button that opens the full-screen editor.
  String richTextEditorEdit(String label) => 'Edit $label';

  /// The action that closes the full-screen editor and keeps the old text.
  String get richTextEditorCancel => commonCancel;

  /// The action that closes the full-screen editor and keeps the new text.
  String get richTextEditorDone => commonDone;

  /// The question before a changed text goes away.
  String get richTextEditorDiscardTitle => 'Discard your changes?';

  /// What occurs when the changed text goes away.
  String get richTextEditorDiscardDetail => 'Your changes go away. The field keeps the text that it had before.';

  /// The answer that removes the changed text.
  String get richTextEditorDiscard => 'Discard';

  /// The answer that keeps the editor open.
  String get richTextEditorKeep => 'Keep editing';
}
