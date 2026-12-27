import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/document.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/toolbar.dart';

import '../../common/common_tests.dart';
import 'typing.dart';

const _tablet = Around(size: Size(834, 1112), keyboard: 300);
const _phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

/// Sequences of changes that a keyboard, an app, and more than one finger make. They are not in one clause of the contract.
void main() {
  final text = find.byType(EditorText);
  Finder button(String name) => find.byWidgetPredicate((widget) => widget is EditorButton && widget.name == name);

  /// Shows an editor on a tablet with the focus in its text.
  Future<void> open(WidgetTester tester, String markdown) async {
    await tester.pumpMono(
      MonoRichTextEditor(label: 'Text', initialValue: markdown),
      around: _tablet,
    );
    tester.editor.focusText();
    await tester.pumpAndSettle();
  }

  group('the keyboard:', () {
    testWidgets('it has the text of the editor after 800 different changes', (tester) async {
      await open(tester, '');
      final random = math.Random(7);
      const parts = ['a', ' ', '*', '**', '`', '\n', '- ', '> ', '1. ', '~~', '_', 'word', '\u05d0', '```', '\n\n'];
      for (var i = 0; i < 800; i++) {
        final now = tester.remote.text;
        final at = random.nextInt(now.length + 1);
        final to = random.nextInt(3) == 0 ? math.min(now.length, at + random.nextInt(4)) : at;
        switch (random.nextInt(8)) {
          case 0 || 1 || 2 || 3:
            final caret = tester.remote.selection;
            await tester.send(caret.start, caret.end, parts[random.nextInt(parts.length)]);
          case 4:
            await tester.send(at, to, parts[random.nextInt(parts.length)]);
          case 5:
            if (to > at) await tester.send(at, to, '');
          case 6:
            await tester.erase();
          case 7:
            final model = tester.editor.model;
            if (random.nextBool()) model.undo();
            if (random.nextInt(4) == 0) model.toggle(EditorFormat.values[random.nextInt(8)]);
            await tester.pump();
        }
        expect(tester.takeException(), isNull, reason: '$i');
        final value = tester.editor.model.value;
        // The line break before a block with a format is only for the keyboard.
        final lead = tester.remote.text.length - value.document.text.length;
        expect(tester.remote.text.substring(lead), value.document.text, reason: '$i');
        expect(tester.remote.selection.extentOffset - lead, value.selection.extentOffset, reason: '$i');
      }
    }, variant: _phones);

    testWidgets('a format from the toolbar during a composition is for the next letters', (tester) async {
      await open(tester, 'one:');
      await tester.send(4, 4, 'tw', composing: const TextRange(start: 4, end: 6));
      await tester.tap(button('Bold'));
      await tester.pumpAndSettle();
      await tester.send(4, 6, 'two', composing: const TextRange(start: 4, end: 7));
      expect(tester.editor.model.markdown, 'one:tw**o**');
      expect(tester.testTextInput.isVisible, isTrue);
    }, variant: _phones);

    testWidgets('an Escape during a composition is for the input method, and not for a dialog around the editor', (
      tester,
    ) async {
      final keys = <LogicalKeyboardKey>[];
      await tester.pumpMono(
        Focus(
          canRequestFocus: false,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) keys.add(event.logicalKey);
            return KeyEventResult.ignored;
          },
          child: const MonoRichTextEditor(label: 'Text', initialValue: 'one'),
        ),
        around: _tablet,
      );
      tester.editor.focusText();
      await tester.pumpAndSettle();
      await tester.send(3, 3, 'x', composing: const TextRange(start: 0, end: 4));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      expect(keys, [LogicalKeyboardKey.f5]);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.linux}));

    testWidgets('undo during a composition gives the text of before', (tester) async {
      await open(tester, 'one');
      await tester.send(3, 3, 'x', composing: const TextRange(start: 0, end: 4));
      await tester.tap(button('Undo'));
      await tester.pumpAndSettle();
      expect(tester.remote.text, 'one');
      expect(tester.remote.composing.isValid, isFalse);
    }, variant: _phones);

    testWidgets('a value of the app during a composition: the next letters go to its end', (tester) async {
      await open(tester, 'one');
      await tester.send(3, 3, 'x', composing: const TextRange(start: 0, end: 4));
      final before = tester.remote;
      tester.editor.model.load('new text');
      await tester.pump();
      await tester.send(4, 4, 'y', composing: const TextRange(start: 0, end: 5), old: before);
      expect(tester.editor.model.markdown, 'new texty');
      expect(tester.remote.text, 'new texty');
    }, variant: _phones);

    testWidgets('dictation changes its text many times, and undo removes it in one step', (tester) async {
      await open(tester, '- item:');
      final from = tester.remote.text.length;
      var length = 0;
      for (final part in ['this', 'this is', 'this is a', 'This is a long text', 'This is a long text.']) {
        await tester.send(
          from,
          from + length,
          part,
          composing: TextRange(start: from, end: from + part.length),
        );
        length = part.length;
      }
      await tester.send(from + length, from + length, '');
      expect(tester.editor.model.markdown, '- item:This is a long text.');
      tester.editor.model.undo();
      expect(tester.editor.model.markdown, '- item:');
    }, variant: _phones);

    testWidgets('a correction replaces a word that has a format in one part', (tester) async {
      await open(tester, 'a t**eh** b');
      tester.editor.select(const TextSelection.collapsed(offset: 5));
      await tester.pump();
      await tester.send(2, 5, 'the');
      expect(tester.editor.model.value.document.text, 'a the b');
    }, variant: _phones);

    testWidgets('a character of more code points goes away in one step', (tester) async {
      const family = '\u{1f468}\u200d\u{1f469}\u200d\u{1f467}', flag = '\u{1f1e9}\u{1f1ea}';
      await open(tester, '');
      await tester.send(0, 0, family);
      await tester.send(family.length, family.length, flag);
      final model = tester.editor.model;
      expect(model.value.document.text, '$family$flag');
      for (final rest in [family, '']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(model.value.document.text, rest);
      }
      await tester.send(0, 0, '\u{1f600}');
      await tester.send(0, 2, '\u{1f601}');
      expect(model.value.document.text, '\u{1f601}');
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('a deletion of a word also removes the item, and a new text replaces a list', (tester) async {
      await open(tester, 'x\n\n- word');
      // An iPhone sends the line break and the word in one deletion.
      await tester.send(1, 6, '');
      expect(tester.editor.model.value.document.text, 'x');
      tester.editor.model.load('- one two');
      await tester.pump();
      await tester.send(0, tester.remote.text.length, 'three');
      expect(tester.editor.model.value.document.text, 'three');
    }, variant: _phones);

    testWidgets('a mark that completes and its deletion can be in one message', (tester) async {
      await open(tester, '');
      await tester.type('**a*');
      await tester.sendAll([
        (from: 4, to: 4, text: '*', composing: TextRange.empty),
        (from: 4, to: 5, text: '', composing: TextRange.empty),
      ]);
      expect(tester.takeException(), isNull);
      expect(tester.remote.text, tester.editor.model.value.document.text);
    }, variant: _phones);
  });

  group('the app:', () {
    testWidgets('it can change the focus node, the limit, and the state of the field while the user writes', (
      tester,
    ) async {
      final nodes = [FocusNode(), FocusNode()];
      for (final node in nodes) {
        addTearDown(node.dispose);
      }
      Future<void> show(FocusNode? focus, {bool readOnly = false, bool enabled = true, int? limit}) async {
        await tester.pumpMono(
          MonoRichTextEditor(
            label: 'Text',
            initialValue: 'one',
            focusNode: focus,
            readOnly: readOnly,
            enabled: enabled,
            limit: limit,
          ),
          around: _tablet,
        );
        await tester.pumpAndSettle();
      }

      await show(nodes[0]);
      nodes[0].requestFocus();
      await tester.pumpAndSettle();
      await tester.type('x');
      await show(nodes[1], limit: 2);
      nodes[1].requestFocus();
      await tester.pumpAndSettle();
      expect(tester.editor.isConnected, isTrue);
      await tester.type('y');
      expect(tester.editor.model.markdown, 'onexy');
      await show(nodes[1], readOnly: true);
      expect(tester.editor.isConnected, isFalse);
      await show(null);
      await show(null, enabled: false);
      expect(tester.takeException(), isNull);
      expect(tester.editor.model.markdown, 'onexy');
    });

    testWidgets('it can give a new value in a build while the keyboard composes a word', (tester) async {
      var value = 'one';
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return MonoRichTextEditor(label: 'Text', value: value, onChanged: (next) => setState(() => value = next));
          },
        ),
        around: _tablet,
      );
      tester.editor.focusText();
      await tester.pumpAndSettle();
      await tester.send(3, 3, 'x', composing: const TextRange(start: 0, end: 4));
      expect(value, 'onex');
      for (final (next, remote) in [('- **new**', '\nnew'), ('one', 'one')]) {
        set(() => value = next);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.remote.text, remote);
      }
    });

    testWidgets('it can remove or disable the field while the full-screen editor is open', (tester) async {
      for (final removes in [true, false]) {
        var isChanged = false;
        late StateSetter set;
        final given = <String>[];
        await tester.pumpMono(
          StatefulBuilder(
            key: ValueKey(removes),
            builder: (context, setState) {
              set = setState;
              return isChanged && removes
                  ? const SizedBox()
                  : MonoRichTextEditor(label: 'Text', initialValue: 'one', enabled: !isChanged, onChanged: given.add);
            },
          ),
        );
        await tester.tap(find.byType(MonoRichTextEditor));
        await tester.pump(const Duration(milliseconds: 40));
        set(() => isChanged = true);
        await tester.pumpAndSettle();
        await tester.type('x');
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(text, findsNothing);
        expect(given, isEmpty);
      }
      expect(find.text('3 characters'), findsOneWidget, reason: 'a disabled field keeps the text of before');
    });
  });

  group('the fingers:', () {
    testWidgets('three fingers on two editors give no error, and one toolbar follows the focus', (tester) async {
      await tester.pumpMono(
        const Column(
          children: [
            MonoRichTextEditor(label: 'One', initialValue: 'one two three'),
            MonoRichTextEditor(label: 'Two', initialValue: 'one two three'),
          ],
        ),
        around: _tablet,
      );
      final fingers = [
        await tester.startGesture(tester.getCenter(text.first)),
        await tester.startGesture(tester.getCenter(text.last)),
        await tester.startGesture(tester.getCenter(text.last) + const Offset(20, 0)),
      ];
      await tester.pump(const Duration(milliseconds: 50));
      for (final finger in fingers) {
        await finger.up();
      }
      await tester.pumpAndSettle();
      for (final i in [0, 1, 0]) {
        tester.state<EditorTextState>(text.at(i)).focusText();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.state<EditorTextState>(text.at(i)).isConnected, isTrue);
        expect(tester.state<EditorTextState>(text.at(1 - i)).isConnected, isFalse);
      }
    }, variant: _phones);

    testWidgets('a scroll of the page on the text does not move the focus, and the text keeps its state', (
      tester,
    ) async {
      await tester.pumpMono(
        ListView(
          children: const [
            MonoRichTextEditor(label: 'Text', initialValue: 'one two three'),
            SizedBox(height: 4000),
          ],
        ),
        around: const Around(size: Size(834, 1112)),
      );
      await tester.drag(text, const Offset(0, -100), kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      expect(tester.editor.widget.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      tester.editor.focusText();
      await tester.pumpAndSettle();
      await tester.type('x');
      for (final distance in [-2500.0, 2500.0]) {
        await tester.drag(find.byType(ListView), Offset(0, distance));
        await tester.pumpAndSettle();
      }
      expect(tester.editor.model.markdown, 'one two threex');
    });

    testWidgets('a handle goes through a list to a text from right to left', (tester) async {
      await open(tester, 'one two\n\n- three four\n\n\u05d0\u05d1\u05d2 \u05d3\u05d4');
      Offset at(int offset) => tester.prose.localToGlobal(tester.prose.caretAt(TextPosition(offset: offset)).center);
      await tester.longPressAt(at(5));
      await tester.pumpAndSettle();
      expect((tester.editor.selection.start, tester.editor.selection.end), (4, 7));
      final handle = tester.prose.localToGlobal(tester.prose.caretAt(const TextPosition(offset: 7)).bottomLeft);
      final drag = await tester.startGesture(handle + const Offset(4, 6));
      await tester.pump(const Duration(milliseconds: 20));
      // The first 20 px start the drag.
      await drag.moveBy(const Offset(0, 20));
      await tester.pump();
      await drag.moveTo(at(21) + const Offset(4, 38));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.editor.selection.start, 4);
      expect(tester.editor.selection.end, inInclusiveRange(20, 22));
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('two quick taps on the field of a phone open one editor', (tester) async {
      await tester.pumpMono(const MonoRichTextEditor(label: 'Text', initialValue: 'one'));
      await tester.tap(find.byType(MonoRichTextEditor));
      await tester.tap(find.byType(MonoRichTextEditor), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(text, findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(text, findsNothing);
    });
  });
}
