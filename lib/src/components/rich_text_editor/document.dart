import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../prose/prose_model.dart';

// The text of the editor and its changes. A change is a function of a value that gives a new value. Thus the history is a
// list of values, and a test needs no widget.

/// The eight formats, in the sequence of the toolbar.
enum EditorFormat {
  /// Bold.
  bold(marks: ProseMarks.bold),

  /// Italic.
  italic(marks: ProseMarks.italic),

  /// Strikethrough.
  strike(marks: ProseMarks.strike),

  /// Inline code.
  code(marks: ProseMarks.code),

  /// A list with bullets.
  bullets(kind: ProseKind.bullets),

  /// A list with numbers.
  numbers(kind: ProseKind.numbers),

  /// A quote.
  quote(kind: ProseKind.quote),

  /// A code block.
  codeBlock(kind: ProseKind.code);

  const EditorFormat({this.marks = ProseMarks.none, this.kind = ProseKind.paragraph});

  /// The bit of a text format, or 0 for the format of a block.
  final int marks;

  /// The kind of a block with this format.
  final ProseKind kind;

  /// The formats of a text.
  static const List<EditorFormat> letters = [bold, italic, strike, code];

  /// The formats of a block.
  static const List<EditorFormat> blocks = [bullets, numbers, quote, codeBlock];

  /// True for a format of a text.
  bool get isMark => marks != ProseMarks.none;
}

/// The blocks of a text as one sequence of characters, with a line break between two blocks.
///
/// The input method, the selection, and a screen reader use the places in this sequence. An edited text can have more than
/// the normal form of a saved text: empty blocks, and spaces at the end of a line.
@immutable
final class ProseDocument {
  /// Makes the text from [blocks].
  ProseDocument(Iterable<ProseBlock> blocks) : blocks = List.unmodifiable(_tidy(blocks));

  /// The blocks. There is always one or more.
  final List<ProseBlock> blocks;

  /// The place of the first character of each block.
  late final List<int> starts = () {
    final out = <int>[];
    var at = 0;
    for (final block in blocks) {
      out.add(at);
      at += block.text.length + 1;
    }
    return List<int>.unmodifiable(out);
  }();

  /// All the characters.
  late final String text = blocks.map((block) => block.text).join('\n');

  /// The number of characters that the reader sees.
  late final int count = proseLength(blocks);

  /// The number of characters with the line breaks.
  int get length => text.length;

  /// True for one empty paragraph.
  bool get isBlank => blocks.length == 1 && blocks.first.kind == ProseKind.paragraph && length == 0;

  /// The number of the block at [position].
  int blockAt(int position) {
    var low = 0;
    var high = starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      starts[middle] <= position ? low = middle : high = middle - 1;
    }
    return low;
  }

  /// The place of the last character of a block.
  int endOf(int block) => starts[block] + blocks[block].text.length;

  /// True when the character at [position] is the line break between two blocks.
  bool isBreak(int position) => position >= 0 && position < length && endOf(blockAt(position)) == position;

  /// The formats of the characters at the caret: those of the letter before it, else of the letter after it.
  int marksAt(int position) {
    final index = blockAt(position);
    final block = blocks[index];
    if (block.runs.isEmpty) return ProseMarks.none;
    var at = starts[index];
    final wanted = position == at ? at + 1 : position;
    for (final run in block.runs) {
      at += run.text.length;
      if (wanted <= at) return run.marks;
    }
    return ProseMarks.none;
  }

  /// The blocks between two places, for a copy. A part of one block is a paragraph.
  List<ProseBlock> fragment(int from, int to) {
    final first = blockAt(from), last = blockAt(to);
    if (first == last) {
      final block = blocks[first];
      final runs = sliceRuns(block.runs, from - starts[first], to - starts[first]);
      final isAll = runs.isNotEmpty && from == starts[first] && to == endOf(first) && block.kind == ProseKind.code;
      return [isAll ? block : ProseBlock(ProseKind.paragraph, runs)];
    }
    return [
      for (var i = first; i <= last; i++)
        blocks[i].copyWith(
          runs: sliceRuns(blocks[i].runs, i == first ? from - starts[i] : 0, i == last ? to - starts[i] : null),
        ),
    ];
  }

  @override
  bool operator ==(Object other) => other is ProseDocument && listEquals(other.blocks, blocks);

  @override
  int get hashCode => Object.hashAll(blocks);

  /// Makes the structure correct: a list has its start and two levels, an item of the second level has an item before it,
  /// and a code block has no text format.
  static List<ProseBlock> _tidy(Iterable<ProseBlock> source) {
    final out = <ProseBlock>[];
    ProseKind? list;
    for (var block in source) {
      final before = out.isEmpty ? null : out.last;
      final isAfterItem = before != null && before.kind.isItem;
      if (!block.kind.isItem) {
        if (block.level != 0 || block.start != null) block = ProseBlock(block.kind, block.runs);
        if (block.kind == ProseKind.code && block.runs.any((run) => run.marks != 0)) {
          block = ProseBlock.plain(ProseKind.code, block.text);
        }
      } else if (block.level > 0 && isAfterItem) {
        final joins = before.level > 0;
        final kind = joins ? before.kind : block.kind;
        final start = joins ? null : block.start ?? 1;
        if (kind != block.kind || start != block.start || block.level > 1) {
          block = ProseBlock(kind, block.runs, level: 1, start: start);
        }
      } else {
        final start = isAfterItem && list == block.kind ? block.start : block.start ?? 1;
        if (block.level != 0 || start != block.start) block = ProseBlock(block.kind, block.runs, start: start);
        list = block.kind;
      }
      out.add(block);
    }
    return out.isEmpty ? [ProseBlock(ProseKind.paragraph, const [])] : out;
  }
}

