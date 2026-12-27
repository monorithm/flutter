import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'prose_inline.dart';
import 'prose_model.dart';
import 'prose_read.dart';

// The writer of a text. It changes the model of the eight formats to Markdown. A character of the text that looks like a mark
// gets a backslash. Thus each renderer of Markdown shows it as text, and no renderer finds HTML, a link, an image, a heading,
// or a table in it.

final RegExp _signs = RegExp(r'[\\`*~\[]');
// In a word, for example snake_case, this character is not a mark.
final RegExp _underscore = RegExp(r'(?<![\p{L}\p{N}])_|_(?![\p{L}\p{N}])', unicode: true);
final RegExp _tag = RegExp(r'<(?=[a-z/!?])', caseSensitive: false);
final RegExp _entity = RegExp(r'&(?=#?\w+;)');
// Some renderers make a link of each address. The backslash prevents it, because a link is not one of the formats.
final RegExp _address = RegExp(r'(?:https?|ftp)(?=://)|www(?=\.)', caseSensitive: false);
final RegExp _mail = RegExp(r'(?<=[\w.+-])@(?=[\w-])');

String _escapeText(String text) => text
    .replaceAllMapped(_signs, (sign) => '\\${sign[0]}')
    .replaceAll(_underscore, r'\_')
    .replaceAll(_tag, r'\<')
    .replaceAll(_entity, r'\&')
    .replaceAllMapped(_address, (address) => '${address[0]}\\')
    .replaceAll(_mail, r'\@');

final RegExp _blockStart = RegExp(r'^(?:[-+](?:[ \t]|$)|#{1,6}(?:[ \t]|$)|>|\|)');
final RegExp _rule = RegExp(r'^[|:\-=][|:\-= \t]*$');
final RegExp _number = RegExp(r'^(\d{1,9})([.)])(?=[ \t]|$)');

/// A line that starts as a list, a heading, a quote, a table, or a rule gets a backslash.
String _escapeStart(String line) {
  final isRule = _rule.hasMatch(line) && (line.contains('-') || line.contains('='));
  if (_blockStart.hasMatch(line) || isRule) return '\\$line';
  return line.replaceFirstMapped(_number, (number) => '${number[1]}\\${number[2]}');
}

/// Inline code. The marks have more ` than the code, and a space separates them from a ` at the end of the code.
String _writeCode(String text) {
  final sizes = {for (final run in RegExp('`+').allMatches(text)) run[0]!.length};
  var size = 1;
  while (sizes.contains(size)) {
    size++;
  }
  final mark = '`' * size;
  final isPadded = text.startsWith(' ') && text.endsWith(' ') && text.replaceAll(' ', '').isNotEmpty;
  final gap = text.startsWith('`') || text.endsWith('`') || isPadded ? ' ' : '';
  return '$mark$gap$text$gap$mark';
}

final RegExp _space = RegExp(r'\s');
bool _isGap(String c) => _space.hasMatch(c);
bool _isLetter(String c) => !_isGap(c) && !isPunctuation(c);
bool _never(String c) => false;

/// The text of a run, with its first or its last character as a number, for example &#97;. CommonMark reads it as a sign.
String _writeText(String text, bool Function(String c) first, bool Function(String c) last) {
  final letters = [for (final rune in text.runes) String.fromCharCode(rune)];
  final from = letters.isNotEmpty && first(letters.first) ? 1 : 0;
  final to = letters.length > from && last(letters.last) ? letters.length - 1 : letters.length;
  String numbers(Iterable<String> part) => part.map((c) => '&#${c.runes.first};').join();
  return numbers(letters.take(from)) + _escapeText(letters.sublist(from, to).join()) + numbers(letters.skip(to));
}

