import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

// The model of a text with the eight formats (contracts: rich-text-editor and prose). It can hold only these formats. Thus a
// text that goes through the model has no HTML, no link, and no image.

/// The formats of a part of a text, as the bits of a number. Inline code takes no other format.
abstract final class ProseMarks {
  /// No format.
  static const int none = 0;

  /// The format bold.
  static const int bold = 1;

  /// The format italic.
  static const int italic = 2;

  /// The format strikethrough.
  static const int strike = 4;

  /// The format inline code.
  static const int code = 8;

  /// The formats that can be together, in the sequence of the toolbar.
  static const List<int> letters = [bold, italic, strike];

  /// The permitted formats of [marks]: inline code is alone.
  static int clean(int marks) => marks & code != 0 ? code : marks & (bold | italic | strike);
}

/// A part of a text with the same formats. The character U+000A is a line break.
@immutable
final class ProseRun {
  /// Gives [marks] to [text].
  const ProseRun(this.text, [this.marks = ProseMarks.none]);

  /// The characters.
  final String text;

  /// The formats, see [ProseMarks].
  final int marks;

  @override
  bool operator ==(Object other) => other is ProseRun && other.text == text && other.marks == marks;

  @override
  int get hashCode => Object.hash(text, marks);

  @override
  String toString() => marks == 0 ? '"$text"' : '"$text"/$marks';
}

/// The format of a block. A paragraph has none.
enum ProseKind {
  /// A paragraph.
  paragraph,

  /// An item of a list with bullets.
  bullets,

  /// An item of a list with numbers.
  numbers,

  /// A quote.
  quote,

  /// A code block.
  code;

  /// True for an item of a list.
  bool get isItem => this == bullets || this == numbers;
}

/// A block of a text: a paragraph, an item of a list, a quote, or a code block.
///
/// The items of a list are blocks one after the other. An item of the second level comes after its item of the first level.
@immutable
final class ProseBlock {
  /// Makes a block.
  ProseBlock(this.kind, this.runs, {this.level = 0, this.start});

  /// A block with one text and no text format.
  ProseBlock.plain(ProseKind kind, String text, {int level = 0, int? start})
    : this(kind, text.isEmpty ? const [] : [ProseRun(text)], level: level, start: start);

  /// The format of the block.
  final ProseKind kind;

  /// The text. No run is empty, and two runs one after the other have different formats.
  final List<ProseRun> runs;

  /// The level of an item in its list: 0 or 1.
  final int level;

  /// The first number of a list, at the first item of the list and of its second level. Null: the item continues the list
  /// before it. A list with bullets has the number 1.
  final int? start;

  /// The characters of the block.
  late final String text = runs.length == 1 ? runs.first.text : runs.map((run) => run.text).join();

  /// The same block with some changes.
  ProseBlock copyWith({ProseKind? kind, List<ProseRun>? runs, int? level}) =>
      ProseBlock(kind ?? this.kind, runs ?? this.runs, level: level ?? this.level, start: start);

  /// The same block with a different start of its list.
  ProseBlock withStart(int? start) => ProseBlock(kind, runs, level: level, start: start);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProseBlock &&
          other.kind == kind &&
          other.level == level &&
          other.start == start &&
          listEquals(other.runs, runs);

  @override
  int get hashCode => Object.hash(kind, level, start, Object.hashAll(runs));

  @override
  String toString() => '${kind.name}${level > 0 ? '+' : ''}${start == null ? '' : '($start)'}$runs';
}

/// An item of a list with its second level.
final class ProseItem {
  /// Makes an item.
  ProseItem(this.block);

  /// The text of the item.
  final ProseBlock block;

  /// The items of the second level.
  final List<ProseBlock> items = [];
}

/// The items of one list, or one other block. The writer, the numbers of a list, and a screen reader need the lists.
final class ProseGroup {
  /// Makes a group.
  ProseGroup(this.kind, this.start);

  /// The format of the blocks.
  final ProseKind kind;

  /// The first number of a list.
  final int start;

  /// The items. A block that is not an item is alone.
  final List<ProseItem> items = [];