/// The formats of a selection.
@immutable
final class FormatState {
  /// Makes the state.
  const FormatState({this.on = const {}, this.blocked = const {}});

  /// The formats that the full selection has.
  final Set<EditorFormat> on;

  /// The formats that are not available.
  final Set<EditorFormat> blocked;

  @override
  bool operator ==(Object other) =>
      other is FormatState && setEquals(other.on, on) && setEquals(other.blocked, blocked);

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(on), Object.hashAllUnordered(blocked));
}

/// The text, its selection, and the formats of the next letters.
@immutable
final class EditorValue {
  /// Makes a value. [marks] is not null after a change of a format with no selected text.
  EditorValue(this.document, {TextSelection? selection, this.marks})
    : selection = _inside(document, selection ?? const TextSelection.collapsed(offset: -1));

  /// A value with the caret at [position].
  EditorValue.caret(ProseDocument document, int position, {int? marks})
    : this(
        document,
        selection: TextSelection.collapsed(offset: position),
        marks: marks,
      );

  /// The text.
  final ProseDocument document;

  /// The selection. It is not valid before the user was in the text.
  final TextSelection selection;

  /// The formats of the next letters, when they are not those of the letter before the caret.
  final int? marks;

  static TextSelection _inside(ProseDocument document, TextSelection selection) {
    if (!selection.isValid) return const TextSelection.collapsed(offset: -1);
    final length = document.length;
    if (selection.baseOffset <= length && selection.extentOffset <= length) return selection;
    return selection.copyWith(
      baseOffset: selection.baseOffset.clamp(0, length),
      extentOffset: selection.extentOffset.clamp(0, length),
    );
  }

  /// True when the user was in the text. The selection stays when the focus leaves, thus the caret is at the same place later.
  bool get isActive => selection.isValid;

  /// The block with the caret.
  ProseBlock get _block => document.blocks[document.blockAt(selection.extentOffset)];

  /// True when the caret is in a code block.
  bool get isInCode => isActive && _block.kind == ProseKind.code;

  /// The formats that a typed letter gets.
  int get typedMarks {
    if (!isActive || isInCode) return ProseMarks.none;
    if (marks case final marks?) return marks;
    // The letters in place of a selected text have its formats.
    return document.marksAt(selection.isCollapsed ? selection.start : selection.start + 1);
  }

  /// The same text with a different selection.
  EditorValue select(TextSelection next) =>
      next == selection ? this : EditorValue(document, selection: next, marks: _keepsMarks(next) ? marks : null);

  // The same caret can come back from the input method after some time. It does not change the formats of the next letters.
  bool _keepsMarks(TextSelection next) =>
      next.isCollapsed && selection.isCollapsed && next.extentOffset == selection.extentOffset;

  Iterable<int> get _selectedBlocks sync* {
    for (var i = document.blockAt(selection.start); i <= document.blockAt(selection.end); i++) {
      yield i;
    }
  }

