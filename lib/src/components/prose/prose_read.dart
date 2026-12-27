import 'prose_inline.dart';
import 'prose_model.dart';

// The reader of a saved text. It changes Markdown to the model of the eight formats. It obeys the rules of CommonMark for
// paragraphs, lists, quotes, and code blocks. All other parts stay as text: a heading, a link, an image, a table, and HTML.

final RegExp _fence = RegExp(r'^( {0,3})(`{3,}|~{3,})(.*)$', dotAll: true);
final RegExp _quote = RegExp(r'^(?: {0,3}> ?)+');
final RegExp _item = RegExp(r'^( {0,3})([-*+]|(\d{1,9})[.)])( *)(.*)$', dotAll: true);
final RegExp _heading = RegExp(r'^ {0,3}#{1,6}(?: |$)');
final RegExp _rule = RegExp(r'^(?:-{3,}|\*{3,}|_{3,}|=+)$');
final RegExp _leadingGaps = RegExp(r'^[ \t]+');
final RegExp _itemTab = RegExp(r'^( *(?:[-*+]|\d{1,9}[.)]))\t');

/// A list in a list in a list has no end. After this depth, all is text.
const int _deepest = 8;

/// A tab at the start of a line is an indent of four spaces. A tab after the sign of an item is one space.
String _openTabs(String line) => line.contains('\t')
    ? line
          .replaceFirstMapped(_leadingGaps, (lead) => lead[0]!.replaceAll('\t', '    '))
          .replaceFirstMapped(_itemTab, (sign) => '${sign[1]} ')
    : line;

/// A line of three or more of the same sign, for example ---. It has no format here, thus it is text and not an item.
bool _isRule(String line) => _rule.hasMatch(line.replaceAll(RegExp(r'[ \t]'), ''));

/// The sign of an item. A different sign starts a different list. The indent is the column of the text: the other lines of
/// the item start there.
typedef _Marker = ({String sign, int? number, int indent, String text});

_Marker? _markerOf(String line) {
  final match = _item.firstMatch(line);
  if (match == null || _isRule(line)) return null;
  final lead = match[1]!, mark = match[2]!, digits = match[3], space = match[4]!, text = match[5]!;
  if (space.isEmpty && text.isNotEmpty) return null;
  final gap = text.isEmpty || space.length > 4 ? 1 : space.length;
  return (
    sign: mark[mark.length - 1],
    number: digits == null ? null : int.parse(digits),
    indent: lead.length + mark.length + gap,
    text: text,
  );
}

/// The start of a fence of code. A fence of ` has no ` after it on its line.
RegExpMatch? _fenceOf(String line) {
  final match = _fence.firstMatch(line);
  return match != null && !(match[2]!.startsWith('`') && match[3]!.contains('`')) ? match : null;
}

/// True when a line ends the paragraph before it.
bool _endsParagraph(String line) {
  final item = _markerOf(line);
  // An item with no text, and a number that is not 1, are frequently a part of the text.
  return _fenceOf(line) != null ||
      _quote.hasMatch(line) ||
      _heading.hasMatch(line) ||
      _isRule(line) ||
      (item != null && item.text.isNotEmpty && (item.number ?? 1) == 1);
}

/// The text of blocks, for a place that can hold only text: an item or a quote.
List<ProseRun> _textOf(Iterable<ProseBlock> blocks) {
  final lines = <List<ProseRun>>[];
  for (final group in ProseGroup.of(blocks)) {
    var number = group.start;
    for (final ProseItem(:block, :items) in group.items) {
      switch (block.kind) {
        case ProseKind.paragraph || ProseKind.quote:
          lines.add(block.runs);
        case ProseKind.code:
          for (final line in block.text.split('\n')) {
            lines.add([if (line.isNotEmpty) ProseRun(line, ProseMarks.code)]);
          }
        case ProseKind.bullets || ProseKind.numbers:
          lines.add([ProseRun(block.kind == ProseKind.bullets ? '\u2022 ' : '${number++}. '), ...block.runs]);
          var second = items.isEmpty ? 1 : items.first.start ?? 1;
          for (final item in items) {
            lines.add([ProseRun(items.first.kind == ProseKind.bullets ? '\u2022 ' : '${second++}. '), ...item.runs]);
          }
      }
    }
  }
  // An empty line of a code stays, thus this is not the normal form.
  final out = <ProseRun>[];
  for (var i = 0; i < lines.length; i++) {
    if (i > 0) out.add(const ProseRun('\n'));
    out.addAll(lines[i]);
  }
  return out;
}

