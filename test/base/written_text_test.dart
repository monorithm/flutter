import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/toolbar.dart';

import '../common/mono_tester.dart';
import '../components/bottom_sheet/sheet_tester.dart';
import '../components/rich_text_editor/typing.dart';

void main() {
  const tablet = Around(size: Size(834, 1112));
  const computer = Around(size: Windows.desktop, density: MonoDensity.pointer);

  Future<void> focusText(WidgetTester tester, {int? at}) async {
    tester.editor.focusText();
    await tester.pump();
    if (at != null) tester.editor.select(TextSelection.collapsed(offset: at));
    await tester.pump();
  }

  testWidgets('a group of controls leaves the keys to an editor in it', (tester) async {
    await tester.pumpMono(
      RovingGroup(
        child: Column(
          children: [
            for (var i = 0; i < 2; i++)
              RovingItem(
                builder: (context, node, tabStop) => Pressable(
                  source: 'tabs',
                  focusNode: node,
                  skipTraversal: !tabStop,
                  onPressed: () {},
                  builder: (context, state) => Text(state.focused ? '[$i]' : '$i'),
                ),
              ),
            RovingItem(
              builder: (context, node, tabStop) => Focus(
                focusNode: node,
                skipTraversal: true,
                child: const MonoRichTextEditor(label: 'Text', initialValue: 'one\n\ntwo'),
              ),
            ),
          ],
        ),
      ),
      around: computer,
    );
    await focusText(tester, at: 7);
    for (final (key, offset) in [
      (LogicalKeyboardKey.arrowLeft, 6),
      (LogicalKeyboardKey.home, 4),
      (LogicalKeyboardKey.arrowUp, 0),
      (LogicalKeyboardKey.end, 3),
      (LogicalKeyboardKey.arrowRight, 4),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(find.textContaining('['), findsNothing, reason: key.keyLabel);
      expect(tester.editor.selection.extentOffset, offset, reason: key.keyLabel);
    }
  });

  testWidgets('while an editor composes a word, Escape is for the input method, and a tip stays', (tester) async {
    await tester.pumpMono(
      Column(
        children: [
          MonoTooltip(
            label: 'Copy a link',
            child: MonoButton(onPressed: () {}, child: const Text('Share')),
          ),
          const MonoRichTextEditor(label: 'Text', initialValue: 'one:'),
        ],
      ),
      around: computer,
    );
    final tip = find.text('Copy a link');
    await focusText(tester, at: 4);
    await tester.hover(find.text('Share'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tip, findsOneWidget);
    await tester.send(4, 4, 'tw', composing: const TextRange(start: 4, end: 6));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tip, findsOneWidget);
    await tester.send(6, 6, 'o');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tip, findsNothing);
    expect(tester.editor.widget.focusNode.hasFocus, isTrue, reason: 'one Escape closes one part');
  });

  group('an editor in a sheet', () {
    Widget opener(String text) => SheetOpener(
      child: Column(
        children: [
          const Rows(count: 12),
          MonoRichTextEditor(label: 'Text', initialValue: text),
          const Rows(count: 20),
        ],
      ),
    );
    const short = 'one\n\ntwo\n\nthree\n\nfour\n\nfive';
    final long = [for (var i = 0; i < 60; i++) 'line $i'].join('\n\n');

    testWidgets('bottom-sheet/input-focus: the focus in the text brings the sheet to Full, and it stays there', (
      tester,
    ) async {
      await tester.openSheet(opener(short), around: tablet);
      expect(tester.engine.isFull, isFalse);
      await focusText(tester, at: 0);
      await tester.pumpAndSettle();
      expect(tester.engine.isFull, isTrue);
      final height = tester.sheetX;
      expect(tester.engine.content!.scrolled, 0, reason: 'the line shows at Full, thus the content does not scroll');
      await tester.pumpMono(opener(short), around: tablet.copyWith(keyboard: 300));
      await tester.pumpMono(opener(short), around: tablet);
      await tester.pumpAndSettle();
      expect(tester.sheetX, height);
    });

    for (final (name, text, at) in [('a short', short, 10), ('a long', long, 400)]) {
      testWidgets('bottom-sheet/focus-field: in $name text, the line of the caret goes to the middle one time', (
        tester,
      ) async {
        await tester.openSheet(opener(text), around: tablet);
        await focusText(tester, at: at);
        await tester.pumpMono(opener(text), around: tablet.copyWith(keyboard: 300), settle: false);
        await tester.pump();
        final scrolled = tester.engine.content!.scrolled;
        expect(tester.engine.isBusy, isTrue);
        while (tester.engine.isBusy) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            tester.engine.content!.scrolled,
            scrolled,
            reason: 'the content has its place before the sheet arrives',
          );
        }
        await tester.pumpAndSettle();
        expect(tester.engine.isFull, isTrue);
        final header = tester.getRect(find.byType(SheetHeader));
        // The sheet ends above the toolbar, which is directly above the keyboard.
        final toolbar = tester.getRect(find.byType(EditorToolbar));
        expect(toolbar.bottom, 1112 - 300);
        final middle = (header.bottom + toolbar.top) / 2;
        final line = tester.prose.localToGlobal(tester.editor.caretLine.center).dy;
        expect(line, closeTo(middle, 1));
        expect(tester.getRect(find.byType(SheetHeader)), header);
      });
    }

    testWidgets('a drag on the text does not move the sheet, and at Full it scrolls the content', (tester) async {
      await tester.openSheet(
        const SheetOpener(
          child: Column(
            children: [
              MonoRichTextEditor(label: 'Text', initialValue: 'one\n\ntwo'),
              Rows(),
            ],
          ),
        ),
        around: tablet,
      );
      final before = tester.sheetX;
      Offset text() => tester.prose.localToGlobal(tester.prose.size.center(Offset.zero));
      for (final steps in [
        <double>[8, 60],
        <double>[-8, -60],
      ]) {
        final finger = await tester.dragBy(text(), steps, ends: false);
        expect(tester.sheetX, before);
        await finger.up();
        await tester.pumpAndSettle();
        expect(tester.sheetX, before);
      }
      tester.engine.goTo(MonoSheetSnap.full);
      await tester.pumpAndSettle();
      final full = tester.sheetX;
      await tester.dragBy(text(), [-8, -60]);
      await tester.pumpAndSettle();
      expect((tester.sheetX, tester.engine.content!.scrolled), (full, 60));
    });
  });
}