  /// Puts [blocks] in groups.
  static List<ProseGroup> of(Iterable<ProseBlock> blocks) {
    final groups = <ProseGroup>[];
    for (final block in blocks) {
      final last = groups.isEmpty ? null : groups.last;
      final isInList = last != null && last.kind.isItem;
      if (block.kind.isItem && block.level > 0 && isInList) {
        last.items.last.items.add(block);
      } else if (isInList && last.kind == block.kind && block.start == null) {
        last.items.add(ProseItem(block));
      } else {
        groups.add(ProseGroup(block.kind, block.start ?? 1)..items.add(ProseItem(block)));
      }
    }
    return groups;
  }
}

/// Collects runs. A text with the formats of the text before it goes into the same run.
///
/// The parts become one text only at the end of the run: with a copy at each step, a long text would stop the app.
final class RunCollector {
  final List<ProseRun> _runs = [];
  final StringBuffer _text = StringBuffer();
  int _marks = ProseMarks.none;

  /// True before the first text.
  bool get isEmpty => _runs.isEmpty && _text.isEmpty;

  /// Adds [text] at the end.
  void add(String text, int marks) {
    if (text.isEmpty) return;
    if (marks != _marks) _endRun();
    _marks = marks;
    _text.write(text);
  }

  void _endRun() {
    if (_text.isEmpty) return;
    _runs.add(ProseRun(_text.toString(), _marks));
    _text.clear();
  }

  /// Ends the last run, and gives all runs.
  List<ProseRun> finish() {
    _endRun();
    return _runs;
  }
}

final RegExp _half = RegExp(r'\p{Cs}', unicode: true);

/// [text] with the sign U+FFFD in place of a half of a character. A server or an app that cuts a text can make one, for example
/// in an emoji. Flutter cannot show a text with a half: it replaces the full text.
String wellFormed(String text) => text.replaceAll(_half, '\ufffd');

/// The part of [runs] between two places.
List<ProseRun> sliceRuns(List<ProseRun> runs, int from, [int? to]) {
  final out = RunCollector();
  var at = 0;
  for (final run in runs) {
    final end = at + run.text.length;
    final first = from > at ? from - at : 0;
    final last = to != null && to < end ? to - at : run.text.length;
    if (last > first) out.add(run.text.substring(first, last), run.marks);
    at = end;
  }
  return out.finish();
}

/// The runs of [parts], one after the other.
List<ProseRun> joinRuns(Iterable<List<ProseRun>> parts) {
  final out = RunCollector();
  for (final part in parts) {
    for (final run in part) {
      out.add(run.text, run.marks);
    }
  }
  return out.finish();
}

final RegExp _space = RegExp(r'\s');
bool _isGap(int unit) => unit == 0x20 || unit == 0x09;

/// [text] with no spaces and no tabs at its start. Other white space stays, for example a no-break space.
String trimStartGaps(String text) {
  var from = 0;
  while (from < text.length && _isGap(text.codeUnitAt(from))) {
    from++;
  }
  return text.substring(from);
}

/// [text] with no spaces and no tabs at its end.
String trimEndGaps(String text) {
  var to = text.length;
  while (to > 0 && _isGap(text.codeUnitAt(to - 1))) {
    to--;
  }
  return text.substring(0, to);
}

/// One line in the normal form. Markdown and HTML do not keep the spaces at the two ends of a line. White space between two
/// texts has only the formats that the two texts have, because a mark of Markdown cannot start or end at a space.
List<ProseRun> _cleanLine(List<ProseRun> line) {
  final out = RunCollector();
  final gap = StringBuffer();
  var common = 0;
  for (final ProseRun(:text, :marks) in line) {
    final isCode = marks & ProseMarks.code != 0;
    final own = isCode ? 0 : ProseMarks.clean(marks);
    var from = 0;
    var to = text.length;
    if (!isCode) {
      while (from < to && _space.hasMatch(text[from])) {
        from++;
      }
      while (to > from && _space.hasMatch(text[to - 1])) {
        to--;
      }
    }
    gap.write(text.substring(0, from));
    common &= own;
    if (from == to) continue;
    out
      ..add(out.isEmpty ? trimStartGaps('$gap') : '$gap', common)
      ..add(text.substring(from, to), isCode ? ProseMarks.code : own);
    gap
      ..clear()
      ..write(text.substring(to));
    common = own;
  }
  out.add(trimEndGaps(out.isEmpty ? trimStartGaps('$gap') : '$gap'), ProseMarks.none);
  return out.finish();
}

