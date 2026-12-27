import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_model.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_read.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_write.dart';

/// The parts of a text that a reader of Markdown can read in a wrong way.
const _parts = [
  ...['a', 'b', 'Z', '1', ' ', '  ', '*', '**', '***', '_', '__', '~', '~~', '`', '``', '```', r'\', '<', '<b>', '>'],
  ...['&', '&amp;', '&#97;', '[', ']', '[a](b)', '![', '#', '# ', '- ', '-', '---', '+ ', '1. ', '2) ', '=', '|'],
  ...['|-|', ':-', '"', "'", '.', ',', 'http://x.y', 'snake_case', '\u201c', '\u201d', '\u4e2d', '\u{1f600}'],
  ...['\u00e9', 'e\u0301', '\u00a0', '\t', '\u0645'],
];

/// A text with difficult parts and with formats that start and end at each place, also in a word.
List<ProseBlock> difficult(int seed) {
  final random = Random(seed);
  T pick<T>(List<T> from) => from[random.nextInt(from.length)];
  String text(int parts) =>
      [for (var i = random.nextInt(parts); i >= 0; i--) random.nextDouble() < 0.06 ? '\n' : pick(_parts)].join();
  int marks() => random.nextDouble() < 0.15
      ? ProseMarks.code
      : ProseMarks.letters.fold(0, (sum, mark) => random.nextDouble() < 0.35 ? sum | mark : sum);
  List<ProseRun> runs() => [for (var i = random.nextInt(5); i > 0; i--) ProseRun(text(4), marks())];
  final blocks = <ProseBlock>[];
  void list(int level) {
    final kind = pick([ProseKind.bullets, ProseKind.numbers]);
    final start = kind == ProseKind.numbers && random.nextDouble() < 0.3 ? random.nextInt(20) : 1;
    for (var i = 0, count = random.nextInt(4) + 1; i < count; i++) {
      blocks.add(ProseBlock(kind, runs(), level: level, start: i == 0 ? start : null));
      if (level == 0 && random.nextDouble() < 0.4) list(1);
    }
  }

  for (var i = random.nextInt(4); i >= 0; i--) {
    final kind = random.nextDouble();
    if (kind < 0.4) {
      blocks.add(ProseBlock(ProseKind.paragraph, runs()));
    } else if (kind < 0.55) {
      blocks.add(ProseBlock(ProseKind.quote, runs()));
    } else if (kind < 0.7) {
      blocks.add(ProseBlock.plain(ProseKind.code, text(12)));
    } else {
      list(0);
    }
  }
  return blocks;
}

ProseBlock paragraph(List<ProseRun> runs) => ProseBlock(ProseKind.paragraph, runs);
const bold = ProseMarks.bold, italic = ProseMarks.italic, strike = ProseMarks.strike, code = ProseMarks.code;

void main() {
  test('rich-text-editor/markdown: the reader finds each of the eight formats', () {
    expect(parseProse('**a** *b* ~~c~~ `d` ***e*** f***g***'), [
      paragraph(const [
        ProseRun('a', bold),
        ProseRun(' '),
        ProseRun('b', italic),
        ProseRun(' '),
        ProseRun('c', strike),
        ProseRun(' '),
        ProseRun('d', code),
        ProseRun(' '),
        ProseRun('e', bold | italic),
        ProseRun(' f'),
        ProseRun('g', bold | italic),
      ]),
    ]);
    expect(parseProse('- a\n- b\n  - c\n\n3. d\n4. e\n\n> f\n\n```\ng\n  *h*\n```\none\ntwo\n\nthree\\\nfour'), [
      ProseBlock.plain(ProseKind.bullets, 'a', start: 1),
      ProseBlock.plain(ProseKind.bullets, 'b'),
      ProseBlock.plain(ProseKind.bullets, 'c', level: 1, start: 1),
      ProseBlock.plain(ProseKind.numbers, 'd', start: 3),
      ProseBlock.plain(ProseKind.numbers, 'e'),
      ProseBlock.plain(ProseKind.quote, 'f'),
      ProseBlock.plain(ProseKind.code, 'g\n  *h*'),
      ProseBlock.plain(ProseKind.paragraph, 'one two'),
      ProseBlock.plain(ProseKind.paragraph, 'three\nfour'),
    ]);
  });

  test('rich-text-editor/allowlist: HTML, a link, an image, a heading, a table, and a rule stay as text', () {
    const marks = [
      '<script>alert(1)</script>',
      '<img src="x" onerror="alert(1)">',
      '[a](javascript:alert(1))',
      '![a](https://example.com/a.png)',
      '<https://example.com>',
      '# Title',
      '---',
      '| a | b |',
    ];
    for (final mark in marks) {
      expect(parseProse(mark), [ProseBlock.plain(ProseKind.paragraph, mark)]);
    }
    expect(parseProse('&#60;b&#62; &#42;a&#42;'), [ProseBlock.plain(ProseKind.paragraph, '<b> *a*')]);
  });

  test('rich-text-editor/markdown: the writer uses the marks that people know, and other signs get a backslash', () {
    final text = [
      paragraph(const [ProseRun('Made of '), ProseRun('reed', bold), ProseRun(' in the '), ProseRun('north', italic)]),
      ProseBlock.plain(ProseKind.bullets, 'A strap', start: 1),
      ProseBlock.plain(ProseKind.numbers, 'Long', level: 1, start: 1),
      ProseBlock.plain(ProseKind.bullets, 'A box'),
      ProseBlock.plain(ProseKind.quote, 'One\nTwo'),
      ProseBlock.plain(ProseKind.code, 'SKU  1'),
    ];
    const markdown =
        'Made of **reed** in the *north*\n\n- A strap\n  1. Long\n- A box\n\n> One\\\n> Two\n\n```\nSKU  1\n```';
    expect(writeProse(text), markdown);
    expect(parseProse(markdown), text);
    String write(String text) => writeProse([ProseBlock.plain(ProseKind.paragraph, text)]);
    expect(write('2 * 3 * 4 and snake_case'), r'2 \* 3 \* 4 and snake_case');
    expect([write('- a'), write('1. b'), write('# c')], [r'\- a', r'1\. b', r'\# c']);
    expect(
      writeProse([
        paragraph(const [ProseRun('a'), ProseRun(' b ', bold), ProseRun('c')]),
      ]),
      'a **b** c',
    );
    final list = ProseBlock.plain(ProseKind.bullets, 'a', start: 1);
    expect(parseProse(writeProse([list, list])), [list, list]);
  });

  test('rich-text-editor/markdown: 2000 difficult texts are the same after they are saved and read', () {
    for (var seed = 1; seed <= 2000; seed++) {
      final text = difficult(seed);
      final markdown = writeProse(text);
      expect(parseProse(markdown), cleanBlocks(text), reason: '$seed\n$markdown');
      expect(cleanProse(markdown), markdown, reason: '$seed');
    }
  });

  test('rich-text-editor/markdown: a letter next to a mark can hide the mark, thus the writer gives its number', () {
    final text = [
      paragraph(const [ProseRun('\u201cNew\u201d', bold), ProseRun('and old')]),
    ];
    expect(writeProse(text), '**\u201cNew\u201d**&#97;nd old');
    expect(parseProse(writeProse(text)), text);
    final crossed = [
      paragraph(const [ProseRun('a', bold), ProseRun('b', bold | italic), ProseRun('c', italic)]),
    ];
    expect(parseProse(writeProse(crossed)), crossed);
  });

  test('rich-text-editor/allowlist: in the saved text, no renderer finds HTML, a link, or a heading', () {
    expect(
      cleanProse('# Title\n\n[a](https://b.c) <b>d</b> &amp; **e**'),
      '\\# Title\n\n\\[a](https\\://b.c) \\<b>d\\</b> & **e**',
    );
    expect(cleanProse('www.example.com and me@example.com'), r'www\.example.com and me\@example.com');
    expect(cleanProse('a\n===\n\n| a |\n| - |'), 'a\n\n\\===\n\n\\| a | | - |');
    expect(cleanProse('- a\n  - b\n    - c\n      - d'), '- a\n  - b\n  - c\n  - d');
    expect(cleanProse('__a__ _b_\r\n* c'), '**a** *b*\n\n- c');
    expect(cleanProse(''), '');
  });

  test('rich-text-editor/markdown: a very long text with difficult marks takes a short time', () {
    final watch = Stopwatch()..start();
    parseProse('${'*a_ ' * 20000}\n\n${'`' * 5000}a${'- ' * 2000}');
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('rich-text-editor/count: the characters that the reader sees, with no marks and no line breaks', () {
    expect(proseLength(parseProse('**a** b\\\nc\n\n- \u{1f1ec}\u{1f1ed} e\u0301')), 7);
    expect(proseLength(parseProse('')), 0);
  });
}
