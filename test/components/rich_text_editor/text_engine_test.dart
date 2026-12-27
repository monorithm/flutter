import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/clipboard.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/document.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_model.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';

import '../../common/common_tests.dart';
import 'typing.dart';

const phone = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
const computer = TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux});

void main() {
  late EditorModel model;
  late FocusNode focus;

  Future<void> open(
    WidgetTester tester,
    String markdown, {
    bool readOnly = false,
    double height = 480,
    MonoRichTextClipboard? clipboard,
  }) async {
    model = EditorModel(markdown);
    focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    await tester.pumpMono(
      SizedBox(
        width: 300,
        child: EditorText(
          model: model,
          focusNode: focus,
          label: 'Text',
          readOnly: readOnly,
          clipboard: clipboard,
          maxHeight: height,
          padding: const EdgeInsets.all(16),
          placeholder: 'Write',
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
  }

  Future<void> caret(WidgetTester tester, int at, [int? to]) async {
    model.select(TextSelection(baseOffset: at, extentOffset: to ?? at));
    await tester.pump();
  }

  Offset place(WidgetTester tester, int at) =>
      tester.prose.localToGlobal(tester.prose.caretAt(TextPosition(offset: at)).center);

  group('the input method', () {
    testWidgets('gets the text, and gives each letter to the text', (tester) async {
      await open(tester, 'Ab');
      expect(tester.remote.text, 'Ab');
      expect(tester.remote.selection, const TextSelection.collapsed(offset: 2));
      await tester.type('c d');
      expect(model.markdown, 'Abc d');
      expect(tester.remote.text, 'Abc d');
      await tester.erase(2);
      expect(model.markdown, 'Abc');
    }, variant: phone);

    testWidgets('rich-text-editor/typing: typed marks become a format, and the next text does not have it', (
      tester,
    ) async {
      await open(tester, '');
      await tester.type('a **b** c _d_ ~~e~~ `f` g');
      expect(model.markdown, 'a **b** c *d* ~~e~~ `f` g');
      expect(tester.remote.text, 'a b c d e f g');
      await tester.type('\n- h\ni\n\n1. j\n\n> k');
      expect(model.markdown, 'a **b** c *d* ~~e~~ `f` g\n\n- h\n- i\n\n1. j\n\n> k');
    }, variant: phone);

    testWidgets('rich-text-editor/typing: on a slow device, a late change does not bring the marks back', (
      tester,
    ) async {
      await open(tester, '');
      await tester.type('**bold*');
      final before = tester.remote;
      await tester.send(7, 7, '*');
      expect(model.markdown, '**bold**');
      final typed = TextEditingValue(text: '${before.text}*', selection: const TextSelection.collapsed(offset: 8));
      // The input method tells its old caret, and then its next letter, before it gets the new text.
      await tester.send(8, 8, '', old: typed);
      await tester.send(8, 8, ' ', old: typed);
      await tester.send(9, 9, 'x', old: typed.copyWith(text: '${typed.text} '));
      expect(model.markdown, '**bold** x');
      expect(tester.remote.text, 'bold x');
      await tester.type('y');
      expect(model.markdown, '**bold** xy');
    }, variant: phone);

    testWidgets('rich-text-editor/typing: two changes in one message, and the first one completes a mark', (
      tester,
    ) async {
      await open(tester, 'tail of the text');
      await caret(tester, 0);
      await tester.type('**a*');
      await tester.sendAll([
        (from: 4, to: 4, text: '*', composing: TextRange.empty),
        (from: 5, to: 5, text: ' ', composing: TextRange.empty),
      ]);
      expect(model.markdown, '**a** tail of the text');
      expect(tester.remote.text, 'a tail of the text');
      expect(tester.remote.selection, const TextSelection.collapsed(offset: 2));
    }, variant: phone);

    testWidgets('rich-text-editor/typing: letters and a deletion in one message with the mark of a block', (
      tester,
    ) async {
      await open(tester, 'tail');
      await caret(tester, 0);
      await tester.type('>');
      await tester.sendAll([
        (from: 1, to: 1, text: ' ', composing: TextRange.empty),
        (from: 2, to: 2, text: 'b', composing: TextRange.empty),
        (from: 2, to: 3, text: '', composing: TextRange.empty),
        (from: 2, to: 2, text: 'c', composing: TextRange.empty),
      ]);
      expect(model.markdown, '> ctail');
      expect(tester.remote.text, '\nctail');
      expect(tester.remote.selection, const TextSelection.collapsed(offset: 2));
    }, variant: phone);

    testWidgets('rich-text-editor/typing: Enter in an empty item and a letter in one message', (tester) async {
      await open(tester, 'x\n\n- a\n\ntail');
      await caret(tester, 3);
      await tester.type('\n');
      expect(tester.remote.text, 'x\na\n\ntail');
      await tester.sendAll([
        (from: 4, to: 4, text: '\n', composing: TextRange.empty),
        (from: 5, to: 5, text: 'b', composing: TextRange.empty),
      ]);
      expect(model.markdown, 'x\n\n- a\n\nb\n\ntail');
      expect(tester.remote.text, 'x\na\nb\ntail');
    }, variant: phone);

    testWidgets(
      'rich-text-editor/paste: a text in one insertion, as the Paste of the system gives it, keeps its marks',
      (tester) async {
        await open(tester, '');
        await tester.send(0, 0, 'see **x**');
        expect(tester.remote.text, 'see **x**');
        expect(model.markdown, r'see \*\*x\*\*');
        // The same for a text of before, and for a part of a word that the keyboard replaces.
        await tester.send(0, 0, '~~y~~', old: const TextEditingValue(text: 'see'));
        expect(tester.remote.text, 'see **x**~~y~~');
        await tester.send(0, 3, 'seen __z__');
        expect(tester.remote.text, 'seen __z__ **x**~~y~~');
        expect(model.formats.on, isEmpty);
        // A typed character still completes a mark.
        await caret(tester, tester.remote.text.length);
        await tester.type(' *a*');
        expect(model.markdown, endsWith(' *a*'));
      },
      variant: phone,
    );

    testWidgets('rich-text-editor/typing: a word of the keyboard does not get the formats of an old copy', (
      tester,
    ) async {
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
        return call.method == 'Clipboard.getData' ? {'text': clipboard} : null;
      });
      await open(tester, '**Cotton** and:');
      await caret(tester, 0, 6);
      await tester.editor.copy();
      await caret(tester, 11);
      // The user swipes the word on the keyboard, also after a copy in a different app.
      await tester.send(11, 11, 'Cotton');
      expect(model.markdown, '**Cotton** and:Cotton');
      clipboard = 'other';
      await tester.send(17, 17, ' Cotton');
      expect(model.markdown, '**Cotton** and:Cotton Cotton');

      // Also two words, for example from a suggestion or from dictation.
      await open(tester, '**red wool** and:');
      await caret(tester, 0, 8);
      await tester.editor.copy();
      await caret(tester, 13);
      await tester.send(13, 13, 'red wool');
      expect(model.markdown, '**red wool** and:red wool');

      // More than one line of the same copy comes from the clipboard of the keyboard.
      await open(tester, '- a\n- **b**\n\nc');
      await caret(tester, 0, 3);
      await tester.editor.copy();
      await caret(tester, 5);
      await tester.send(6, 6, 'a\nb');
      expect(model.markdown, '- a\n- **b**\n\nc\n\n- a\n- **b**');
    }, variant: phone);

    testWidgets('a word that is not complete keeps its line, and its formats stay', (tester) async {
      await open(tester, 'a **bcd** e');
      await caret(tester, 5);
      // The keyboard replaces the full word for each letter.
      await tester.send(2, 5, 'bcdx', composing: const TextRange(start: 2, end: 6));
      expect(model.markdown, 'a **bcdx** e');
      expect(tester.editor.composing, const TextRange(start: 2, end: 6));
      await tester.send(2, 6, 'bcy', composing: const TextRange(start: 2, end: 5));
      expect(model.markdown, 'a **bcy** e');
      await tester.send(5, 5, '', composing: TextRange.empty);
      expect(tester.editor.composing.isValid, isFalse);
      model.undo();
      await tester.pump();
      expect(model.markdown, 'a **bcd** e');
      expect(tester.remote.text, 'a bcd e');
    }, variant: phone);

    testWidgets('a mark that the user types in a word that is not complete waits for the end of the word', (
      tester,
    ) async {
      await open(tester, '');
      await tester.type('**a*');
      await tester.send(4, 4, '*', composing: const TextRange(start: 0, end: 5));
      expect(model.markdown, r'\*\*a\*\*');
      await tester.send(5, 5, '', composing: TextRange.empty);
      expect(model.markdown, '**a**');
      expect(tester.remote.text, 'a');
    }, variant: phone);

    testWidgets('rich-text-editor/typing: a mark that closes in a word that the keyboard composes, then a space', (
      tester,
    ) async {
      const word = TextRange(start: 0, end: 5);
      await open(tester, '');
      await tester.type('**a*');
      await tester.send(4, 4, '*', composing: word);
      await tester.send(5, 5, ' ');
      expect(model.markdown, '**a**');
      expect(model.value.document.text, 'a ');
      expect(tester.remote.text, 'a ');
      await tester.type('b');
      expect(model.markdown, '**a** b');

      // A sign ends the word, and the keyboard gives the full word again with the sign.
      await open(tester, '');
      await tester.type('**a*');
      await tester.send(4, 4, '*', composing: word);
      await tester.send(0, 5, '**a**.');
      expect(model.markdown, '**a**.');
      // One undo brings back the marks.
      model
        ..undo()
        ..undo();
      expect(model.value.document.text, '**a**');

      // The next word that is not complete.
      await open(tester, '');
      await tester.type('*a');
      await tester.send(2, 2, '*', composing: const TextRange(start: 0, end: 3));
      await tester.send(3, 3, ' b', composing: const TextRange(start: 4, end: 5));
      expect(model.markdown, '*a* b');

      // A word with no mark at its end stays, and the space starts a list as before.
      await open(tester, '');
      await tester.send(0, 0, '-', composing: const TextRange(start: 0, end: 1));
      await tester.send(1, 1, ' ');
      await tester.type('b');
      expect(model.markdown, '- b');
    }, variant: phone);

    testWidgets('Backspace at the start of a block removes the format, then joins the block', (tester) async {
      await open(tester, 'a\n\n- b');
      await caret(tester, 2);
      await tester.erase();
      expect(model.markdown, 'a\n\nb');
      await tester.erase();
      expect(model.markdown, 'ab');
      expect(model.value.selection.extentOffset, 1);
      expect(tester.remote.text, 'ab');
    }, variant: phone);

    testWidgets('Backspace at the start of the text removes the format on a phone', (tester) async {
      await open(tester, '- b');
      expect(tester.remote.text, '\nb');
      await caret(tester, 0);
      expect(tester.remote.selection.extentOffset, 1);
      await tester.erase();
      expect(model.markdown, 'b');
      expect(tester.remote, const TextEditingValue(text: 'b', selection: TextSelection.collapsed(offset: 0)));
      await tester.type('c');
      expect(model.markdown, 'cb');
    }, variant: phone);

    testWidgets('a deletion of all the text before the caret removes the text and the format', (tester) async {
      await open(tester, '- one two');
      // The keyboard sees a line break before the text, and it removes everything before the caret.
      await tester.send(0, tester.remote.text.length, '');
      expect((model.markdown, tester.remote.text), ('', ''));
      model.undo();
      expect(model.markdown, '- one two', reason: 'one step');

      await open(tester, '> one two\n\n- three four');
      await caret(tester, 14);
      await tester.send(0, 15, '');
      expect(model.markdown, 'four');
      expect(model.value.selection, const TextSelection.collapsed(offset: 0));
      expect(tester.remote.text, 'four');

      await open(tester, '- one two');
      await tester.send(0, tester.remote.text.length, 'three');
      expect(model.markdown, '- three');
    }, variant: phone);

    testWidgets('rich-text-editor/allowlist: a text of the input method with more lines has no format', (tester) async {
      await open(tester, '');
      await tester.send(0, 0, '**a**\n\nb');
      expect(model.markdown, '\\*\\*a\\*\\*\n\nb');
    }, variant: phone);

    testWidgets('rich-text-editor/code-block: a code has no help for words, and Enter goes out after two empty lines', (
      tester,
    ) async {
      await open(tester, '');
      expect(tester.testTextInput.setClientArgs!['autocorrect'], isTrue);
      await tester.type('```\n**a**\n');
      expect(model.markdown, '```\n**a**\n\n```');
      final config = tester.testTextInput.log.lastWhere((call) => call.method == 'TextInput.updateConfig');
      expect((config.arguments as Map)['autocorrect'], isFalse);
      await tester.type('\n\nb');
      expect(model.markdown, '```\n**a**\n```\n\nb');
    }, variant: phone);

    testWidgets('the end of the focus ends the connection', (tester) async {
      await open(tester, 'a');
      expect(tester.testTextInput.isVisible, isTrue);
      focus.unfocus();
      await tester.pump();
      expect(tester.editor.isConnected, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('rich-text-editor/read-only: the text has a selection and no input', (tester) async {
      await open(tester, 'a', readOnly: true);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      tester.editor.selectAll();
      await tester.pump();
      expect(model.value.selection, const TextSelection(baseOffset: 0, extentOffset: 1));
      await tester.editor.cut();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(model.markdown, 'a');
    });
  });

  group('the keys', () {
    Future<void> press(
      WidgetTester tester,
      LogicalKeyboardKey key, {
      bool shift = false,
      bool control = false,
      bool alt = false,
    }) async {
      if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    TextSelection at(int base, [int? extent]) => TextSelection(baseOffset: base, extentOffset: extent ?? base);

    testWidgets('move and extend the selection by characters, words, lines, and the full text', (tester) async {
      await open(tester, 'one two\n\n- three\n- four');
      final family = model.value;
      expect(family.document.text, 'one two\nthree\nfour');
      await caret(tester, 0);
      final moves = [
        (LogicalKeyboardKey.arrowRight, false, false, at(1)),
        (LogicalKeyboardKey.arrowRight, true, false, at(1, 2)),
        (LogicalKeyboardKey.arrowRight, false, false, at(2)),
        (LogicalKeyboardKey.arrowRight, false, true, at(3)),
        (LogicalKeyboardKey.arrowRight, false, true, at(7)),
        (LogicalKeyboardKey.arrowRight, false, false, at(8)),
        (LogicalKeyboardKey.end, true, false, at(8, 13)),
        (LogicalKeyboardKey.arrowDown, false, false, at(18)),
        (LogicalKeyboardKey.home, false, false, at(14)),
        (LogicalKeyboardKey.arrowUp, false, false, at(8)),
        (LogicalKeyboardKey.arrowLeft, false, false, at(7)),
        (LogicalKeyboardKey.arrowLeft, true, true, at(7, 4)),
        (LogicalKeyboardKey.home, false, true, at(0)),
        (LogicalKeyboardKey.end, true, true, at(0, 18)),
        (LogicalKeyboardKey.arrowLeft, false, false, at(0)),
        (LogicalKeyboardKey.arrowUp, false, false, at(0)),
        (LogicalKeyboardKey.keyA, false, true, at(0, 18)),
      ];
      for (final (i, (key, shift, control, expected)) in moves.indexed) {
        await press(tester, key, shift: shift, control: control);
        final now = model.value.selection;
        expect(
          (now.baseOffset, now.extentOffset),
          (expected.baseOffset, expected.extentOffset),
          reason: '$i ${key.debugName}',
        );
      }
    }, variant: computer);

    testWidgets('delete characters, words, and lines, and join blocks', (tester) async {
      await open(tester, 'one two\n\n- three');
      await caret(tester, 8);
      await press(tester, LogicalKeyboardKey.backspace);
      expect(model.markdown, 'one two\n\nthree');
      await press(tester, LogicalKeyboardKey.backspace);
      expect(model.markdown, 'one twothree');
      await press(tester, LogicalKeyboardKey.backspace, control: true);
      expect(model.markdown, 'one three');
      await press(tester, LogicalKeyboardKey.delete);
      expect(model.markdown, 'one hree');
      await press(tester, LogicalKeyboardKey.delete, control: true);
      expect(model.markdown, 'one');
      expect(tester.remote.text, model.value.document.text);
    }, variant: computer);

    testWidgets('keep the place on the line for up and down', (tester) async {
      await open(tester, 'a long line here\n\nab\n\nanother long line');
      await caret(tester, 10);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(model.value.selection.extentOffset, 19);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(model.value.selection.extentOffset, inInclusiveRange(28, 32));
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(model.value.selection.extentOffset, 37);
    }, variant: computer);

    testWidgets('rich-text-editor/keys: each format has its shortcut', (tester) async {
      await open(tester, 'word');
      final keys = {
        '**word**': (LogicalKeyboardKey.keyB, false, false),
        '*word*': (LogicalKeyboardKey.keyI, false, false),
        '`word`': (LogicalKeyboardKey.keyE, false, false),
        '~~word~~': (LogicalKeyboardKey.keyS, true, false),
        '- word': (LogicalKeyboardKey.digit8, true, false),
        '1. word': (LogicalKeyboardKey.digit7, true, false),
        '> word': (LogicalKeyboardKey.keyB, true, false),
        '```\nword\n```': (LogicalKeyboardKey.keyC, false, true),
      };
      for (final MapEntry(key: markdown, value: (key, shift, alt)) in keys.entries) {
        tester.editor.selectAll();
        await press(tester, key, control: true, shift: shift, alt: alt);
        expect(model.markdown, markdown);
        await press(tester, key, control: true, shift: shift, alt: alt);
        expect(model.markdown, 'word');
      }
      // A plain letter with Alt or with no main key does nothing here.
      await press(tester, LogicalKeyboardKey.keyB, control: true, alt: true);
      expect(model.markdown, 'word');
    }, variant: computer);

    testWidgets('rich-text-editor/keys: the main key is Command on a device of Apple', (tester) async {
      await open(tester, 'word');
      tester.editor.selectAll();
      await press(tester, LogicalKeyboardKey.keyB, control: true);
      expect(model.markdown, 'word');
      tester.editor.selectAll();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(model.markdown, '**word**');
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.iOS}));

    testWidgets('rich-text-editor/keys: a shortcut operates while the keyboard composes a word', (tester) async {
      await open(tester, 'one:');
      await tester.send(4, 4, 'tw', composing: const TextRange(start: 4, end: 6));
      await press(tester, LogicalKeyboardKey.keyB, control: true);
      await tester.send(6, 6, 'o', composing: const TextRange(start: 4, end: 7));
      expect(model.markdown, 'one:tw**o**');
      await press(tester, LogicalKeyboardKey.digit8, control: true, shift: true);
      expect(model.markdown, '- one:tw**o**');
      expect(tester.remote.text, '\none:two');
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('rich-text-editor/keys: a plain key stays with the keyboard while it composes a word', (tester) async {
      await open(tester, '- a\n- b');
      await tester.send(3, 3, 'c', composing: const TextRange(start: 2, end: 4));
      expect(tester.editor.composing.isCollapsed, isFalse);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab, shift: true);
      expect(model.markdown, '- a\n- bc', reason: 'Tab selects a word of the keyboard');
    }, variant: computer);

    testWidgets('macOS gives its own names for the moves of the caret', (tester) async {
      await open(tester, 'one two');
      tester.editor.performSelector('moveWordLeft:');
      expect(model.value.selection.extentOffset, 4);
      tester.editor.performSelector('moveParagraphBackwardAndModifySelection:');
      expect((model.value.selection.baseOffset, model.value.selection.extentOffset), (4, 0));
      tester.editor.performSelector('deleteBackward:');
      expect(model.markdown, 'two');
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('rich-text-editor/list-levels: Tab moves an item down, and Shift and Tab move it up', (tester) async {
      await open(tester, '- a\n- b');
      await press(tester, LogicalKeyboardKey.tab);
      expect(model.markdown, '- a\n  - b');
      expect(focus.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.tab, shift: true);
      expect(model.markdown, '- a\n- b');
    });

    testWidgets('rich-text-editor/history: undo and redo have their keys', (tester) async {
      await open(tester, '');
      await tester.type('**b**');
      expect(model.markdown, '**b**');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(model.markdown, r'\*\*b\*\*');
      expect(tester.remote.text, '**b**');
      await press(tester, LogicalKeyboardKey.keyY, control: true);
      expect(model.markdown, '**b**');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      await press(tester, LogicalKeyboardKey.keyZ, control: true, shift: true);
      expect(model.markdown, '**b**');
    }, variant: computer);
  });

  group('the mouse', () {
    testWidgets('a press before the next frame puts the caret at the letter that the user sees', (tester) async {
      await open(tester, 'One two\n\nThree four');
      await tester.tapAt(place(tester, 3), kind: PointerDeviceKind.mouse);
      await tester.pump(kDoubleTapTimeout);
      for (final (from, to, text, press, caret) in [
        // A word comes before the place of the press, thus the place moves.
        (3, 3, ' and a half', 12, 23),
        // The place is before the change.
        (3, 14, '', 1, 1),
      ]) {
        final at = place(tester, press);
        await tester.send(from, to, text, pumps: false);
        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await tester.pump(kDoubleTapTimeout);
        expect(model.value.selection, TextSelection.collapsed(offset: caret), reason: text);
      }
    });

    test('the place of a letter after a change of the text', () {
      expect(movedOffset(5, 'one two', 'one and two'), 9);
      expect(movedOffset(2, 'one two', 'one and two'), 2);
      expect(movedOffset(6, 'one two', 'two'), 2);
      expect(movedOffset(1, 'one two', 'two'), 0);
      expect(movedOffset(3, 'one', 'one'), 3);
    });

    testWidgets('puts the caret, selects with a drag, a word, and a block', (tester) async {
      await open(tester, 'one two three\n\nfour five');
      await tester.tapAt(place(tester, 5), kind: PointerDeviceKind.mouse);
      await tester.pump(kDoubleTapTimeout);
      expect(model.value.selection, const TextSelection.collapsed(offset: 5));

      final drag = await tester.startGesture(place(tester, 2), kind: PointerDeviceKind.mouse);
      await drag.moveTo(place(tester, 9));
      await tester.pump();
      await drag.moveTo(place(tester, 18));
      await tester.pump();
      await drag.up();
      await tester.pump(kDoubleTapTimeout);
      expect((model.value.selection.baseOffset, model.value.selection.extentOffset), (2, 18));

      await tester.tapAt(place(tester, 5), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(place(tester, 5), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect((model.value.selection.start, model.value.selection.end), (4, 7));
      await tester.tapAt(place(tester, 5), kind: PointerDeviceKind.mouse);
      await tester.pump(kDoubleTapTimeout);
      expect((model.value.selection.start, model.value.selection.end), (0, 13));

      await tester.tapAt(place(tester, 1), kind: PointerDeviceKind.mouse);
      await tester.pump(kDoubleTapTimeout);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tapAt(place(tester, 16), kind: PointerDeviceKind.mouse);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(kDoubleTapTimeout);
      expect((model.value.selection.baseOffset, model.value.selection.extentOffset), (1, 16));
    }, variant: computer);

    testWidgets('scrolls at the edge during a drag', (tester) async {
      await open(tester, [for (var i = 0; i < 30; i++) 'line $i'].join('\n\n'), height: 200);
      await caret(tester, 0);
      tester.editor.reveal();
      await tester.pumpAndSettle();
      final box = tester.editor.visibleBox;
      final drag = await tester.startGesture(place(tester, 2), kind: PointerDeviceKind.mouse);
      await drag.moveTo(box.center);
      await drag.moveTo(box.bottomCenter + const Offset(0, 20));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final reached = model.value.selection.extentOffset;
      expect(reached, greaterThan(60));
      await drag.up();
      await tester.pumpAndSettle();
    }, variant: computer);
  });

  testWidgets('the clipboard gets the characters, and gives a plain text', (tester) async {
    String? clipboard = '**x**\n\ny';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return call.method == 'Clipboard.getData' ? {'text': clipboard} : null;
    });
    await open(tester, 'a **b**');
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      await tester.pump();
    }

    await key(LogicalKeyboardKey.keyV);
    expect(model.markdown, 'a **b**\\*\\*x\\*\\*\n\ny');
    await key(LogicalKeyboardKey.keyZ);
    await key(LogicalKeyboardKey.keyA);
    await key(LogicalKeyboardKey.keyX);
    expect((model.markdown, clipboard), ('', 'a b'));
    await key(LogicalKeyboardKey.keyV);
    expect(model.markdown, 'a **b**');
  }, variant: computer);

  group('a paste with no formats', () {
    String? clipboard;

    void mock(WidgetTester tester) =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
          return call.method == 'Clipboard.getData' ? {'text': clipboard} : null;
        });

    Future<void> press(WidgetTester tester, LogicalKeyboardKey main, LogicalKeyboardKey key) async {
      if (main != LogicalKeyboardKey.shiftLeft) await tester.sendKeyDownEvent(main);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      if (main != LogicalKeyboardKey.shiftLeft) await tester.sendKeyUpEvent(main);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('rich-text-editor/paste: Shift and Insert keeps the formats', (tester) async {
      mock(tester);
      await open(tester, '', clipboard: const _Html('<p>a <b>b</b></p>'));
      clipboard = 'a b';
      await press(tester, LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.insert);
      expect(model.markdown, 'a **b**');
    }, variant: computer);

    testWidgets('rich-text-editor/paste: Shift and V with the main key takes only the characters', (tester) async {
      mock(tester);
      final isApple = debugDefaultTargetPlatformOverride == TargetPlatform.macOS;
      final main = isApple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
      await open(tester, '', clipboard: const _Html('<p>a <b>b</b></p>'));
      clipboard = 'a b';
      await press(tester, main, LogicalKeyboardKey.keyV);
      expect(model.markdown, 'a b');

      // Also for a text of this app.
      await open(tester, '**abc**');
      tester.editor.selectAll();
      await tester.editor.cut();
      await press(tester, main, LogicalKeyboardKey.keyV);
      expect(model.markdown, 'abc');
      tester.editor.undo();
      await tester.editor.paste();
      expect(model.markdown, '**abc**');
    }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS}));

    testWidgets('rich-text-editor/paste rich-text-editor/code-block: a code keeps its spaces and its empty lines', (
      tester,
    ) async {
      mock(tester);
      await open(tester, '```\na\n```');
      clipboard = '  b\r\n\r\n\r\n    **c**\n';
      await tester.editor.paste();
      await tester.pump();
      expect(model.value.document.text, 'a  b\n\n\n    **c**\n');
      expect(model.value.isInCode, isTrue);
    }, variant: computer);
  });

  testWidgets('the space bar of an iPhone moves the caret', (tester) async {
    await open(tester, 'one two three');
    tester.editor.updateFloatingCursor(
      RawFloatingCursorPoint(state: FloatingCursorDragState.Start, offset: Offset.zero),
    );
    final width =
        tester.prose.caretAt(const TextPosition(offset: 13)).left -
        tester.prose.caretAt(const TextPosition(offset: 4)).left;
    tester.editor.updateFloatingCursor(
      RawFloatingCursorPoint(state: FloatingCursorDragState.Update, offset: Offset(-width, 0)),
    );
    await tester.pump();
    tester.editor.updateFloatingCursor(RawFloatingCursorPoint(state: FloatingCursorDragState.End));
    await tester.pump();
    expect(model.value.selection, const TextSelection.collapsed(offset: 4));
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('the end of the widget in the middle of a word and of a drag gives no error', (tester) async {
    await open(tester, 'one two');
    await tester.send(7, 7, 'x', composing: const TextRange(start: 4, end: 8));
    final drag = await tester.startGesture(place(tester, 1), kind: PointerDeviceKind.mouse);
    await drag.moveTo(place(tester, 5));
    await tester.pumpWidget(const SizedBox());
    await drag.up();
    await tester.pump(const Duration(seconds: 1));
  });
}

class _Html implements MonoRichTextClipboard {
  const _Html(this.html);

  final String html;

  @override
  Future<String?> readHtml() async => html;

  @override
  Future<void> write({required String text, required String html}) async {}
}
