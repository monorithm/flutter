import 'package:flutter/widgets.dart';

import '../../icons/icon_data.dart';
import '../../icons/icons.g.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import 'document.dart';
import 'rich_text_editor.dart';

/// The texts of one editor: those of the app, else those of the language.
class EditorTexts {
  /// Takes the texts at a place of the tree.
  factory EditorTexts.of(BuildContext context, MonoRichTextEditorMessages? own) =>
      EditorTexts._(MonoLocalizations.of(context), own ?? const MonoRichTextEditorMessages());

  const EditorTexts._(this._words, this._own);

  final MonoLocalizations _words;
  final MonoRichTextEditorMessages _own;

  /// The name of a format.
  String nameOf(EditorFormat format) => switch (format) {
    EditorFormat.bold => _own.bold ?? _words.richTextEditorBold,
    EditorFormat.italic => _own.italic ?? _words.richTextEditorItalic,
    EditorFormat.strike => _own.strike ?? _words.richTextEditorStrike,
    EditorFormat.code => _own.code ?? _words.richTextEditorCode,
    EditorFormat.bullets => _own.bullets ?? _words.richTextEditorBullets,
    EditorFormat.numbers => _own.numbers ?? _words.richTextEditorNumbers,
    EditorFormat.quote => _own.quote ?? _words.richTextEditorQuote,
    EditorFormat.codeBlock => _own.codeBlock ?? _words.richTextEditorCodeBlock,
  };

  /// The name of a block with no format.
  String get paragraph => _own.paragraph ?? _words.richTextEditorParagraph;

  /// The name of the toolbar.
  String get toolbar => _own.toolbar ?? _words.richTextEditorToolbar;

  /// The name of the menu at the selection.
  String get selectionMenu => _own.selectionMenu ?? _words.richTextEditorSelectionMenu;

  /// The action that removes the last change.
  String get undo => _own.undo ?? _words.richTextEditorUndo;

  /// The action that brings the last change back.
  String get redo => _own.redo ?? _words.richTextEditorRedo;

  /// The button that opens the history in a narrow toolbar.
  String get more => _own.more ?? _words.richTextEditorMore;

  /// How to go out of the text with a keyboard.
  String get leave => _own.leave ?? _words.richTextEditorLeave;

  /// How to go out of the full-screen editor with a keyboard.
  String get leaveScreen => _own.leaveScreen ?? _words.richTextEditorLeaveScreen;

  /// The action that keeps the old text.
  String get cancel => _own.cancel ?? _words.richTextEditorCancel;

  /// The action that keeps the new text.
  String get done => _own.done ?? _words.richTextEditorDone;

  /// The question before a changed text goes away.
  String get discardTitle => _own.discardTitle ?? _words.richTextEditorDiscardTitle;

  /// What occurs when the changed text goes away.
  String get discardDetail => _own.discardDetail ?? _words.richTextEditorDiscardDetail;

  /// The answer that removes the changed text.
  String get discard => _own.discard ?? _words.richTextEditorDiscard;

  /// The answer that keeps the editor open.
  String get keep => _own.keepEditing ?? _words.richTextEditorKeep;

  /// The state of a button of a format in words.
  String state({required bool on}) => on ? _words.commonOn : _words.commonOff;

  /// The name of the button that opens the full-screen editor.
  String edit(String label) => _own.edit?.call(label) ?? _words.richTextEditorEdit(label);

  /// The result of a change of a format.
  String changed(EditorFormat format, {required bool on}) {
    final name = nameOf(format);
    return on
        ? _own.formatOn?.call(name) ?? _words.richTextEditorFormatOn(name)
        : _own.formatOff?.call(name) ?? _words.richTextEditorFormatOff(name);
  }

  /// The number of the characters.
  String count(BuildContext context, int amount, int? limit) {
    String write(int value) => MonoFormats.of(context).number(value);
    return limit == null
        ? _own.count?.call(write(amount), amount) ?? _words.richTextEditorCount(write(amount), amount)
        : _own.countOf?.call(write(amount), write(limit)) ?? _words.richTextEditorCountOf(write(amount), write(limit));
  }

  /// The error of a text that is [over] characters too long.
  String overLimit(BuildContext context, int over) {
    final number = MonoFormats.of(context).number(over);
    return _own.overLimit?.call(number, over) ?? _words.richTextEditorOverLimit(number, over);
  }

  /// The formats of the selection in words, for example "Bold, Paragraph".
  String formats(FormatState formats) {
    final block = EditorFormat.blocks.where(formats.on.contains).firstOrNull;
    return [
      for (final mark in EditorFormat.letters)
        if (formats.on.contains(mark)) nameOf(mark),
      block == null ? paragraph : nameOf(block),
    ].reduce(_words.commonJoin);
  }
}

/// The icon of a format.
MonoIconData iconOf(EditorFormat format) => switch (format) {
  EditorFormat.bold => MonoIcons.bold,
  EditorFormat.italic => MonoIcons.italic,
  EditorFormat.strike => MonoIcons.strikethrough,
  EditorFormat.code => MonoIcons.code,
  EditorFormat.bullets => MonoIcons.listBullet,
  EditorFormat.numbers => MonoIcons.listNumber,
  EditorFormat.quote => MonoIcons.quote,
  EditorFormat.codeBlock => MonoIcons.codeBlock,
};