/// The lines of a text in the normal form, with no empty line at the start or at the end.
List<List<ProseRun>> linesOf(Iterable<ProseRun> runs) {
  final lines = <List<ProseRun>>[[]];
  for (final ProseRun(:text, :marks) in runs) {
    final parts = text.split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) lines.add([]);
      if (parts[i].isNotEmpty) lines.last.add(ProseRun(parts[i], marks));
    }
  }
  final clean = [for (final line in lines) _cleanLine(line)];
  final from = clean.indexWhere((line) => line.isNotEmpty);
  return from < 0 ? [] : clean.sublist(from, clean.lastIndexWhere((line) => line.isNotEmpty) + 1);
}

/// One text from its lines. A line break has no formats.
List<ProseRun> runsOf(Iterable<List<ProseRun>> lines) {
  final out = RunCollector();
  var isFirst = true;
  for (final line in lines) {
    if (!isFirst) out.add('\n', ProseMarks.none);
    isFirst = false;
    for (final run in line) {
      out.add(run.text, run.marks);
    }
  }
  return out.finish();
}

final RegExp _blank = RegExp(r'^[ \t]*$');

/// True for a line with only spaces and tabs. A no-break space is a text.
bool isBlankLine(String line) => _blank.hasMatch(line);

// The runs of a block do not change. Thus each block gets its normal form one time, and a letter in a long text is fast.
final Expando<List<ProseRun>> _normal = Expando();

List<ProseRun> _normalRuns(List<ProseRun> runs) => _normal[runs] ??= runsOf(linesOf(runs));

/// The normal form of a text: a block with no text goes away, and each list has its start. The writer uses it, and the
/// reader gives it.
List<ProseBlock> cleanBlocks(Iterable<ProseBlock> blocks) {
  final out = <ProseBlock>[];
  for (final group in ProseGroup.of(blocks)) {
    final first = group.items.first.block;
    if (group.kind == ProseKind.code) {
      final text = first.text.replaceAll(RegExp(r'\r\n?'), '\n');
      // A blank line has only spaces and tabs. A line break is not one of them.
      if (text.isNotEmpty && !isBlankLine(text)) out.add(ProseBlock.plain(ProseKind.code, text));
      continue;
    }
    if (!group.kind.isItem) {
      final runs = _normalRuns(first.runs);
      if (runs.isNotEmpty) out.add(ProseBlock(group.kind, runs));
      continue;
    }
    final list = <ProseBlock>[];
    for (final item in group.items) {
      final isFirst = list.isEmpty;
      final start = group.kind == ProseKind.numbers ? group.start : 1;
      list.add(ProseBlock(group.kind, _normalRuns(item.block.runs), start: isFirst ? start : null));
      final second = [for (final sub in item.items) _normalRuns(sub.runs)];
      if (second.every((runs) => runs.isEmpty)) continue;
      final kind = item.items.first.kind;
      for (var i = 0; i < second.length; i++) {
        final subStart = kind == ProseKind.numbers ? item.items.first.start ?? 1 : 1;
        list.add(ProseBlock(kind, second[i], level: 1, start: i == 0 ? subStart : null));
      }
    }
    if (list.any((item) => item.runs.isNotEmpty)) out.addAll(list);
  }
  return out;
}

/// The number of the characters that the reader sees: no marks and no line breaks.
int proseLength(Iterable<ProseBlock> blocks) =>
    cleanBlocks(blocks).fold(0, (sum, block) => sum + _visibleLength(block.text));

final RegExp _usual = RegExp(r'^[\x20-\x7e]*$');

int _visibleLength(String text) {
  final visible = text.replaceAll('\n', '');
  // For the usual letters, a character is one unit. Thus a long text is fast.
  return _usual.hasMatch(visible) ? visible.length : visible.characters.length;
}