  /// The formats of the selection.
  FormatState get formats {
    if (!isActive) return const FormatState();
    final kinds = {for (final i in _selectedBlocks) document.blocks[i].kind};
    final block = kinds.length > 1
        ? null
        : EditorFormat.blocks.where((format) => format.kind == kinds.first).firstOrNull;
    if (block == EditorFormat.codeBlock) {
      return const FormatState(on: {EditorFormat.codeBlock}, blocked: {...EditorFormat.letters});
    }
    final runs = [
      if (!selection.isCollapsed)
        for (final i in _selectedBlocks)
          if (document.blocks[i].kind != ProseKind.code)
            ...sliceRuns(
              document.blocks[i].runs,
              selection.start - document.starts[i],
              selection.end - document.starts[i],
            ).where((run) => run.text != '\n'),
    ];
    bool has(EditorFormat format) {
      if (runs.isEmpty) return typedMarks & format.marks != 0;
      // Inline code takes no other format. Thus it does not count for the three others.
      final own = format == EditorFormat.code ? runs : runs.where((run) => run.marks & ProseMarks.code == 0);
      return own.isNotEmpty && own.every((run) => run.marks & format.marks != 0);
    }

    final on = {...EditorFormat.letters.where(has), ?block};
    return FormatState(
      on: on,
      blocked: on.contains(EditorFormat.code)
          ? const {EditorFormat.bold, EditorFormat.italic, EditorFormat.strike}
          : const {},
    );
  }

  /// Replaces the characters between two places with [runs]. The blocks that lose their line break become one block.
  EditorValue replace(int from, int to, List<ProseRun> runs, {int? marks}) {
    final blocks = document.blocks, starts = document.starts;
    final first = document.blockAt(from), last = document.blockAt(to);
    final block = blocks[first];
    // An empty paragraph goes away, and the block after it keeps its format.
    final keepsLast = first != last && runs.isEmpty && block.kind == ProseKind.paragraph && block.text.isEmpty;
    final text = joinRuns([
      sliceRuns(block.runs, 0, from - starts[first]),
      runs,
      sliceRuns(blocks[last].runs, to - starts[last]),
    ]);
    final next = [
      ...blocks.take(first),
      (keepsLast ? blocks[last] : block).copyWith(runs: text),
      ...blocks.skip(last + 1),
    ];
    if (first != last) {
      _joinList(next, first);
      _joinList(next, first + 1);
    }
    final length = runs.fold(0, (sum, run) => sum + run.text.length);
    return EditorValue.caret(ProseDocument(next), from + length, marks: marks);
  }

  /// Two lists of the same kind with no block between them become one list: the list that starts at [index] goes on with the
  /// list before it.
  static void _joinList(List<ProseBlock> blocks, int index) {
    if (index <= 0 || index >= blocks.length) return;
    final block = blocks[index];
    if (!block.kind.isItem || block.level > 0 || block.start == null) return;
    var before = index - 1;
    while (before > 0 && blocks[before].level > 0) {
      before--;
    }
    if (blocks[before].kind == block.kind) blocks[index] = block.withStart(null);
  }

  /// Types [text] in place of the selection.
  EditorValue insert(String text) => insertRuns([ProseRun(text, typedMarks)], marks: marks);

  /// Puts [runs] in place of the selection.
  EditorValue insertRuns(List<ProseRun> runs, {int? marks}) =>
      isActive ? replace(selection.start, selection.end, runs, marks: marks) : this;

  /// Removes the selected text.
  EditorValue deleteSelection() => selection.isCollapsed ? this : replace(selection.start, selection.end, const []);

  /// Backspace: removes the selection, or the character before the caret. At the start of a block, it removes the format of the
  /// block, or joins the block with the one before it.
  EditorValue deleteBack() {
    if (!selection.isValid) return this;
    if (!selection.isCollapsed) return deleteSelection();
    final index = document.blockAt(selection.end);
    final before = document.blocks[index].text.substring(0, selection.end - document.starts[index]);
    if (before.isEmpty) return joinBackward();
    // The first letter that goes away tells the format of the next letters.
    return replace(selection.end - before.characters.last.length, selection.end, const [], marks: marks);
  }

