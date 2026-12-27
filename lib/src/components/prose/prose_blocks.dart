import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'prose_model.dart';

// The text that the app writes. It has only the eight formats, thus it can have no link, no image, and no table.

/// A part of a text with the same formats, for `MonoProse.blocks`. The character `\n` is a line break.
@immutable
final class MonoProseRun {
  /// Gives the formats to [text]. Inline code takes no other format.
  const MonoProseRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.strike = false,
    this.code = false,
    this.locale,
  });

  /// The characters.
  final String text;

  /// The weight of an important part.
  final bool bold;

  /// The slanted letters. A language with no italic form, for example Arabic or Japanese, gets a heavier weight.
  final bool italic;

  /// The line through a text that is not correct now, for example an old price.
  final bool strike;

  /// The code font on a fill.
  final bool code;

  /// The language of this part, when it is not the language of the text around it.
  final Locale? locale;

  @override
  bool operator ==(Object other) =>
      other is MonoProseRun &&
      other.text == text &&
      other.bold == bold &&
      other.italic == italic &&
      other.strike == strike &&
      other.code == code &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(text, bold, italic, strike, code, locale);
}

/// An item of a list in a [MonoProseBlock].
@immutable
final class MonoProseItem {
  /// Makes an item with [runs]. [list] is its list of the second level.
  const MonoProseItem(this.runs, {this.list});

  /// The text.
  final List<MonoProseRun> runs;

  /// The list of the second level: `MonoProseBlock.bullets` or `MonoProseBlock.numbers`. A list has two levels or less.
  final MonoProseBlock? list;

  @override
  bool operator ==(Object other) => other is MonoProseItem && listEquals(other.runs, runs) && other.list == list;

  @override
  int get hashCode => Object.hash(Object.hashAll(runs), list);
}

/// A block of a text that the app writes: a paragraph, a list, a quote, or a code block.
@immutable
final class MonoProseBlock {
  /// A paragraph.
  const MonoProseBlock.paragraph(this.runs) : kind = ProseKind.paragraph, items = const [], start = 1;

  /// A quote.
  const MonoProseBlock.quote(this.runs) : kind = ProseKind.quote, items = const [], start = 1;

  /// A code block. Its lines do not wrap, and it scrolls when it is wider than the text.
  MonoProseBlock.code(String text)
    : kind = ProseKind.code,
      runs = [MonoProseRun(text, code: true)],
      items = const [],
      start = 1;

  /// A list with bullets.
  const MonoProseBlock.bullets(this.items) : kind = ProseKind.bullets, runs = const [], start = 1;

  /// A list with numbers from [start].
  const MonoProseBlock.numbers(this.items, {this.start = 1}) : kind = ProseKind.numbers, runs = const [];

  const MonoProseBlock._(this.kind, {this.runs = const [], this.items = const [], this.start = 1});

  /// The format of the block.
  @internal
  final ProseKind kind;

  /// The text of a paragraph, a quote, or a code block.
  final List<MonoProseRun> runs;

  /// The items of a list.
  final List<MonoProseItem> items;

  /// The first number of a list.
  final int start;

  /// All characters of the block. The first letter gives the direction.
  @internal
  Iterable<String> get texts sync* {
    for (final run in runs) {
      yield run.text;
    }
    for (final MonoProseItem(:runs, :list) in items) {
      yield* runs.map((run) => run.text);
      if (list != null) yield* list.texts;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is MonoProseBlock &&
      other.kind == kind &&
      other.start == start &&
      listEquals(other.runs, runs) &&
      listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(kind, start, Object.hashAll(runs), Object.hashAll(items));
}

/// Tells the developer about a list that the language does not have: a third level, and a different block in place of the list of
/// an item. The result is always true, for an assertion.
bool checkLevels(List<MonoProseBlock> blocks) {
  for (final item in blocks.expand((block) => block.items)) {
    final list = item.list;
    if (list == null) continue;
    if (!list.kind.isItem) {
      throw FlutterError(
        'The list of a MonoProseItem is a ${list.kind.name} block, and its text cannot show.\n'
        'Use MonoProseBlock.bullets or MonoProseBlock.numbers. For a different block, end the list before it.',
      );
    }
    if (list.items.any((inner) => inner.list != null)) {
      throw FlutterError(
        'A list of MonoProse.blocks has three levels. A list can have two levels.\n'
        'Put the items of the third level in the second level, or make a different list.',
      );
    }
  }
  return true;
}

/// The blocks of a text that the reader of Markdown found.
List<MonoProseBlock> blocksOf(List<ProseBlock> blocks) => [
  for (final ProseGroup(:kind, :start, :items) in ProseGroup.of(blocks))
    kind.isItem
        ? MonoProseBlock._(kind, start: start, items: [for (final item in items) _itemOf(item)])
        : MonoProseBlock._(kind, runs: _runsOf(items.single.block)),
];

MonoProseItem _itemOf(ProseItem item) {
  final list = item.items;
  return MonoProseItem(
    _runsOf(item.block),
    list: list.isEmpty
        ? null
        : MonoProseBlock._(
            list.first.kind,
            start: list.first.start ?? 1,
            items: [for (final block in list) MonoProseItem(_runsOf(block))],
          ),
  );
}

List<MonoProseRun> _runsOf(ProseBlock block) => [
  for (final ProseRun(:text, :marks) in block.runs)
    MonoProseRun(
      text,
      bold: marks & ProseMarks.bold != 0,
      italic: marks & ProseMarks.italic != 0,
      strike: marks & ProseMarks.strike != 0,
      code: marks & ProseMarks.code != 0,
    ),
];
