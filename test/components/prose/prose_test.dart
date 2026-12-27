import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/prose/prose.dart';
import 'package:monorithm_ui/src/components/prose/prose_look.dart';
import 'package:monorithm_ui/src/components/prose/prose_paragraph.dart';
import 'package:monorithm_ui/src/components/prose/prose_read.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/document.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_text.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a prose/forced-colors: Flutter has no forced colors.
// n/a prose/tv: this package has no TV.
// n/a prose/car: this package has no car display.
// n/a prose/watch: this package has no watch.
// n/a prose/xr: this package has no headset.

const _saved = '''
A bag of **heavy cotton** with a *flat base*.

- Two handles of **soft webbing**
- Space for a 15-inch computer
  - Also for a folder
  - Not for a 17-inch computer
- Each color is *a small series*

Price before: ~~30.00~~. Now: 24.00.

1. Empty the two pockets.
2. Wash the bag at 30 degrees.
3. Let it dry in the air.

> This is the only bag that I use for work.

Enter the code `SAMPLE10` for 10% off.

```
SKU       CB-120-GRN-M
Material  heavy cotton, polyester webbing, steel, and a lining with a pocket for keys and cards
```''';

void main() {
  // The text of a prose is a subclass of RichText, thus `byType` does not find it.
  final texts = find.byWidgetPredicate((it) => it is RichText);

  /// The style of the part [text] on the screen.
  TextStyle styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
      void visit(InlineSpan span, TextStyle around) {
        final style = around.merge(span.style);
        if (span is TextSpan) {
          if (found == null && (span.text?.contains(text) ?? false)) found = style;
          span.children?.forEach((child) => visit(child, style));
        }
      }

      visit(paragraph.text, const TextStyle());
    }
    return found ?? (throw StateError('No text "$text"'));
  }

  Finder textWith(String text) =>
      find.byWidgetPredicate((it) => it is RichText && it.text.toPlainText().contains(text), description: text);
  Rect place(WidgetTester tester, String text) => tester.getRect(textWith(text).first);

  /// The place of the characters of [text] in its block, from its first line.
  Rect letters(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(textWith(text).first);
    final at = paragraph.text.toPlainText().indexOf(text);
    final box = paragraph.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + text.length)).first;
    return MatrixUtils.transformRect(paragraph.getTransformTo(null), box.toRect());
  }

  group('the text', () {
    testWidgets('prose/formats: each of the eight formats has its look, and a screen reader hears the blocks', (
      tester,
    ) async {
      await tester.pumpMono(const MonoProse(_saved));
      expect(styleOf(tester, 'heavy cotton').fontWeight, FontWeight.w600);
      expect(styleOf(tester, 'flat base').fontStyle, FontStyle.italic);
      expect(styleOf(tester, '30.00').decoration, TextDecoration.lineThrough);
      expect(styleOf(tester, 'SAMPLE1').fontFamily, contains('JetBrains Mono'));
      final spoken = tester.spoken();
      expect(spoken, contains('A bag of heavy cotton with a flat base.'));
      expect(spoken, contains('2.\nWash the bag at 30 degrees.'));
      expect(spoken, contains('Quote\nThis is the only bag that I use for work.'));
      expect(spoken.singleWhere((it) => it.contains('SKU')), startsWith('Code\n'));
      final roles = <SemanticsRole, int>{};
      void visit(SemanticsNode node) {
        final role = node.getSemanticsData().role;
        roles[role] = (roles[role] ?? 0) + 1;
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(
        tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ??
            tester.semantics.find(find.byType(MonoProse)),
      );
      expect(roles[SemanticsRole.list], 3);
      expect(roles[SemanticsRole.listItem], 8);
    });

    testWidgets('prose/allowlist: HTML, a link, an image, a heading, and a table show as text', (tester) async {
      const marks = ['# Title', '[a link](https://example.com)', '![a](b.png)', '<img src="x">', '| a | b |'];
      await tester.pumpMono(MonoProse(marks.join('\n\n')));
      for (final mark in marks) {
        expect(textWith(mark), findsOneWidget);
      }
      for (final text in tester.widgetList<RichText>(texts)) {
        text.text.visitChildren((span) {
          expect(span, isA<TextSpan>().having((it) => it.recognizer, 'the press', isNull));
          return true;
        });
      }
    });

    testWidgets('prose/markdown: the text has the same places and the same height as in the editor', (tester) async {
      for (final (density, textSize) in [
        (MonoDensity.touch, 1.0),
        (MonoDensity.pointer, 1.0),
        (MonoDensity.touch, 1.6),
      ]) {
        late ProseLook look;
        const twelve = '9. a\n10. b\n11. c with a longer text that goes to the next line of the item';
        await tester.pumpMono(
          Column(
            children: [
              const MonoProse('$_saved\n\n$twelve'),
              Builder(
                builder: (context) {
                  look = ProseLook.of(context);
                  return ProseText(document: ProseDocument(parseProse('$_saved\n\n$twelve')), look: look);
                },
              ),
            ],
          ),
          around: Around(size: const Size(500, 2600), density: density, textSize: textSize),
        );
        expect(
          tester.getSize(find.byType(MonoProse)).height,
          closeTo(tester.getSize(find.byType(ProseText)).height, 0.5),
        );
      }
    });

    test('prose/markdown: a list keeps its number, and a line break stays', () {
      expect(MonoMarkdown.clean('3. d\n4. e\n\nOne\\\ntwo'), '3. d\n4. e\n\nOne\\\ntwo');
    });

    test('prose/clean: only the eight formats stay in the saved text', () {
      expect(
        MonoMarkdown.clean('# Title\n\n[a](https://b.c) <b>d</b> **e**'),
        '\\# Title\n\n\\[a](https\\://b.c) \\<b>d\\</b> **e**',
      );
      expect(MonoMarkdown.clean('__a__ _b_\r\n* c'), '**a** *b*\n\n- c');
    });

    test('prose/count: the characters that the reader sees', () {
      expect(MonoMarkdown.count('**a** b\\\nc\n\n- \u{1f1ec}\u{1f1ed} e\u0301'), 7);
      expect(MonoMarkdown.count(''), 0);
    });

    testWidgets('prose: a new text and the text of the app take the place of the old one', (tester) async {
      await tester.pumpMono(const MonoProse('One'));
      await tester.pumpMono(const MonoProse('Two'));
      expect(textWith('One'), findsNothing);
      expect(textWith('Two'), findsOneWidget);
      await tester.pumpMono(
        const MonoProse.blocks([
          MonoProseBlock.paragraph([
            MonoProseRun('Send it back in '),
            MonoProseRun('30 days', bold: true),
            MonoProseRun('.'),
          ]),
          MonoProseBlock.numbers([
            MonoProseItem([MonoProseRun('Print')]),
            MonoProseItem(
              [MonoProseRun('Close')],
              list: MonoProseBlock.bullets([
                MonoProseItem([MonoProseRun('Tape')]),
              ]),
            ),
          ], start: 4),
          MonoProseBlock.quote([MonoProseRun('Fast')]),
        ]),
      );
      expect(textWith('Two'), findsNothing);
      expect(styleOf(tester, '30 days').fontWeight, FontWeight.w600);
      expect(tester.spoken(), containsAll(['4.\nPrint', '5.\nClose', 'Tape', 'Quote\nFast']));
      await tester.pumpMono(const MonoProse(''));
      expect(tester.getSize(find.byType(MonoProse)).height, 0);
    });

    testWidgets('prose: the app can let the user select the text', (tester) async {
      SelectedContent? selected;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpMono(
        SelectableRegion(
          focusNode: focus,
          selectionControls: emptyTextSelectionControls,
          onSelectionChanged: (content) => selected = content,
          child: const MonoProse('One **two**\n\nThree `four`'),
        ),
        around: const Around(density: MonoDensity.pointer),
      );
      final from = place(tester, 'One').topLeft + const Offset(1, 4), to = place(tester, 'four').bottomRight;
      final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await mouse.moveTo(to - const Offset(1, 4));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(selected!.plainText, allOf(contains('One two'), contains('Three four')));
    });
  });

  group('the look', () {
    testWidgets('prose/size: 14 px on 22 px for pointer and 16 px on 24 px for touch', (tester) async {
      for (final (density, size, line, code, codeLine) in [
        (MonoDensity.pointer, 14.0, 22.0, 13.0, 20.0),
        (MonoDensity.touch, 16.0, 24.0, 14.0, 21.0),
      ]) {
        await tester.pumpMono(const MonoProse('One\n\n```\nTwo\n```'), around: Around(density: density));
        expect(styleOf(tester, 'One').fontSize, size);
        expect(place(tester, 'One').height, closeTo(line, 0.01));
        expect(styleOf(tester, 'Two').fontSize, code);
        expect(place(tester, 'Two').height, closeTo(codeLine, 0.01));
      }
    });

    testWidgets('prose/gap: 12 px between two blocks, 4 px between two items, and none at the ends', (tester) async {
      await tester.pumpMono(const MonoProse('One\n\n- Two\n- Three\n  - Four\n\n> Five'));
      final box = tester.getRect(find.byType(MonoProse));
      double gap(String above, String below) => place(tester, below).top - place(tester, above).bottom;
      expect(place(tester, 'One').top, box.top);
      expect(gap('One', 'Two'), 12);
      expect(gap('Two', 'Three'), 4);
      expect(gap('Three', 'Four'), 4);
      expect(gap('Four', 'Five'), 12);
      expect(place(tester, 'Five').bottom, box.bottom);
    });

    testWidgets('prose/list: the text starts at 24 px, and a larger number has its space', (tester) async {
      await tester.pumpMono(const MonoProse('- One\n  - Two'));
      final left = tester.getRect(find.byType(MonoProse)).left;
      expect(letters(tester, 'One').left - left, closeTo(24, 0.5));
      expect(letters(tester, 'Two').left - left, closeTo(48, 0.5));
      final bullets = tester.widgetList<ProseParagraph>(find.byType(ProseParagraph)).map((it) => it.bullet);
      expect(bullets, [ProseBullet.filled, ProseBullet.open]);
      final mono = tester.monoAt(find.byType(MonoProse));
      for (final count in [9, 12, 120]) {
        for (final density in MonoDensity.values) {
          for (final textSize in [1.0, 2.0]) {
            await tester.pumpMono(
              MonoProse([for (var i = 1; i <= count; i++) '$i. item'].join('\n')),
              around: Around(size: const Size(400, 9000), density: density, textSize: textSize),
            );
            final box = tester.getRect(find.byType(MonoProse));
            final number = letters(tester, '$count.');
            expect(number.left, greaterThanOrEqualTo(box.left - 0.1), reason: '$count, $density, $textSize');
            expect(number.right, lessThan(letters(tester, 'item').left), reason: '$count, $density, $textSize');
            if (count == 9 && textSize == 1) expect(letters(tester, 'item').left - box.left, closeTo(24, 0.5));
          }
        }
      }
      expect(styleOf(tester, '9.').color, mono.color.fgMuted);
    });

    testWidgets('prose/quote: a rule of 2 px, 14 px from the text, and the secondary color', (tester) async {
      await tester.pumpMono(const MonoProse('> One'));
      final mono = tester.monoAt(find.byType(MonoProse));
      expect(styleOf(tester, 'One').color, mono.color.fg2);
      final rule = tester
          .widgetList<DecoratedBox>(find.descendant(of: find.byType(MonoProse), matching: find.byType(DecoratedBox)))
          .map((it) => (it.decoration as BoxDecoration).border)
          .whereType<BorderDirectional>()
          .single;
      expect(rule.start, BorderSide(color: mono.color.lineStrong, width: 2));
      expect(place(tester, 'One').left - tester.getRect(find.byType(MonoProse)).left, 16);
    });

    testWidgets('prose/code: a block that is too wide scrolls with a finger and with the keys', (tester) async {
      await tester.pumpMono(
        const MonoProse(
          'One\n\n```\nshort\n```\n\n```\n0123456789 0123456789 0123456789 0123456789 0123456789 end\nx\n```',
        ),
      );
      final mono = tester.monoAt(find.byType(MonoProse)), geometry = ProseGeometry(mono);
      final blocks = find.byType(SingleChildScrollView);
      expect(
        tester
            .widgetList<ColoredBox>(find.ancestor(of: blocks, matching: find.byType(ColoredBox)))
            .map((it) => it.color),
        contains(mono.color.selected),
      );
      final box = tester.getRect(blocks.last);
      expect(place(tester, '0123').left - box.left, geometry.codePaddingInline);
      expect(place(tester, '0123').top - box.top, geometry.codePaddingBlock);
      expect(box.width, tester.getSize(find.byType(MonoProse)).width);
      expect(place(tester, '0123').height, closeTo(2 * 21, 0.1), reason: 'The lines do not wrap');
      await tester.drag(blocks.last, const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(place(tester, '0123').left, lessThan(box.left));
      // Only the block that scrolls takes the focus.
      await tester.tab();
      final position = tester
          .state<ScrollableState>(find.descendant(of: blocks.last, matching: find.byType(Scrollable)))
          .position;
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      expect(position.pixels, 0);
      expect(tester.widgetList<FocusRing>(find.byType(FocusRing)).map((it) => it.show), [false, true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(position.pixels, greaterThan(0));
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      expect(position.pixels, position.maxScrollExtent);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(position.pixels, lessThan(position.maxScrollExtent));
    });

    testWidgets('prose/inline-code: the code font at 0.9 of the size, on the selected fill, with no other format', (
      tester,
    ) async {
      await tester.pumpMono(
        const MonoProse.blocks([
          MonoProseBlock.paragraph([
            MonoProseRun('Enter '),
            MonoProseRun('CODE', code: true, bold: true),
            MonoProseRun('.'),
          ]),
        ]),
      );
      final mono = tester.monoAt(find.byType(MonoProse)), geometry = ProseGeometry(mono);
      final style = styleOf(tester, 'COD');
      expect(style.fontSize, closeTo(0.9 * 16, 0.01));
      expect(style.fontWeight, isNot(FontWeight.w600));
      final code = letters(tester, 'CODE');
      final top = tester.getRect(textWith('CODE')).topLeft;
      expect(
        tester.renderObject(textWith('CODE')),
        paints
          ..rrect(
            color: mono.color.selected,
            rrect: RRect.fromLTRBR(
              code.left - top.dx - geometry.inlineCodePaddingInline,
              code.top - top.dy - geometry.inlineCodePaddingBlock,
              code.right - top.dx,
              code.bottom - top.dy + geometry.inlineCodePaddingBlock,
              Radius.circular(mono.radius.xs),
            ),
          )
          ..paragraph(),
      );
      expect(letters(tester, '.').left, code.right);
      // The line keeps its height.
      expect(place(tester, 'CODE').height, closeTo(24, 0.01));
    });

    testWidgets('prose/bold: the weight is 600', (tester) async {
      await tester.pumpMono(const MonoProse('One **two**'));
      expect(styleOf(tester, 'One').fontWeight, FontWeight.w400);
      expect(styleOf(tester, 'two').fontWeight, FontWeight.w600);
    });

    testWidgets('prose/italic: a script with no italic form stays upright with the weight 500', (tester) async {
      for (final language in ['ar', 'he', 'ja', 'ko', 'zh']) {
        await tester.pumpMono(MonoProse('*one* ***two***', locale: Locale(language)));
        expect(styleOf(tester, 'one').fontStyle, isNot(FontStyle.italic), reason: language);
        expect(styleOf(tester, 'one').fontWeight, FontWeight.w500, reason: language);
        expect(styleOf(tester, 'two').fontStyle, isNot(FontStyle.italic), reason: language);
        expect(styleOf(tester, 'two').fontWeight, FontWeight.w600, reason: language);
      }
      // The language of each part decides.
      await tester.pumpMono(
        const MonoProse.blocks([
          MonoProseBlock.paragraph([
            MonoProseRun('one', italic: true),
            MonoProseRun('two', italic: true, locale: Locale('ja')),
            MonoProseRun('three', italic: true, bold: true),
          ]),
        ]),
      );
      expect(styleOf(tester, 'one').fontStyle, FontStyle.italic);
      expect(styleOf(tester, 'one').fontWeight, FontWeight.w400);
      expect(styleOf(tester, 'two').fontStyle, isNot(FontStyle.italic));
      expect(styleOf(tester, 'three').fontStyle, FontStyle.italic);
    });

    testWidgets('prose/wrap: a long word breaks at the end of the line', (tester) async {
      final long = 'https://example.com/${'0123456789' * 12}';
      await tester.pumpMono(MonoProse('$long\n\n- $long\n\n> $long\n\n`$long`'));
      final box = tester.getRect(find.byType(MonoProse));
      for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
        final boxes = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 140));
        final left = paragraph.localToGlobal(Offset.zero).dx;
        for (final line in boxes) {
          expect(line.right + left, lessThanOrEqualTo(box.right + 0.1));
        }
        expect(paragraph.size.height, greaterThan(40));
      }
    });

    testWidgets('prose/direction: each block has the direction of its own text, and code goes to the right', (
      tester,
    ) async {
      const arabic = '\u062d\u0642\u064a\u0628\u0629';
      await tester.pumpMono(
        const MonoProse('One\n\n$arabic A\n\n- $arabic B\n  - C\n\n> $arabic D\n\n```\n$arabic\n```\n\n12'),
      );
      TextDirection direction(String text) => tester.renderObject<RenderParagraph>(textWith(text).first).textDirection;
      final box = tester.getRect(find.byType(MonoProse));
      expect(direction('One'), TextDirection.ltr);
      expect(direction('$arabic A'), TextDirection.rtl);
      expect(direction('$arabic B'), TextDirection.rtl);
      expect(place(tester, '$arabic B').right, box.right - 24);
      expect(place(tester, 'C').right, closeTo(box.right - 48, 0.1), reason: 'The full list has one direction');
      expect(place(tester, '$arabic D').right, box.right - 16);
      expect(tester.renderObjectList<RenderParagraph>(textWith(arabic)).last.textDirection, TextDirection.ltr);
      // A text with no letter goes from left to right, also in a page from right to left.
      expect(direction('12'), TextDirection.ltr);
      await tester.pumpMono(const MonoProse('12\n\n- One'), around: const Around(direction: TextDirection.rtl));
      expect(direction('12'), TextDirection.ltr);
      expect(direction('One'), TextDirection.ltr);
      expect(letters(tester, 'One').left - tester.getRect(find.byType(MonoProse)).left, closeTo(24, 1.5));
    });
  });

  final samples = <String, WidgetBuilder>{
    'saved text': (_) => const MonoProse(_saved),
    'numbers': (_) =>
        MonoProse([for (var i = 95; i <= 105; i++) '$i. Wash the bag at 30 degrees, and let it dry.'].join('\n')),
  };
  sizeTests('prose', samples);
  contrastTests('prose/contrast prose', samples);
}
