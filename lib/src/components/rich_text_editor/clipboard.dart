import 'package:flutter/services.dart';

import '../prose/prose_model.dart';
import 'document.dart';
import 'prose_html.dart';

/// Reads and writes the formats of a text on the clipboard of the system.
///
/// Flutter gives only the plain text of the clipboard. Thus the formats of a text from a different app go away, unless the
/// app gives this object to the editor, for example with a plugin for the clipboard.
abstract interface class MonoRichTextClipboard {
  /// The HTML on the clipboard, or null when there is none. The editor keeps only its eight formats, and it loads nothing.
  Future<String?> readHtml();

  /// Puts a copied text on the clipboard in its two forms.
  Future<void> write({required String text, required String html});
}

/// The last text that an editor of this app put on the clipboard. A paste of the same characters brings the formats back.
String _copiedText = '';
List<ProseBlock> _copiedBlocks = const [];

/// Copies the selected text.
Future<void> copySelection(EditorValue value, MonoRichTextClipboard? clipboard) async {
  final selection = value.selection;
  if (!selection.isValid || selection.isCollapsed) return;
  _copiedBlocks = value.document.fragment(selection.start, selection.end);
  _copiedText = plainText(_copiedBlocks);
  if (clipboard == null) return Clipboard.setData(ClipboardData(text: _copiedText));
  return clipboard.write(text: _copiedText, html: writeHtml(_copiedBlocks));
}

/// The text on the clipboard as blocks. Null when there is no text.
Future<List<ProseBlock>?> readClipboard(MonoRichTextClipboard? clipboard, {required bool plain}) async {
  final html = plain ? null : await clipboard?.readHtml();
  if (html != null) {
    final blocks = readHtml(html);
    if (blocks.isNotEmpty) return blocks;
  }
  final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  if (text == null || text.isEmpty) return null;
  return _blocksOf(text);
}

List<ProseBlock> _blocksOf(String text) => isCopied(text) ? _copiedBlocks : readPlain(text);

/// True when [text] is the text that an editor of this app copied. One letter can also be a typed one.
bool isCopied(String text) => text.length > 1 && text == _copiedText;

/// The blocks of a plain text. An empty line starts a new paragraph. Marks of Markdown stay as text.
List<ProseBlock> readPlain(String text) => [
  for (final part in text.replaceAll(RegExp(r'\r\n?'), '\n').split(RegExp(r'\n[ \t]*\n\s*')))
    if (part.trim().isNotEmpty || !text.contains('\n')) ProseBlock.plain(ProseKind.paragraph, part),
];

/// Puts a plain text in place of the selection.
EditorValue insertPlain(EditorValue value, String text) =>
    value.isInCode ? value.insert(text.replaceAll(RegExp(r'\r\n?'), '\n')) : pasteBlocks(value, _blocksOf(text));

/// Puts blocks in place of the selection. A word with no format takes the formats at the caret, and in a list each line
/// becomes an item.
EditorValue pasteBlocks(EditorValue value, List<ProseBlock> blocks) {
  final at = value.deleteSelection();
  if (blocks.isEmpty) return at;
  final isText = blocks.every((block) => block.kind == ProseKind.paragraph);
  final first = blocks.first;
  if (blocks.length == 1 && isText && !first.text.contains('\n') && first.runs.every((run) => run.marks == 0)) {
    return value.insert(first.text);
  }
  final current = at.document.blocks[at.document.blockAt(at.selection.extentOffset)];
  if (!isText || !current.kind.isItem) return at.insertBlocks(blocks);
  final lines = [for (final block in blocks) ...linesOf(block.runs)];
  if (lines.length < 2) return at.insertBlocks(blocks);
  return at.insertBlocks([
    ProseBlock(ProseKind.paragraph, lines.first),
    for (final line in lines.skip(1)) ProseBlock(current.kind, line, level: current.level),
  ]);
}