/// Writes one line. The strict form has no line that a reader of CommonMark can read in a different way.
String _writeLine(List<ProseRun> line, {required bool strict}) {
  final signs = {ProseMarks.bold: '**', ProseMarks.italic: strict ? '_' : '*', ProseMarks.strike: '~~'};
  int marksAt(int i) => i < line.length && line[i].marks & ProseMarks.code == 0 ? line[i].marks : 0;
  // The number of the runs, from this one, that have the mark.
  int reach(int mark, int i) {
    var to = i;
    while (marksAt(to) & mark != 0) {
      to++;
    }
    return to - i;
  }

  final open = <int>[];
  // The marks between two runs: first the marks that end, then the marks that start.
  final changes = <({String ends, String starts})>[];
  for (var i = 0; i <= line.length; i++) {
    final need = marksAt(i);
    final keep = open.indexWhere((mark) => need & mark == 0);
    final ends = keep < 0 ? <int>[] : open.sublist(keep).reversed.toList();
    if (keep >= 0) open.removeRange(keep, open.length);
    final starts = [
      for (final mark in ProseMarks.letters)
        if (need & mark != 0 && !open.contains(mark)) mark,
    ];
    // The mark that ends last starts first. The sort keeps the sequence of equal marks.
    mergeSort(starts, compare: (a, b) => reach(b, i) - reach(a, i));
    open.addAll(starts);
    changes.add((ends: ends.map((mark) => signs[mark]).join(), starts: starts.map((mark) => signs[mark]).join()));
  }
  String textAt(int i) {
    if (i >= line.length) return '';
    final ProseRun(:text, :marks) = line[i];
    if (marks & ProseMarks.code != 0) return _writeCode(text);
    if (!strict) return _escapeText(text);
    final before = changes[i], after = changes[i + 1];
    // A mark that starts cannot be before a space, and a mark that ends cannot be after a space. A letter at the outer side
    // of a mark can hide it.
    return _writeText(
      text,
      before.starts.isNotEmpty
          ? _isGap
          : before.ends.isNotEmpty
          ? _isLetter
          : _never,
      after.ends.isNotEmpty
          ? _isGap
          : after.starts.isNotEmpty
          ? _isLetter
          : _never,
    );
  }

  return [for (var i = 0; i < changes.length; i++) changes[i].ends + changes[i].starts + textAt(i)].join();
}

/// True when each version of CommonMark reads the line as these runs.
bool _reads(String line, List<ProseRun> runs) =>
    listEquals(readRuns(line), runs) &&
    (!line.runes.any((rune) => isSymbol(String.fromCharCode(rune))) ||
        listEquals(readRuns(line, symbols: false), runs));

final Expando<String> _written = Expando();

/// The text of a block. The usual form has the marks that people know. CommonMark cannot read it in some places, for example
/// when bold text ends with a quotation mark and a letter comes next. Then the strict form replaces the usual form.
///
/// The runs of a block do not change. Thus each block is written one time, and a letter in a long text is fast.
String _writeRuns(List<ProseRun> runs) => _written[runs] ??= [
  for (final line in linesOf(runs))
    () {
      final usual = _writeLine(line, strict: false);
      return _escapeStart(_reads(usual, line) ? usual : _writeLine(line, strict: true));
    }(),
].join('\\\n');

/// The largest number of an item in CommonMark has nine digits.
const int _lastNumber = 999999999;

String _writeItems(List<ProseItem> items, ProseKind kind, int first, {required bool second}) {
  final start = math.min(first, _lastNumber - items.length);
  final out = <String>[];
  for (var i = 0; i < items.length; i++) {
    final ProseItem(:block, items: inner) = items[i];
    // Two lists with no block between them have different signs. If not, they become one list.
    final sign = kind == ProseKind.bullets ? (second ? '*' : '-') : '${start + i}${second ? ')' : '.'}';
    final lines = _writeRuns(block.runs).split('\n');
    if (inner.isNotEmpty) {
      final innerStart = inner.first.start ?? 1;
      // After a text, an item with no text or with a different first number is a part of that text. An empty line separates
      // them.
      if (block.runs.isNotEmpty && (innerStart != 1 || inner.first.runs.isEmpty)) lines.add('');
      final text = _writeItems(
        [for (final item in inner) ProseItem(item)],
        inner.first.kind,
        innerStart,
        second: false,
      );
      lines.addAll(text.split('\n'));
    }
    final indent = ' ' * (sign.length + 1);
    for (var n = 0; n < lines.length; n++) {
      final line = lines[n];
      out.add(
        n == 0
            ? line.isEmpty
                  ? sign
                  : '$sign $line'
            : line.isEmpty
            ? ''
            : indent + line,
      );
    }
  }
  return out.join('\n');
}

String _writeGroup(ProseGroup group, {required bool second}) {
  final block = group.items.first.block;
  switch (group.kind) {
    case ProseKind.paragraph:
      return _writeRuns(block.runs);
    case ProseKind.quote:
      return _writeRuns(block.runs).split('\n').map((line) => '> $line').join('\n');
    case ProseKind.code:
      final longest = RegExp('`+').allMatches(block.text).fold(2, (most, run) => math.max(most, run[0]!.length));
      final fence = '`' * (longest + 1);
      return '$fence\n${block.text}\n$fence';
    case ProseKind.bullets || ProseKind.numbers:
      return _writeItems(group.items, group.kind, group.start, second: second);
  }
}

/// Writes a text as Markdown. An empty paragraph has no form in Markdown, thus it goes away.
String writeProse(Iterable<ProseBlock> blocks) {
  ProseKind? kind;
  var second = false;
  final out = <String>[];
  for (final group in ProseGroup.of(cleanBlocks(blocks))) {
    second = group.kind == kind && !second;
    kind = group.kind;
    out.add(_writeGroup(group, second: second));
  }
  return out.join('\n\n');
}

/// Keeps only the eight formats of a text of Markdown.
String cleanProse(String markdown) => writeProse(parseProse(markdown));
