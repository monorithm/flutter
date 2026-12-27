import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/document.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_model.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_model.dart';

/// A model with the caret at the end, or at a place or a range of the characters.
EditorModel model(String markdown, [int? from, int? to]) {
  final model = EditorModel(markdown);
  addTearDown(model.dispose);
  final start = from ?? model.value.document.length;
  return model..select(TextSelection(baseOffset: start, extentOffset: to ?? start));
}

extension on EditorModel {
  /// Types each character, as a keyboard does. The character U+000A is Enter.
  void type(String text) {
    for (final c in text.split('')) {
      if (c == '\n') {
        enter();
      } else {
        change(value.insert(c), kind: ChangeKind.typing);
        afterTyping();
      }
    }
  }

  void backspace() {
    final at = value.selection.extentOffset;
    final next = value.joinBackward();
    change(next == value && at > 0 ? value.replace(at - 1, at, const []) : next, kind: ChangeKind.deleting);
  }

  int get caret => value.selection.extentOffset;
}

String typed(String text) => (model('')..type(text)).markdown;

void main() {
  group('typed marks', () {
    test('rich-text-editor/typing: the marks of a text format make the format, and they go away', () {
      expect(typed('a **b** c'), 'a **b** c');
      expect(typed('a __b__ c'), 'a **b** c');
      expect(typed('*a* b'), '*a* b');
      expect(typed('_a_ b'), '*a* b');
      expect(typed('~~a~~ b'), '~~a~~ b');
      expect(typed('`a` b'), '`a` b');
      expect(typed('***a*** b'), '***a*** b');
      expect(typed('**a *b* c** d'), '**a *b* c** d');
    });

    test('rich-text-editor/typing: a mark next to a space, in a word, or with no text stays as text', () {
      expect(typed('2 * 3 * 4'), r'2 \* 3 \* 4');
      expect(typed('snake_case_name'), 'snake_case_name');
      expect(typed('**** ~~~~'), r'\*\*\*\* \~\~\~\~');
      expect(typed('a** b**'), r'a\*\* b\*\*');
    });

    test('rich-text-editor/typing: the marks at the start of a line make a block', () {
      expect(typed('- a\nb'), '- a\n- b');
      expect(typed('* a'), '- a');
      expect(typed('1. a\nb'), '1. a\n2. b');
      expect(typed('3. a\nb'), '3. a\n4. b');
      expect(typed('> a'), '> a');
      expect(typed('```\na'), '```\na\n```');
      expect(typed('```dart\na'), '```\na\n```');
      expect(typed('2026. a'), r'2026\. a');
      expect(typed('a - b'), 'a - b');
    });

    test(
      'rich-text-editor/typing: the text after a typed format has no format, also when the same caret comes late',
      () {
        final text = model('')..type('**bold**');
        text.select(TextSelection.collapsed(offset: text.caret));
        text.type('x');
        expect(text.markdown, '**bold**x');
        expect(text.value.document.blocks.first.runs, const [ProseRun('bold', ProseMarks.bold), ProseRun('x')]);
      },
    );
  });

  group('formats', () {
    test('rich-text-editor/formats: each format goes on the selection and off again', () {
      const markdown = {
        EditorFormat.bold: '**one**',
        EditorFormat.italic: '*one*',
        EditorFormat.strike: '~~one~~',
        EditorFormat.code: '`one`',
        EditorFormat.bullets: '- one',
        EditorFormat.numbers: '1. one',
        EditorFormat.quote: '> one',
        EditorFormat.codeBlock: '```\none\n```',
      };
      expect(markdown.keys, EditorFormat.values);
      for (final MapEntry(key: format, value: text) in markdown.entries) {
        final one = model('one', 0, 3);
        expect(one.toggle(format), isTrue);
        expect(one.markdown, text);
        expect(one.formats.on, {format});
        expect(one.toggle(format), isFalse);
        expect(one.markdown, 'one');
      }
    });

    test('rich-text-editor/formats: with no selected text, the next letters get the format', () {
      final text = model('')
        ..type('a ')
        ..toggle(EditorFormat.bold);
      expect(text.formats.on, {EditorFormat.bold});
      text.type('b');
      text.toggle(EditorFormat.bold);
      text.type(' c');
      expect(text.markdown, 'a **b** c');
    });

    test('rich-text-editor/inline-code: it removes the other text formats, and they are not available in it', () {
      final text = model('***~~one~~***', 0, 3)..toggle(EditorFormat.code);
      expect(text.markdown, '`one`');
      expect(text.formats.blocked, {EditorFormat.bold, EditorFormat.italic, EditorFormat.strike});
      expect(text.toggle(EditorFormat.bold), isNull);
      expect(text.markdown, '`one`');
      final part = model('a `b` c', 0, 5)..toggle(EditorFormat.bold);
      expect(part.markdown, '**a** `b` **c**');
      expect(part.formats.on, {EditorFormat.bold}, reason: 'The code does not count');
    });

    test('rich-text-editor/toolbar-state: a format is on when the full selection has it', () {
      final text = model('**a** b\n\n- c', 0, 1);
      expect(text.formats.on, {EditorFormat.bold});
      text.select(const TextSelection(baseOffset: 0, extentOffset: 3));
      expect(text.formats.on, isEmpty);
      text.select(const TextSelection(baseOffset: 2, extentOffset: 5));
      expect(text.formats.on, isEmpty, reason: 'A paragraph and an item');
      text.select(const TextSelection.collapsed(offset: 5));
      expect(text.formats.on, {EditorFormat.bullets});
    });

    test('rich-text-editor/formats: a format of a block changes each selected block, and a list changes as one', () {
      expect((model('a\n\nb\n\nc', 0, 3)..toggle(EditorFormat.bullets)).markdown, '- a\n- b\n\nc');
      expect((model('- a\n- b\n- c', 2)..toggle(EditorFormat.numbers)).markdown, '1. a\n2. b\n3. c');
      expect((model('- a\n  - b\n  - c\n- d', 2)..toggle(EditorFormat.numbers)).markdown, '- a\n  1. b\n  2. c\n- d');
      expect((model('- a\n- b\n- c', 2)..toggle(EditorFormat.bullets)).markdown, '- a\n\nb\n\n- c');
      expect((model('- a\n\nb\n\n- c', 2)..toggle(EditorFormat.bullets)).markdown, '- a\n- b\n- c');
      expect((model('- a', 0)..toggle(EditorFormat.quote)).markdown, '> a');
    });

    test('rich-text-editor/code-block: more than one block becomes one, and each of its lines becomes an item', () {
      final text = model('**a**\n\n- b\n\nc', 0, 5)..toggle(EditorFormat.codeBlock);
      expect(text.markdown, '```\na\nb\nc\n```');
      expect(text.formats.blocked, EditorFormat.letters.toSet());
      expect(text.toggle(EditorFormat.bold), isNull);
      text.toggle(EditorFormat.bullets);
      expect(text.markdown, '- a\n- b\n- c');
    });

    test('rich-text-editor/code-block: marks stay as text, and Enter after two empty lines goes out', () {
      final text = model('')..type('```\n**a**\n  - b\nc');
      expect(text.markdown, '```\n**a**\n  - b\n  c\n```', reason: 'A new line has the spaces of the line before it');
      text.type('\n\n\nd');
      expect(text.markdown, '```\n**a**\n  - b\n  c\n```\n\nd');
    });
  });

  group('lists', () {
    test('rich-text-editor/list-levels: Tab and typed marks make the second level, and there is no third level', () {
      final text = model('- a\n- b')..change(model('- a\n- b').value.moveItems(back: false));
      expect(text.markdown, '- a\n  - b');
      text.change(text.value.moveItems(back: false));
      expect(text.markdown, '- a\n  - b');
      text.change(text.value.moveItems(back: true));
      expect(text.markdown, '- a\n- b');
      expect(typed('- a\n- b'), '- a\n  - b');
      expect(typed('- a\n1. b\nc'), '- a\n  1. b\n  2. c');
      expect(typed('- a\n- b\n- c'), '- a\n  - b\n  - \\- c', reason: 'No third level');
      final first = model('- a', 0);
      expect(first.value.moveItems(back: false).document, first.value.document, reason: 'No item before it');
    });

    test('rich-text-editor/list-levels: Enter in an empty item goes one level back, then out of the list', () {
      final text = model('- a\n  - b')..type('\n\n');
      expect(text.value.document.blocks.last.level, 0);
      text.type('\nc');
      expect(text.markdown, '- a\n  - b\n\nc');
    });

    test(
      'rich-text-editor/list-levels: Backspace at the start of an item goes one level back, then out of the list',
      () {
        final text = model('- a\n  - b', 2)..backspace();
        expect(text.markdown, '- a\n- b');
        text.backspace();
        expect(text.markdown, '- a\n\nb');
        text.backspace();
        expect(text.markdown, '- ab');
      },
    );
  });

  group('keys', () {
    test('Enter in the middle of a block, and Backspace, bring the same text back', () {
      final text = model('**one** two', 3)..type('\n');
      expect(text.markdown, '**one**\n\ntwo');
      expect(text.caret, 4);
      text.backspace();
      expect(text.markdown, '**one** two');
    });

    test('Backspace after an empty paragraph keeps the format of the next block', () {
      final text = model('a')..type('\n');
      text.change(
        text.value.insertBlocks([ProseBlock.plain(ProseKind.quote, 'q'), ProseBlock.plain(ProseKind.code, 'c')]),
      );
      expect(text.markdown, 'a\n\n> q\n\n```\nc\n```');
      text
        ..select(const TextSelection.collapsed(offset: 2))
        ..backspace()
        ..type('\n');
      expect(text.markdown, 'a\n\nq\n\n```\nc\n```', reason: 'First the format goes away');
    });

    test('a new line in a block stays in the block', () {
      final text = model('> a')..enter(soft: true);
      text.type('b');
      expect(text.markdown, '> a\\\n> b');
    });
  });

  group('history', () {
    test('rich-text-editor/history: undo and redo keep the last 50 changes', () {
      final text = model('');
      for (var i = 0; i < 60; i++) {
        text.change(text.value.insert('x'));
      }
      for (var i = 0; i < 60; i++) {
        text.undo();
      }
      expect(text.markdown, 'x' * 10);
      expect((text.canUndo, text.canRedo), (false, true));
      for (var i = 0; i < 60; i++) {
        text.redo();
      }
      expect(text.markdown, 'x' * 60);
    });

    test('rich-text-editor/history: a typed format is one change, and one undo brings back the marks', () {
      final text = model('')..type('a **b**');
      text.undo();
      expect(text.value.document.text, 'a **b**');
      text.redo();
      expect(text.markdown, 'a **b**');
      final list = model('')..type('- ');
      expect(list.formats.on, {EditorFormat.bullets});
      list.undo();
      expect(list.value.document.text, '- ');
      expect(list.formats.on, isEmpty);
    });

    test('rich-text-editor/history: letters with a short time between them are one change', () {
      final text = model('')..type('one');
      text.undo();
      expect(text.markdown, '');
    });

    test('rich-text-editor/history: a new text of the app removes the history, and its own text does not', () {
      final text = model('a')..type('b');
      text.show('ab');
      expect(text.canUndo, isTrue);
      text
        ..type('c')
        ..type('d')
        ..show('abc');
      expect(text.markdown, 'abcd', reason: 'The app gave the text back late');
      text.show('new');
      expect((text.markdown, text.canUndo), ('new', false));
    });
  });

  group('paste', () {
    List<ProseBlock> plain(List<String> texts) => [
      for (final text in texts) ProseBlock.plain(ProseKind.paragraph, text),
    ];

    test('rich-text-editor/paste: a word goes into the block, and blocks divide it', () {
      final text = model('ad', 1);
      expect(EditorModelText(text.value.insertBlocks(plain(['x']))).text, 'axd');
      final next = text.value.insertBlocks([
        ...plain(['b']),
        ProseBlock.plain(ProseKind.quote, 'c'),
      ]);
      expect(next.document.blocks, [
        ...plain(['ab']),
        ProseBlock.plain(ProseKind.quote, 'cd'),
      ]);
      expect(next.selection.extentOffset, 4);
    });

    test('rich-text-editor/paste: blocks replace an empty paragraph, and a list joins the list at the caret', () {
      final list = [ProseBlock.plain(ProseKind.bullets, 'x', start: 1), ProseBlock.plain(ProseKind.bullets, 'y')];
      expect(model('').value.insertBlocks(list).document.blocks, list);
      final text = model('- a')..type('\n');
      text.change(text.value.insertBlocks(list));
      expect(text.markdown, '- a\n- x\n- y');
      expect(text.caret, text.value.document.length);
    });

    test('rich-text-editor/code-block: a code block takes the text with no formats', () {
      final text = model('```\na\n```');
      text.change(
        text.value.insertBlocks([
          ProseBlock(ProseKind.paragraph, const [ProseRun('b', ProseMarks.bold)]),
        ]),
      );
      expect(text.markdown, '```\nab\n```');
    });

    test('rich-text-editor/paste: a copy of blocks and a paste give the same text', () {
      const markdown = '**a** b\n\n- c\n  1. *d*\n- e\n\n> f\n\n```\ng\nh\n```';
      final text = model(markdown);
      final copy = text.value.document.fragment(0, text.value.document.length);
      final other = model('');
      other.change(other.value.insertBlocks(copy));
      expect(other.markdown, markdown);
    });
  });

  test('rich-text-editor/allowlist: 200 texts with random changes stay correct, and undo brings each one back', () {
    for (var seed = 0; seed < 200; seed++) {
      final random = Random(seed);
      final text = model('**a** b\n\n- c\n  - d\n- e\n\n1. x\n\n> f *g*\n\n```\nh\ni\n```\n\nj');
      final before = <(String, int)>[];
      for (var step = 0; step < 40; step++) {
        final length = text.value.document.length;
        final from = random.nextInt(length + 1);
        final to = random.nextBool() ? from : random.nextInt(length + 1);
        text.select(TextSelection(baseOffset: from, extentOffset: to));
        final written = text.markdown;
        final value = text.value;
        switch (random.nextInt(8)) {
          case 0:
            text.change(value.insert(['x', '*', ' ', 'yz'][random.nextInt(4)]));
          case 1:
            text.enter();
          case 2:
            text.change(value.deleteSelection());
          case 3 || 4:
            text.toggle(EditorFormat.values[random.nextInt(8)]);
          case 5:
            text.change(value.moveItems(back: random.nextBool()));
          case 6:
            text.change(value.joinBackward());
          case 7:
            text.change(value.insertBlocks(value.document.fragment(0, random.nextInt(length + 1))));
        }
        final document = text.value.document;
        final reason = '$seed, $step';
        expect(document.text.length, document.blocks.fold(-1, (sum, block) => sum + block.text.length + 1));
        expect(ProseDocument(document.blocks).blocks, document.blocks, reason: reason);
        expect(text.value.selection.end, lessThanOrEqualTo(document.length), reason: reason);
        for (final block in document.blocks) {
          for (var i = 0; i < block.runs.length; i++) {
            expect(block.runs[i].text, isNotEmpty, reason: reason);
            expect(ProseMarks.clean(block.runs[i].marks), block.runs[i].marks, reason: reason);
            if (i > 0) expect(block.runs[i].marks, isNot(block.runs[i - 1].marks), reason: reason);
          }
        }
        before.add((written, document.length));
      }
      while (text.canUndo) {
        text.undo();
      }
      expect(before.first.$1, text.markdown, reason: '$seed');
    }
  });
}

/// The characters of a value.
extension type EditorModelText(EditorValue value) {
  String get text => value.document.text;
}