  /// Delete: removes the selection, or the character after the caret.
  EditorValue deleteForward() {
    if (!selection.isValid) return this;
    if (!selection.isCollapsed) return deleteSelection();
    final index = document.blockAt(selection.end);
    final after = document.blocks[index].text.substring(selection.end - document.starts[index]);
    if (after.isEmpty) {
      return selection.end == document.length ? this : replace(selection.end, selection.end + 1, const []);
    }
    return replace(selection.end, selection.end + after.characters.first.length, const [], marks: marks);
  }

  /// Enter: a new block, a new line in a code block, or the end of a list or of a code block.
  EditorValue enter() {
    if (!isActive) return this;
    if (!selection.isCollapsed) return deleteSelection().enter();
    final at = selection.extentOffset;
    final index = document.blockAt(at);
    final block = document.blocks[index];
    if (block.kind == ProseKind.code) return _enterInCode(index);
    if (block.kind.isItem && block.text.isEmpty) return _leaveFormat(index);
    final offset = at - document.starts[index];
    final rest = ProseBlock(
      block.kind.isItem ? block.kind : ProseKind.paragraph,
      sliceRuns(block.runs, offset),
      level: block.level,
    );
    final keeps = typedMarks & ~ProseMarks.code;
    return EditorValue.caret(
      ProseDocument([
        ...document.blocks.take(index),
        block.copyWith(runs: sliceRuns(block.runs, 0, offset)),
        rest,
        ...document.blocks.skip(index + 1),
      ]),
      at + 1,
      marks: rest.runs.isEmpty && keeps != 0 ? keeps : null,
    );
  }

  /// Two empty lines at the end of a code. A line that has only spaces is empty.
  static final RegExp _emptyLines = RegExp(r'\n[ \t]*\n[ \t]*$');
  static final RegExp _indent = RegExp(r'^[ \t]*');

  EditorValue _enterInCode(int index) {
    final block = document.blocks[index];
    final offset = selection.extentOffset - document.starts[index];
    if (offset == block.text.length && _emptyLines.hasMatch(block.text)) {
      final code = block.text.replaceFirst(_emptyLines, '');
      final blocks = [
        ...document.blocks.take(index),
        if (code.isNotEmpty) ProseBlock.plain(ProseKind.code, code),
        ProseBlock(ProseKind.paragraph, const []),
        ...document.blocks.skip(index + 1),
      ];
      final next = ProseDocument(blocks);
      return EditorValue.caret(next, next.starts[code.isEmpty ? index : index + 1]);
    }
    // A new line has the spaces of the line before it.
    final line = block.text.substring(0, offset).split('\n').last;
    return insert('\n${_indent.stringMatch(line)}');
  }

  /// A new line in the same block.
  EditorValue breakLine() => isInCode ? deleteSelection().enter() : insertRuns(const [ProseRun('\n')], marks: marks);

  EditorValue _changeBlock(int index, ProseBlock block, {List<int> joins = const [], int? marks}) {
    final blocks = [...document.blocks]..[index] = block;
    for (final i in joins) {
      _joinList(blocks, i);
    }
    return EditorValue(ProseDocument(blocks), selection: selection, marks: marks);
  }

  /// An item goes to the first level, and all other blocks become a paragraph.
  EditorValue _leaveFormat(int index) {
    final block = document.blocks[index];
    final kind = block.level > 0 ? _listKindAt(index) : ProseKind.paragraph;
    return _changeBlock(index, ProseBlock(kind, block.runs), marks: marks);
  }

  /// The kind of the first level of the list at [index].
  ProseKind _listKindAt(int index) =>
      document.blocks.take(index + 1).toList().lastWhere((block) => block.level == 0).kind;

  /// Backspace at the start of a block: first the format of the block goes away, then the block joins the block before it.
  EditorValue joinBackward() {
    final at = selection.extentOffset;
    final index = document.blockAt(at);
    final block = document.blocks[index];
    if (at != document.starts[index]) return this;
    if (block.kind != ProseKind.paragraph) return _leaveFormat(index);
    if (index == 0) return this;
    return replace(at - 1, at, const []);
  }

  /// True when Tab can move the item to the second level: it has an item before it.
  bool _canGoDown(int index) =>
      index > 0 &&
      document.blocks[index].kind.isItem &&
      document.blocks[index].level == 0 &&
      document.blocks[index].start == null;

  /// True when the selection has an item of a list.
  bool get isInList => isActive && _selectedBlocks.any((i) => document.blocks[i].kind.isItem);

