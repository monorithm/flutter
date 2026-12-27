import '../prose/prose_model.dart';
import 'document.dart';

// The typed marks: each function gets the text after a typed character, and gives the text with the format and without the
// marks. The result is null when the character ends no mark.

/// A mark of a text format. [inWord] is false for a mark that has no meaning in a word, for example in snake_case.
typedef _Mark = ({String sign, int marks, bool inWord});

const List<_Mark> _marks = [
  (sign: '***', marks: ProseMarks.bold | ProseMarks.italic, inWord: true),
  (sign: '___', marks: ProseMarks.bold | ProseMarks.italic, inWord: false),
  (sign: '**', marks: ProseMarks.bold, inWord: true),
  (sign: '__', marks: ProseMarks.bold, inWord: false),
  (sign: '~~', marks: ProseMarks.strike, inWord: true),
  (sign: '*', marks: ProseMarks.italic, inWord: true),
  (sign: '_', marks: ProseMarks.italic, inWord: false),
  (sign: '`', marks: ProseMarks.code, inWord: true),
];

/// A typed number of three digits or more, for example a year, starts no list.
final RegExp _listMark = RegExp(r'^\s*(?:([-*+])|(\d{1,2})\.) $');
final RegExp _quoteMark = RegExp(r'^\s*> $');
final RegExp _codeMark = RegExp(r'^```[\w-]*$');
final RegExp _wordEnd = RegExp(r'[\s!-/:-@\[-`{-~\p{P}]', unicode: true);

/// The text after a typed character, with the format of its mark.
EditorValue? typedMark(EditorValue value) {
  if (!value.isActive || !value.selection.isCollapsed || value.isInCode) return null;
  final position = value.selection.extentOffset;
  final index = value.document.blockAt(position);
  final offset = position - value.document.starts[index];
  if (offset == 0) return null;
  return value.document.blocks[index].text[offset - 1] == ' '
      ? _blockMark(value, index, offset)
      : _textMark(value, index, offset);
}

/// The code block of a line with three marks, at Enter.
EditorValue? typedFence(EditorValue value) {
  if (!value.isActive || !value.selection.isCollapsed) return null;
  final position = value.selection.extentOffset;
  final document = value.document;
  final index = document.blockAt(position);
  final block = document.blocks[index];
  final canStart = block.kind == ProseKind.paragraph || block.kind == ProseKind.quote;
  if (!canStart || position != document.endOf(index) || !_codeMark.hasMatch(block.text)) return null;
  return value.replace(document.starts[index], position, const []).setBlock(index, ProseKind.code);
}

EditorValue? _blockMark(EditorValue value, int index, int offset) {
  final block = value.document.blocks[index];
  final start = value.document.starts[index];
  final lead = block.text.substring(0, offset);
  final list = _listMark.firstMatch(lead);
  if (list == null && !_quoteMark.hasMatch(lead)) return null;
  final kind = list == null
      ? ProseKind.quote
      : list[1] != null
      ? ProseKind.bullets
      : ProseKind.numbers;
  final short = value.replace(start, start + offset, const []);
  // The marks of a list at the start of an item move the item to the second level. A touch device has no Tab key.
  if (block.kind.isItem) return list == null ? null : short.moveItemDown(index, kind);
  if (block.kind == kind) return null;
  return short.setBlock(index, kind, start: int.parse(list?[2] ?? '1'));
}

EditorValue? _textMark(EditorValue value, int index, int offset) {
  final block = value.document.blocks[index];
  final text = block.text;
  // The formats of each character: the marks in inline code are not marks.
  final formats = [
    for (final run in block.runs)
      for (var i = 0; i < run.text.length; i++) run.marks,
  ];
  bool isCode(int at) => formats[at] & ProseMarks.code != 0;
  if (isCode(offset - 1)) return null;
  final line = text.lastIndexOf('\n', offset - 1) + 1;
  for (final (:sign, :marks, :inWord) in _marks) {
    final size = sign.length;
    final close = offset - size;
    if (close <= line || !text.startsWith(sign, close) || text[close - 1] == ' ') continue;
    if (!inWord && offset < text.length && !_wordEnd.hasMatch(text[offset])) continue;
    var open = close - size;
    while (open >= line && !(text.startsWith(sign, open) && text[open + size] != ' ' && !isCode(open))) {
      open--;
    }
    if (open < line || open + size == close) continue;
    // A longer mark that is not complete.
    if ((open > line && text[open - 1] == sign[0]) || text[open + size] == sign[0]) continue;
    if (!inWord && open > line && !_wordEnd.hasMatch(text[open - 1])) continue;

    final start = value.document.starts[index];
    final after = formats[offset - 1] & ~marks;
    final inner = [
      for (final run in sliceRuns(block.runs, open + size, close))
        ProseRun(run.text, ProseMarks.clean(marks == ProseMarks.code ? marks : run.marks | marks)),
    ];
    return value.replace(start + open, start + offset, inner, marks: after);
  }
  return null;
}