/// An item has one text and one list of the second level. The items of a deeper level go into the second level.
List<ProseBlock> _itemOf(List<String> lines, int depth, ProseKind kind, int? start) {
  final blocks = _readBlocks(lines, depth);
  final lists = [
    for (final block in blocks)
      if (block.kind.isItem) block,
  ];
  final runs = _textOf(blocks.where((block) => !block.kind.isItem));
  return [
    ProseBlock(kind, runs, start: start),
    for (var i = 0; i < lists.length; i++)
      ProseBlock(lists.first.kind, lists[i].runs, level: 1, start: i == 0 ? lists.first.start : null),
  ];
}

List<ProseBlock> _readBlocks(List<String> source, int depth) {
  final blocks = <ProseBlock>[];
  final lines = [for (final line in source) _openTabs(line)];
  var i = 0;
  bool more() => i < lines.length;
  while (more()) {
    final line = lines[i];
    final fence = _fenceOf(line);
    final item = depth < _deepest ? _markerOf(line) : null;
    if (isBlankLine(line)) {
      i++;
    } else if (fence != null) {
      final sign = fence[2]!;
      final lead = RegExp('^ {0,${fence[1]!.length}}');
      final text = <String>[];
      for (i++; more(); i++) {
        final end = _fence.firstMatch(lines[i]);
        if (end != null && end[2]!.startsWith(sign) && isBlankLine(end[3]!)) break;
        // The spaces before the fence are not a part of the code. The tabs of the code stay.
        text.add(source[i].replaceFirst(lead, ''));
      }
      i++;
      blocks.add(ProseBlock.plain(ProseKind.code, text.join('\n')));
    } else if (depth < _deepest && _quote.hasMatch(line)) {
      final own = <String>[];
      for (; more(); i++) {
        final mark = _quote.firstMatch(lines[i]);
        if (mark != null) {
          own.add(lines[i].substring(mark.end));
        } else if (isBlankLine(lines[i]) || isBlankLine(own.last) || _endsParagraph(lines[i])) {
          break;
        } else {
          own.add(lines[i]);
        }
      }
      blocks.add(ProseBlock(ProseKind.quote, _textOf(_readBlocks(own, _deepest - 1))));
    } else if (item != null) {
      final kind = item.number == null ? ProseKind.bullets : ProseKind.numbers;
      _Marker? next = item;
      while (next != null && next.sign == item.sign && (next.number == null) == (item.number == null)) {
        final own = [next.text];
        final indent = next.indent;
        var blank = false;
        for (i++; more(); i++) {
          final at = lines[i];
          final inside = at.length > indent ? at.substring(0, indent) : at;
          if (isBlankLine(at)) {
            own.add('');
          } else if (isBlankLine(inside) && at.length > indent) {
            own.add(at.substring(indent));
          } else if (blank || _endsParagraph(at) || _markerOf(at) != null) {
            break;
          } else {
            own.add(at);
          }
          blank = isBlankLine(at);
        }
        blocks.addAll(_itemOf(own, depth + 1, kind, identical(next, item) ? item.number ?? 1 : null));
        next = more() ? _markerOf(lines[i]) : null;
      }
    } else {
      final own = [line];
      for (i++; more() && !_isRule(line) && !_heading.hasMatch(line); i++) {
        if (isBlankLine(lines[i]) || _endsParagraph(lines[i])) break;
        own.add(lines[i]);
      }
      blocks.add(ProseBlock(ProseKind.paragraph, readRuns(own.map(trimStartGaps).join('\n'))));
    }
  }
  return blocks;
}

/// Reads a saved text. The result can hold only the eight formats.
List<ProseBlock> parseProse(String markdown) =>
    cleanBlocks(_readBlocks(wellFormed(markdown).split(RegExp(r'\r\n?|\n')), 0));