  /// Tab moves the items to the second level, and Shift with Tab moves them back.
  EditorValue moveItems({required bool back}) {
    if (!isActive) return this;
    final blocks = [...document.blocks];
    for (final i in _selectedBlocks) {
      if (back && blocks[i].level > 0) blocks[i] = ProseBlock(_listKindAt(i), blocks[i].runs);
      if (!back && _canGoDown(i)) blocks[i] = ProseBlock(blocks[i].kind, blocks[i].runs, level: 1);
    }
    return EditorValue(ProseDocument(blocks), selection: selection, marks: marks);
  }

  /// Moves one item to the second level. [kind] is the kind of a new list there.
  EditorValue? moveItemDown(int index, ProseKind kind) =>
      _canGoDown(index) ? _changeBlock(index, ProseBlock(kind, document.blocks[index].runs, level: 1)) : null;

  /// Changes the format of one block, for a typed mark.
  EditorValue setBlock(int index, ProseKind kind, {int start = 1}) => _changeBlock(
    index,
    ProseBlock(kind, document.blocks[index].runs, start: kind.isItem ? start : null),
    joins: start == 1 ? [index, index + 1] : [index + 1],
  );

  /// Sets the format of the selection, or removes it if the full selection has it. The result is null if the format is not
  /// available.
  (EditorValue, {bool on})? toggle(EditorFormat format) {
    if (!isActive) return EditorValue.caret(document, document.length).toggle(format);
    final FormatState(:on, :blocked) = formats;
    if (blocked.contains(format)) return null;
    final next = !on.contains(format);
    return (format.isMark ? _setMark(format.marks, on: next) : _setKind(format.kind, on: next), on: next);
  }

  EditorValue _setMark(int mark, {required bool on}) {
    // Inline code removes the other text formats.
    int change(int marks) => ProseMarks.clean(on ? (mark == ProseMarks.code ? mark : marks | mark) : marks & ~mark);
    if (selection.isCollapsed) return EditorValue(document, selection: selection, marks: change(typedMarks));
    return _changeMarks(selection.start, selection.end, change);
  }

  EditorValue _changeMarks(int from, int to, int Function(int marks) change) {
    final blocks = [...document.blocks];
    for (var i = document.blockAt(from); i <= document.blockAt(to); i++) {
      final start = document.starts[i];
      if (blocks[i].kind == ProseKind.code) continue;
      final runs = blocks[i].runs;
      final first = (from - start).clamp(0, blocks[i].text.length);
      final last = (to - start).clamp(0, blocks[i].text.length);
      blocks[i] = blocks[i].copyWith(
        runs: joinRuns([
          sliceRuns(runs, 0, first),
          [for (final run in sliceRuns(runs, first, last)) ProseRun(run.text, change(run.marks))],
          sliceRuns(runs, last),
        ]),
      );
    }
    return EditorValue(ProseDocument(blocks), selection: selection);
  }

  EditorValue _setKind(ProseKind kind, {required bool on}) {
    final selected = _selectedBlocks.toSet();
    if (kind.isItem && on) {
      // The full list changes, and not only one item of it.
      for (final group in _listsWith(selected)) {
        selected.addAll(group);
      }
    }
    final out = <ProseBlock>[];
    final changed = <int>[];
    // A code block that becomes lines moves the selection by no character: a line break stays a line break.
    for (var i = 0; i < document.blocks.length; i++) {
      final block = document.blocks[i];
      final from = out.length;
      if (!selected.contains(i)) {
        out.add(block);
        continue;
      } else if (!on) {
        out.addAll(_plainBlocks(block, ProseKind.paragraph));
      } else if (kind.isItem && block.kind.isItem) {
        out.add(ProseBlock(kind, block.runs, level: block.level, start: block.start == null ? null : 1));
      } else if (kind == ProseKind.code && out.isNotEmpty && selected.contains(i - 1)) {
        // The code blocks that touch each other become one block, with a line for each one.
        out.last = ProseBlock.plain(ProseKind.code, '${out.last.text}\n${block.text}');
      } else if (kind == ProseKind.code) {
        out.add(ProseBlock.plain(ProseKind.code, block.text));
      } else if (kind.isItem) {
        out.addAll(_plainBlocks(block, kind));
      } else {
        out.add(ProseBlock(kind, block.runs));
      }
      changed.addAll([for (var n = from; n <= out.length; n++) n]);
    }
    for (final i in changed) {
      _joinList(out, i);
    }
    return EditorValue(ProseDocument(out), selection: selection, marks: kind == ProseKind.code && on ? null : marks);
  }

  /// Each line of a code block becomes a block.
  static Iterable<ProseBlock> _plainBlocks(ProseBlock block, ProseKind kind) => block.kind == ProseKind.code
      ? block.text.split('\n').map((line) => ProseBlock.plain(kind, line))
      : [ProseBlock(kind, block.runs)];

  /// The items of the lists, or of their second level, that have a selected item.
  Iterable<Set<int>> _listsWith(Set<int> selected) sync* {
    final blocks = document.blocks;
    for (final index in {...selected}) {
      final level = blocks[index].level;
      if (!blocks[index].kind.isItem) continue;
      bool isIn(int i) => i >= 0 && i < blocks.length && blocks[i].kind.isItem && blocks[i].level >= level;
      final group = {index};
      for (var i = index; blocks[i].start == null || blocks[i].level > level; i--) {
        if (!isIn(i - 1)) break;
        if (blocks[i - 1].level == level) group.add(i - 1);
      }
      for (var i = index + 1; isIn(i) && (blocks[i].start == null || blocks[i].level > level); i++) {
        if (blocks[i].level == level) group.add(i);
      }
      yield group;
    }
  }

  /// Puts blocks from the clipboard in place of the selection.
  EditorValue insertBlocks(List<ProseBlock> source) {
    if (!isActive || source.isEmpty) return this;
    if (!selection.isCollapsed) return deleteSelection().insertBlocks(source);
    if (isInCode) return insert(plainText(source));
    final at = selection.extentOffset;
    final index = document.blockAt(at);
    final block = document.blocks[index];
    final offset = at - document.starts[index];
    if (source.length == 1 && source.first.kind == ProseKind.paragraph) return insertRuns(source.first.runs);

    final head = sliceRuns(block.runs, 0, offset), tail = sliceRuns(block.runs, offset);
    final first = source.first, last = source.last;
    final isEmpty = block.text.isEmpty;
    // The first paragraph goes on with the block at the caret. A different block starts below it.
    final joins = first.kind == ProseKind.paragraph && !(isEmpty && block.kind == ProseKind.paragraph);
    final lead = [
      if (joins)
        block.copyWith(runs: joinRuns([head, first.runs]))
      else if (head.isNotEmpty)
        block.copyWith(runs: head),
    ];
    final body = [...lead, ...source.skip(joins ? 1 : 0)];
    final end = body.last;
    final caret = end.text.length;
    final takesTail = tail.isNotEmpty && last.kind != ProseKind.code;
    if (takesTail) body.last = end.copyWith(runs: joinRuns([end.runs, tail]));
    final blocks = [
      ...document.blocks.take(index),
      ...body,
      if (tail.isNotEmpty && !takesTail) block.copyWith(runs: tail),
      ...document.blocks.skip(index + 1),
    ];
    _joinList(blocks, index + lead.length);
    _joinList(blocks, index + body.length);
    final next = ProseDocument(blocks);
    return EditorValue.caret(next, next.starts[index + body.length - 1] + caret);
  }

  @override
  bool operator ==(Object other) =>
      other is EditorValue && other.document == document && other.selection == selection && other.marks == marks;

  @override
  int get hashCode => Object.hash(document, selection, marks);
}

/// The characters of [blocks] for a different app: an empty line between two paragraphs, and a line for each item.
String plainText(List<ProseBlock> blocks) {
  final out = StringBuffer();
  for (var i = 0; i < blocks.length; i++) {
    if (i > 0) out.write(blocks[i].kind.isItem && blocks[i - 1].kind.isItem ? '\n' : '\n\n');
    out.write(blocks[i].text);
  }
  return out.toString();
}

/// The place of the letter at [offset] of [before] in the text [after], which has one change.
int movedOffset(int offset, String before, String after) {
  final least = math.min(before.length, after.length);
  var start = 0;
  while (start < least && before.codeUnitAt(start) == after.codeUnitAt(start)) {
    start++;
  }
  var end = 0;
  while (end < least - start &&
      before.codeUnitAt(before.length - 1 - end) == after.codeUnitAt(after.length - 1 - end)) {
    end++;
  }
  if (offset >= before.length - end) return offset + after.length - before.length;
  return math.min(offset, after.length - end);
}
