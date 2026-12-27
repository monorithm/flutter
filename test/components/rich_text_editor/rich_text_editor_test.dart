import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/name_tip.dart';
import 'package:monorithm_ui/src/components/prose/prose_look.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/toolbar.dart';

import '../../common/common_tests.dart';
import 'field_case.dart';
import 'typing.dart';

const tablet = Around(size: Size(834, 1112));
const computer = Around(size: Windows.desktop, density: MonoDensity.pointer);
const computers = TargetPlatformVariant({TargetPlatform.windows});

// n/a rich-text-editor/forced-colors: Flutter has no forced colors.
// n/a rich-text-editor/no-image for a drop: Flutter gives no drop of the system to a widget.

const _long =
    '**A long description** of a cotton cloth with a name that needs more than one line on a small phone.\n\n'
    '- Width: 45 inches\n- Colors: red, white, blue, and green\n  - Also in *lightblue*\n\n1. Wash it\n2. Dry it\n\n'
    '> The cloth is thick, and the color stayed after ten washes.\n\nUse `COTTON-6`.\n\n```\nSKU: COTTON-6 COTTON-6 COTTON-6\n```';

final _samples = <String, WidgetBuilder>{
  'a text': (_) => const MonoRichTextEditor(
    label: 'Description of the article for the buyers of the shop',
    help: 'Tell the buyer about the size, the material, and the care.',
    initialValue: _long,
    optional: true,
  ),
  'empty': (_) => const MonoRichTextEditor(label: 'Notes', placeholder: 'Write a note about the article', limit: 1000),
  'an error': (_) => const MonoRichTextEditor(
    label: 'Answer',
    error: 'Write an answer of 20 characters or more.',
    initialValue: 'Yes.',
  ),
  'too long': (_) => const MonoRichTextEditor(label: 'Answer', limit: 3, initialValue: 'Yes and no.'),
  'disabled': (_) => const MonoRichTextEditor(
    label: 'Terms',
    enabled: false,
    disabledReason: 'Publish the sample shop first.',
    initialValue: _long,
  ),
  'read only': (_) => const MonoRichTextEditor(label: 'Saved description', readOnly: true, initialValue: _long),
};

Finder button(String name) => find.descendant(
  of: find.byType(EditorToolbar),
  matching: find.byWidgetPredicate((widget) => widget is EditorButton && widget.name == name, description: name),
);

final Finder editorText = find.byType(EditorText);

FocusNode textNode(WidgetTester tester) => tester.widget<EditorText>(editorText).focusNode;

Future<void> toText(WidgetTester tester) async {
  textNode(tester).requestFocus();
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, LogicalKeyboardKey key, {bool control = false, bool shift = false}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

Future<void> selectAll(WidgetTester tester) async {
  tester.editor.selectAll();
  await tester.pumpAndSettle();
}

Color? colorOf(WidgetTester tester, String text) => tester.widget<Text>(find.textContaining(text).last).style?.color;

void main() {
  sizeTests('rich-text-editor', _samples);
  sizeTests('rich-text-editor in a wide window', {
    for (final MapEntry(:key, :value) in _samples.entries)
      key: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(size: const Size(1000, 800)),
        child: Builder(builder: value),
      ),
  });
  targetTests('rich-text-editor', _samples);
  contrastTests('rich-text-editor', {..._samples}..remove('disabled'));

  fieldTests(fieldCase);

  group('the text', () {
    testWidgets('rich-text-editor/look rich-text-editor/density: the text is 14 with a mouse and 16 with a finger', (
      tester,
    ) async {
      for (final (around, size) in [(computer, 14.0), (tablet, 16.0)]) {
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Text', initialValue: _long),
          around: around,
        );
        final look = tester.widget<ProseText>(find.byType(ProseText)).look;
        expect(look.base.fontSize, size);
      }
    });

    testWidgets(
      'rich-text-editor/name: the label is above the box, names the text, and a press on it moves the focus',
      (tester) async {
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Description', help: 'Some help', initialValue: 'a', isRequired: true),
          around: tablet,
        );
        final data = tester.semanticsOf(find.byType(ProseText));
        expect(data.label, contains('Description'));
        expect(data.label, contains('Required'));
        expect(data.hint, contains('Some help'));
        expect(data.value, 'a');
        expect(data.flagsCollection.isTextField, isTrue);
        expect(data.flagsCollection.isMultiline, isTrue);
        expect(
          tester.getBottomLeft(find.text('Description')).dy,
          lessThan(tester.getTopLeft(find.byType(FieldBox)).dy),
        );
        await tester.tap(find.text('Description'));
        await tester.pumpAndSettle();
        expect(textNode(tester).hasFocus, isTrue);
        expect(tester.editor.selection, const TextSelection.collapsed(offset: 1));

        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Description', error: 'Too short'),
          around: tablet,
        );
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Description', error: 'Too short', key: ValueKey(1)),
          around: tablet,
        );
        final invalid = tester.semanticsOf(find.byType(ProseText));
        expect(invalid.hint, contains('Too short'));
        expect(invalid.validationResult, SemanticsValidationResult.invalid);
      },
    );

    testWidgets('rich-text-editor/size: the box grows to its maximum, then the text scrolls below the toolbar', (
      tester,
    ) async {
      Future<double> height(String text, Around around) async {
        await tester.pumpMono(
          MonoRichTextEditor(key: UniqueKey(), label: 'Text', initialValue: text),
          around: around,
        );
        return tester.getSize(find.descendant(of: editorText, matching: find.byType(SingleChildScrollView))).height;
      }

      final many = List.filled(60, 'line').join('\n\n');
      expect(tester.takeException(), isNull);
      expect(await height('a', computer), lessThanOrEqualTo(96));
      expect(tester.getSize(editorText).height, 96);
      expect(await height('a\n\nb\n\nc\n\nd\n\ne', computer), greaterThan(96));
      expect(await height(many, computer), 480);
      final toolbar = tester.getRect(find.byType(EditorToolbar));
      await toText(tester);
      expect(tester.editor.touch.selectedArea, isNotNull, reason: 'the caret at the end shows');
      expect(tester.getRect(find.byType(EditorToolbar)), toolbar);
      expect(await height(many, tablet), 1112 / 2);
    });

    testWidgets('rich-text-editor/look: the marker of a list item is in the text at each text size', (tester) async {
      for (final (scale, from, to) in [(1.0, 24.0, 24.0), (1.3, 24.0, 40.0), (2.0, 35.0, 60.0), (3.0, 55.0, 90.0)]) {
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Text', initialValue: '- one\n- two\n\ntext\n\n1. three\n\ntext\n\n10. four'),
          around: Around(size: tablet.size, textSize: scale),
        );
        final prose = tester.prose;
        final look = ProseLook.of(tester.element(find.byType(ProseText)));
        final starts = [
          for (final at in [0, 13, 24]) prose.caretAt(TextPosition(offset: at)).left,
        ];
        expect(starts[0], inInclusiveRange(from, to), reason: '$scale');
        expect(starts[1], inInclusiveRange(from, to), reason: '$scale');
        // The bullet, and each number with its point and its gap, start in the text.
        expect(
          starts[0],
          greaterThanOrEqualTo(look.scaler.scale(look.base.fontSize!) * (0.9 + 1 / 6)),
          reason: '$scale',
        );
        for (final (i, name) in ['1.', '10.'].indexed) {
          final number = TextPainter(
            text: TextSpan(text: name, style: look.markerStyle),
            textDirection: TextDirection.ltr,
            textScaler: look.scaler,
          )..layout();
          expect(starts[1 + i], greaterThanOrEqualTo(number.width + look.numberGap), reason: '$scale $name');
          number.dispose();
        }
      }
    });

    testWidgets(
      'text/emphasis: a script with no italic form is upright and strong, also in a page of a different language',
      (tester) async {
        TextStyle styleOf(String text) {
          final prose = tester.widget<ProseText>(find.byType(ProseText));
          final block = prose.document.blocks.firstWhere((block) => block.text.contains(text));
          final layout = BlockLayout(block, prose.look, 400);
          addTearDown(layout.dispose);
          final found = <TextStyle>[];
          layout.painter.text!.visitChildren((span) {
            if (span is TextSpan && (span.text?.contains(text) ?? false)) found.add(span.style!);
            return true;
          });
          return found.single;
        }

        const scripts = {
          'Arabic': '\u0642\u0637\u0646 \u06f1\u06f2',
          'Hebrew': '\u05e9\u05dc\u05d5\u05dd',
          'Chinese': '\u68c9\u5e03',
          'Japanese': '\u30b3\u30fc\u30c8',
          'Korean': '\ud55c\uae00',
        };
        for (final MapEntry(key: name, value: word) in scripts.entries) {
          await tester.pumpMono(
            MonoRichTextEditor(
              key: ValueKey(name),
              label: 'Text',
              initialValue: '*blue 12*\n\n*$word*\n\n***$word!***\n\n> *red $word, green*',
            ),
            around: tablet,
          );
          final weight = tester.monoAt(editorText).fontWeight;
          expect(styleOf('blue 12').fontStyle, FontStyle.italic, reason: name);
          expect(styleOf('blue 12').fontWeight, weight.regular, reason: name);
          expect(styleOf(word).fontStyle, FontStyle.normal, reason: name);
          expect(styleOf(word).fontWeight, weight.strong, reason: name);
          expect(styleOf('$word!').fontWeight, weight.bold, reason: name);
          // One emphasis with two scripts: each part has its form.
          expect(styleOf('red ').fontStyle, FontStyle.italic, reason: name);
          expect(styleOf('$word, ').fontStyle, FontStyle.normal, reason: name);
          expect(styleOf('$word, ').color, styleOf('red ').color, reason: name);
          expect(styleOf('green').fontStyle, FontStyle.italic, reason: name);
        }
        // The language of the page decides for letters with an italic form.
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Text', initialValue: '*blue*'),
          around: Around(size: tablet.size, locale: const Locale('ar')),
        );
        expect(styleOf('blue').fontStyle, FontStyle.normal);
        expect(styleOf('blue').fontWeight, tester.monoAt(editorText).fontWeight.strong);
      },
    );

    testWidgets('rich-text-editor/direction: each block has the direction of its text', (tester) async {
      await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: 'one\n\n\u05e9\u05dc\u05d5\u05dd\n\n123'),
        around: computer.copyWith(direction: TextDirection.rtl),
      );
      final prose = tester.prose;
      expect(prose.directionAt(0), TextDirection.ltr);
      expect(prose.directionAt(5), TextDirection.rtl);
      // A text with no letter goes from left to right, as in the prose.
      expect(prose.directionAt(9), TextDirection.ltr);
      // The toolbar starts at the right, and the arrow keys follow it.
      expect(tester.getCenter(button('Bold')).dx, greaterThan(tester.getCenter(button('Quote')).dx));
      await toText(tester);
      await press(tester, LogicalKeyboardKey.escape);
      final first = FocusManager.instance.primaryFocus!.rect.center.dx;
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(FocusManager.instance.primaryFocus!.rect.center.dx, lessThan(first));
    });
  });

  group('the toolbar', () {
    testWidgets('rich-text-editor/toolbar rich-text-editor/target: three groups, with 32 or 44 for each button', (
      tester,
    ) async {
      for (final (around, side) in [(computer, 32.0), (tablet, 44.0)]) {
        await tester.pumpMono(const MonoRichTextEditor(label: 'Text'), around: around);
        final names = [
          for (final element in find.byType(EditorButton).evaluate()) (element.widget as EditorButton).name,
        ];
        expect(names, [
          ...['Undo', 'Redo', 'Bold', 'Italic', 'Strikethrough', 'Inline code'],
          ...['Bulleted list', 'Numbered list', 'Quote', 'Code block'],
        ]);
        for (final name in names) {
          expect(tester.getSize(button(name)), Size.square(side), reason: name);
        }
        final lines = find.descendant(
          of: find.byType(EditorToolbar),
          matching: find.byWidgetPredicate((widget) => widget is Container && widget.color != null),
        );
        expect(lines, findsNWidgets(2));
        expect(tester.getSize(lines.first).width, 1 + 2 * 4);
      }
      expect(tester.spoken(), contains(contains('Formats')));
    });

    testWidgets(
      'rich-text-editor/toolbar-keys: one stop of Tab, the arrow keys move, and a press goes back to the text',
      (tester) async {
        final values = <String>[];
        await tester.pumpMono(
          MonoRichTextEditor(label: 'Text', initialValue: 'word', onChanged: values.add),
          around: computer,
        );
        await tester.tab();
        final toolbar = find.byType(EditorToolbar);
        bool isInToolbar() =>
            Focus.of(tester.element(find.byType(EditorButton).first)) == FocusManager.instance.primaryFocus ||
            FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<EditorToolbar>() != null;
        expect(toolbar, findsOneWidget);
        expect(isInToolbar(), isTrue);
        await press(tester, LogicalKeyboardKey.end);
        await tester.tab();
        expect(textNode(tester).hasFocus, isTrue);
        await selectAll(tester);
        await tester.tab(back: true);
        expect(isInToolbar(), isTrue);
        await press(tester, LogicalKeyboardKey.home);
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.space);
        expect(values, ['**word**']);
        expect(textNode(tester).hasFocus, isTrue);
        expect(tester.editor.selection, const TextSelection(baseOffset: 0, extentOffset: 4));
      },
      variant: computers,
    );

    fingerAndMouse('rich-text-editor/toolbar-keys: a press on or between buttons keeps the focus and the selection', (
      tester,
      press,
    ) async {
      await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: 'word'),
        around: tablet,
      );
      await toText(tester);
      await selectAll(tester);
      await press(button('Bold'));
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.editor.selection, const TextSelection(baseOffset: 0, extentOffset: 4));
      final between = Offset(tester.getRect(button('Bold')).right + 1, tester.getCenter(button('Bold')).dy);
      await tester.tapAt(between);
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isTrue);
      final line = (tester.getRect(button('Inline code')).right + tester.getRect(button('Bulleted list')).left) / 2;
      await tester.tapAt(Offset(line, between.dy));
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.editor.selection, const TextSelection(baseOffset: 0, extentOffset: 4));
    });

    testWidgets('rich-text-editor/toolbar-state: a button tells that the selection has the format', (tester) async {
      await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: '**a** b'),
        around: computer,
      );
      await toText(tester);
      EditorButton bold() => tester.widget(button('Bold'));
      expect(bold().on, isFalse);
      expect(tester.semanticsOf(button('Bold')).value, 'Off');
      tester.editor.select(const TextSelection(baseOffset: 0, extentOffset: 1));
      await tester.pumpAndSettle();
      expect(bold().on, isTrue);
      final data = tester.semanticsOf(button('Bold'));
      expect(data.value, 'On');
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      final mono = tester.monoAt(button('Bold'));
      final icon = tester.widget<MonoIcon>(find.descendant(of: button('Bold'), matching: find.byType(MonoIcon)));
      expect(icon.color, mono.color.fgStrong);
    });

    testWidgets(
      'rich-text-editor/not-available rich-text-editor/inline-code rich-text-editor/code-block: not available',
      (tester) async {
        final values = <String>[];
        final moments = await tester.pumpMono(
          MonoRichTextEditor(label: 'Text', initialValue: '`a`', onChanged: values.add),
          around: computer,
        );
        await toText(tester);
        await selectAll(tester);
        expect(tester.widget<EditorButton>(button('Bold')).onPressed, isNull);
        expect(tester.widget<EditorButton>(button('Inline code')).onPressed, isNotNull);
        final fade = tester.widget<Opacity>(find.descendant(of: button('Bold'), matching: find.byType(Opacity)).last);
        expect(fade.opacity, tester.monoAt(button('Bold')).opacity.disabled);
        moments.clear();
        await tester.click(button('Bold'));
        await tester.pumpAndSettle();
        expect(values, isEmpty);
        expect(moments, isEmpty);
        // The arrow keys also go to a button that is not available.
        await press(tester, LogicalKeyboardKey.escape);
        await press(tester, LogicalKeyboardKey.home);
        expect(tester.widget<EditorButton>(button('Undo')).focusNode!.hasFocus, isTrue);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(tester.widget<EditorButton>(button('Redo')).focusNode!.hasFocus, isTrue);
      },
    );

    testWidgets('rich-text-editor/overflow: a narrow toolbar puts the history in a menu, then it scrolls', (
      tester,
    ) async {
      final values = <String>[];
      final moments = await tester.pumpMono(
        Align(
          child: SizedBox(
            width: 280,
            child: MonoRichTextEditor(label: 'Text', onChanged: values.add),
          ),
        ),
        around: computer,
      );
      expect(button('Undo'), findsNothing);
      await toText(tester);
      await tester.type('a');
      await tester.click(button('More'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      await tester.pictureOfWindow('rich-text-editor-more');
      moments.clear();
      await tester.click(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(values.last, '');
      expect(moments, [moment(MonoMoment.select, 'menu'), moment(MonoMoment.close, 'menu')]);
      expect(textNode(tester).hasFocus, isTrue);
      expect(find.text('Undo'), findsNothing);
      // The next letter goes to the text, at the caret of before.
      await tester.type('b');
      expect(values.last, 'b');

      // The keyboard: from the text to More, to Redo and Undo, and back to the text.
      await press(tester, LogicalKeyboardKey.escape);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Redo'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(values.last, '');
      expect(textNode(tester).hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Redo'), findsNothing);
      expect(textNode(tester).hasFocus, isFalse, reason: 'Escape closes the menu, and the button gets the focus');
      await toText(tester);

      await press(tester, LogicalKeyboardKey.escape);
      await press(tester, LogicalKeyboardKey.end);
      final bar = tester.getRect(find.byType(EditorToolbar)), last = tester.getRect(button('Code block'));
      expect(bar.left <= last.left && bar.right >= last.right, isTrue);
    });

    testWidgets('rich-text-editor/tooltip: with a mouse, the tooltip has the name and the key', (tester) async {
      await tester.pumpMono(const MonoRichTextEditor(label: 'Text'), around: computer);
      await tester.hover(button('Bold'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final tip = tester.widget<NameTip>(find.descendant(of: button('Bold'), matching: find.byType(NameTip)));
      expect((tip.text, tip.keys), ('Bold', 'Ctrl+B'));
      expect(find.text('Bold'), findsOneWidget);
      expect(find.textContaining('Ctrl+B'), findsOneWidget);
      expect(tester.semanticsOf(button('Bold')).label, 'Bold');
    }, variant: computers);

    testWidgets('rich-text-editor/keyboard-toolbar: on a tablet, the toolbar is above the on-screen keyboard', (
      tester,
    ) async {
      const field = Padding(
        padding: EdgeInsets.only(top: 700),
        child: MonoRichTextEditor(label: 'Text', initialValue: 'a\n\nb\n\nc\n\nd\n\ne\n\nf'),
      );
      Widget page() => const SingleChildScrollView(child: Column(children: [field, SizedBox(height: 900)]));
      await tester.pumpMono(page(), around: tablet);
      await toText(tester);
      expect(tester.getRect(find.byType(EditorToolbar)).top, lessThan(tester.getRect(editorText).top));
      await tester.pumpMono(page(), around: tablet.copyWith(keyboard: 400));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(EditorToolbar)).bottom, 1112 - 400);
      expect(tester.getSize(find.byType(EditorToolbar)).height, 52);
      await tester.pictureOfWindow('rich-text-editor-keyboard');
      // rich-text-editor/caret: the line with the caret is above the toolbar.
      final caret = tester.prose.localToGlobal(tester.editor.caretLine.bottomLeft).dy;
      expect(caret, lessThanOrEqualTo(1112 - 400 - 52));
      // A press on a button above the keyboard keeps the focus.
      await tester.tap(button('Bold'));
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isTrue);
      await tester.pumpMono(page(), around: tablet);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(EditorToolbar)).top, lessThan(tester.getRect(editorText).top));
    });

    testWidgets('rich-text-editor/keyboard-toolbar: the buttons above the keyboard are not below the camera', (
      tester,
    ) async {
      const around = Around(size: Windows.landscape, keyboard: 200, padding: EdgeInsets.symmetric(horizontal: 47));
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const MonoRichTextEditor(label: 'Text', initialValue: 'one'),
          around: around.copyWith(direction: direction),
        );
        await toText(tester);
        expect(tester.getRect(find.byType(EditorToolbar)).bottom, 390 - 200);
        final first = tester.getRect(button('Bold'));
        expect((first.left >= 47, first.right <= 844 - 47), (true, true), reason: '$direction');
      }
    });

    testWidgets('rich-text-editor/escape: Escape goes to the toolbar, and Tab goes past the text one time', (
      tester,
    ) async {
      await tester.pumpMono(
        Column(
          children: [
            const MonoRichTextEditor(label: 'Text', initialValue: '- a\n- b'),
            MonoButton(onPressed: () {}, child: const Text('Save')),
          ],
        ),
        around: computer,
      );
      await toText(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(tester.semanticsOf(find.byType(ProseText)).hint, contains('Escape'));
      await press(tester, LogicalKeyboardKey.escape);
      expect(textNode(tester).hasFocus, isFalse);
      await tester.tab();
      expect(Focus.of(tester.element(find.text('Save'))).hasFocus, isTrue);
      await tester.tab(back: true);
      expect(textNode(tester).hasFocus, isTrue);
    });
  });

  group('the feedback', () {
    testWidgets('rich-text-editor/moment: a press on a format, and on the history', (tester) async {
      final moments = await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: 'a'),
        around: tablet,
      );
      await toText(tester);
      await selectAll(tester);
      moments.clear();
      await tester.tap(button('Bold'));
      await tester.tap(button('Bold'));
      await tester.pumpAndSettle();
      await tester.tap(button('Undo'));
      expect(moments, [
        moment(MonoMoment.select, 'rich-text-editor', variant: 'on'),
        moment(MonoMoment.select, 'rich-text-editor', variant: 'off'),
        moment(MonoMoment.press, 'rich-text-editor'),
      ]);
    });

    testWidgets('rich-text-editor/moment-typing rich-text-editor/no-direct-feedback: the keys give no moment', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      final moments = await tester.pumpMono(const MonoRichTextEditor(label: 'Text'), around: computer);
      await toText(tester);
      moments.clear();
      calls.clear();
      await tester.type('**a** b\n- c');
      await press(tester, LogicalKeyboardKey.keyB, control: true);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      await press(tester, LogicalKeyboardKey.home, control: true);
      await tester.longPress(editorText);
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
      expect(calls.where((name) => name.startsWith('Haptic') || name.startsWith('SystemSound')), isEmpty);
    });

    testWidgets('rich-text-editor/announce: a screen reader hears the change of a format', (tester) async {
      await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: 'a'),
        around: tablet,
      );
      await toText(tester);
      await selectAll(tester);
      await tester.tap(button('Bold'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.spoken(), contains('Bold on'));
      await tester.tap(button('Bulleted list'));
      await tester.tap(button('Bulleted list'));
      await tester.pump(const Duration(milliseconds: 1050));
      expect(tester.spoken(), contains('Bulleted list on'), reason: 'it waits until the first message ends');
      await tester.pump(const Duration(milliseconds: 1050));
      expect(tester.spoken(), contains('Bulleted list off'));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets(
      'rich-text-editor/count rich-text-editor/limit rich-text-editor/no-cut: a long text stays and is not valid',
      (tester) async {
        MonoRichTextEditorDetail? detail;
        final values = <String>[];
        await tester.pumpMono(
          Column(
            children: [
              MonoRichTextEditor(
                label: 'Text',
                limit: 3,
                initialValue: '**ab**',
                onChanged: values.add,
                onDetailChanged: (next) => detail = next,
              ),
              MonoButton(onPressed: () {}, child: const Text('Save')),
            ],
          ),
          around: tablet,
        );
        expect(find.text('2 of 3 characters'), findsOneWidget);
        await toText(tester);
        await tester.type('cdefg');
        await tester.pump(const Duration(seconds: 1));
        expect(values.last, '**abcdefg**');
        expect(detail, const MonoRichTextEditorDetail(count: 7, overLimit: true));
        expect(find.text('7 of 3 characters'), findsOneWidget);
        expect(colorOf(tester, '7 of 3'), tester.monoAt(editorText).color.dangerText);
        expect(tester.semanticsOf(find.byType(ProseText)).validationResult, SemanticsValidationResult.invalid);
        expect(tester.widget<FieldFrame>(find.byType(FieldFrame)).error, isNull, reason: 'the user is in the text');
        textNode(tester).unfocus();
        await tester.pumpAndSettle();
        expect(tester.widget<FieldFrame>(find.byType(FieldFrame)).error, contains('4'));
        expect(findField(tester, find.byType(MonoRichTextEditor)).check(), isFalse);
        await toText(tester);
        await tester.erase(4);
        await tester.pumpAndSettle();
        expect(tester.widget<FieldFrame>(find.byType(FieldFrame)).error, isNull);
      },
    );

    testWidgets('rich-text-editor/limit: the app always knows if its text is too long', (tester) async {
      final calls = <Object>[];
      Widget page({String? value, int limit = 4, String initialValue = 'one two'}) => MonoRichTextEditor(
        label: 'Text',
        value: value,
        initialValue: initialValue,
        limit: limit,
        onChanged: calls.add,
        onDetailChanged: calls.add,
      );
      const isLong = MonoRichTextEditorDetail(count: 7, overLimit: true);
      const isShort = MonoRichTextEditorDetail(count: 3, overLimit: false);

      // The first text, and a new limit.
      await tester.pumpMono(page(), around: tablet);
      expect(calls, [isLong]);
      calls.clear();
      await tester.pumpMono(page(limit: 7), around: tablet);
      await tester.pump();
      expect(calls, [const MonoRichTextEditorDetail(count: 7, overLimit: false)]);
      calls.clear();
      await tester.pumpMono(page(limit: 7), around: tablet);
      await tester.pump();
      expect(calls, isEmpty, reason: 'nothing changed');

      // A text of the app.
      await tester.pumpMono(page(value: 'one two'), around: tablet);
      await tester.pump();
      expect(calls, [isLong]);
      calls.clear();
      await tester.pumpMono(page(value: '**one**'), around: tablet);
      await tester.pump();
      expect(calls, [isShort]);
      calls.clear();

      // A reset, directly after the text.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page(initialValue: 'one'), around: tablet);
      expect(calls, [isShort]);
      await toText(tester);
      calls.clear();
      await tester.type('xyz');
      expect(calls.skip(4), ['onexyz', const MonoRichTextEditorDetail(count: 6, overLimit: true)]);
      calls.clear();
      findField(tester, find.byType(MonoRichTextEditor)).reset();
      expect(calls, ['one', isShort]);
      calls.clear();
      await tester.pumpAndSettle();
      expect(calls, isEmpty);

      // An empty text at the start is not news.
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(page(initialValue: ''), around: tablet);
      expect(calls, isEmpty);
    });

    testWidgets('rich-text-editor/limit: after a reset of the text of the app, the app knows that it is not too long', (
      tester,
    ) async {
      var value = 'one';
      final details = <MonoRichTextEditorDetail>[];
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => MonoRichTextEditor(
            label: 'Text',
            value: value,
            limit: 4,
            onChanged: (next) => setState(() => value = next),
            // An app that builds again with the state gets no error.
            onDetailChanged: (next) => setState(() => details.add(next)),
          ),
        ),
        around: tablet,
      );
      await toText(tester);
      await tester.type('xyz');
      await tester.pumpAndSettle();
      expect(details.last.overLimit, isTrue);
      findField(tester, find.byType(MonoRichTextEditor)).reset();
      await tester.pumpAndSettle();
      expect(value, 'one');
      expect(details.last, const MonoRichTextEditorDetail(count: 3, overLimit: false));
      expect(details, hasLength(5), reason: 'one for each new state');
    });

    testWidgets('rich-text-editor/error rich-text-editor/moment: a new error waits until the focus leaves the field', (
      tester,
    ) async {
      Widget page(String? error) => MonoRichTextEditor(label: 'Text', help: 'Help', error: error);
      await tester.pumpMono(page(null), around: tablet);
      await toText(tester);
      await tester.type('a');
      final moments = await tester.pumpMono(page('Too short'), around: tablet);
      expect(find.text('Too short'), findsNothing);
      expect(find.text('Help'), findsOneWidget);
      moments.clear();
      textNode(tester).unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Too short'), findsOneWidget);
      expect(find.text('Help'), findsNothing);
      expect(colorOf(tester, 'Too short'), tester.monoAt(editorText).color.dangerText);
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.error, 'rich-text-editor')]);
    });

    testWidgets('rich-text-editor/press: an error waits for the end of the press that leaves the field', (
      tester,
    ) async {
      var saves = 0;
      await tester.pumpMono(
        Column(
          children: [
            const MonoRichTextEditor(label: 'Text', limit: 1),
            MonoButton(onPressed: () => saves++, child: const Text('Save')),
          ],
        ),
        around: computer,
      );
      await toText(tester);
      await tester.type('abc');
      await tester.pumpAndSettle();
      final place = tester.getRect(find.byType(MonoButton));
      final gesture = await tester.startGesture(place.center, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isFalse);
      expect(tester.getRect(find.byType(MonoButton)), place);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(saves, 1);
      expect(tester.getRect(find.byType(MonoButton)).top, greaterThan(place.top));
      expect(tester.widget<FieldFrame>(find.byType(FieldFrame)).error, isNotNull);
    });
  });

  testWidgets('rich-text-editor/name: a screen reader also reads the word optional', (tester) async {
    for (final around in [computer, tablet, const Around()]) {
      for (final (word, spoken) in [(null, 'Notes (optional)'), ('(not necessary)', 'Notes (not necessary)')]) {
        await tester.pumpMono(
          MonoRichTextEditor(label: 'Notes', optional: true, optionalLabel: word),
          around: around,
        );
        expect(tester.spoken().where((text) => text.contains(spoken)), hasLength(1), reason: '${tester.spoken()}');
      }
    }
  });

  group('the states', () {
    testWidgets('rich-text-editor/disabled: the user cannot change the text', (tester) async {
      await tester.pumpMono(
        const MonoRichTextEditor(
          label: 'Text',
          help: 'Help',
          enabled: false,
          disabledReason: 'Publish first.',
          initialValue: 'a',
        ),
        around: tablet,
      );
      expect(find.text('Publish first.'), findsOneWidget);
      expect(find.text('Help'), findsNothing);
      final mono = tester.monoAt(editorText);
      final fade = tester.widget<Opacity>(find.ancestor(of: editorText, matching: find.byType(Opacity)).first);
      expect(fade.opacity, mono.opacity.disabled);
      await tester.tap(editorText);
      await tester.tap(button('Bold'), warnIfMissed: false);
      await tester.tab();
      expect(textNode(tester).hasFocus, isFalse);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(tester.semanticsOf(find.byType(ProseText)).hint, contains('Publish first.'));
    });

    testWidgets('rich-text-editor/read-only: no toolbar, and the user can select and copy the text', (tester) async {
      await tester.pumpMono(
        Column(
          children: [
            const MonoRichTextEditor(label: 'Text', readOnly: true, initialValue: 'one'),
            MonoButton(onPressed: () {}, child: const Text('Save')),
          ],
        ),
      );
      expect(find.byType(EditorToolbar), findsNothing);
      await tester.tab();
      expect(textNode(tester).hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.keyA, control: true);
      expect(tester.editor.selection, const TextSelection(baseOffset: 0, extentOffset: 3));
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.tab();
      expect(textNode(tester).hasFocus, isFalse);
    }, variant: computers);

    testWidgets('rich-text-editor/read-only rich-text-editor/moment: an error of a read-only field gives no moment', (
      tester,
    ) async {
      Widget page({required bool readOnly}) =>
          MonoRichTextEditor(label: 'Text', initialValue: 'one', readOnly: readOnly, error: 'Wrong');
      expect(await tester.pumpMono(page(readOnly: true), around: tablet), isEmpty);
      expect(find.text('Wrong'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(await tester.pumpMono(page(readOnly: false), around: tablet), [
        moment(MonoMoment.error, 'rich-text-editor'),
      ]);
    });

    testWidgets('rich-text-editor/form: the form gets the Markdown, and a reset removes the history', (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: const MonoRichTextEditor(label: 'Text', name: 'text', initialValue: 'a'),
        ),
        around: tablet,
      );
      await toText(tester);
      await selectAll(tester);
      await tester.tap(button('Bold'));
      await tester.pumpAndSettle();
      expect(form.values, {'text': '**a**'});
      form.reset();
      await tester.pumpAndSettle();
      expect(form.values, {'text': 'a'});
      expect(tester.widget<EditorButton>(button('Undo')).onPressed, isNull);
      expect(find.text('1 character'), findsOneWidget);
    });

    testWidgets('rich-text-editor/layout-change: a new width keeps the text and the focus', (tester) async {
      const field = MonoRichTextEditor(label: 'Text');
      await tester.pumpMono(field, around: tablet);
      await toText(tester);
      await tester.type('abc');
      await tester.pumpMono(field);
      await tester.pumpAndSettle();
      expect(textNode(tester).hasFocus, isTrue);
      await tester.type('d');
      expect(tester.editor.model.markdown, 'abcd');
      textNode(tester).unfocus();
      await tester.pumpAndSettle();
      expect(editorText, findsNothing);
      expect(tester.widget<ProseText>(find.byType(ProseText)).document.text, 'abcd');
      await tester.pumpMono(field, around: tablet);
      await tester.pumpAndSettle();
      expect(tester.editor.model.markdown, 'abcd');
    });

    testWidgets('a value of the app replaces the text, and a late one does not', (tester) async {
      Widget page(String value) => MonoRichTextEditor(label: 'Text', value: value, limit: 3);
      await tester.pumpMono(page('a'), around: tablet);
      await tester.pumpMono(page('abcd'), around: tablet);
      expect(find.text('4 of 3 characters'), findsOneWidget);
      expect(tester.widget<FieldFrame>(find.byType(FieldFrame)).error, isNotNull);
      await toText(tester);
      await tester.type('e');
      await tester.type('f');
      await tester.pumpMono(page('abcde'), around: tablet);
      expect(tester.editor.model.markdown, 'abcdef');
    });

    testWidgets('an older text of the app is a late answer for two seconds, and then a new text', (tester) async {
      // The app keeps the text for its Save, and does not build again for each letter.
      Widget page(String value) => MonoRichTextEditor(label: 'Text', value: value, onChanged: (_) {});
      await tester.pumpMono(page(''), around: tablet);
      await toText(tester);
      await tester.type('ab');
      await tester.pump(const Duration(seconds: 1));
      await tester.type('c');
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpMono(page('a'), around: tablet);
      await tester.pumpAndSettle();
      expect(tester.remote.text, 'abc', reason: 'the user typed more in the time between');

      // A button of the app, some time after the last letter.
      await tester.type('d');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpMono(page('ab'), around: tablet);
      await tester.pumpAndSettle();
      expect(tester.remote.text, 'ab');
      expect(findField(tester, find.byType(MonoRichTextEditor)).formValue, 'ab');

      // The same when the user left the field.
      await tester.type('cd');
      textNode(tester).unfocus();
      await tester.pump();
      await tester.pumpMono(page('abc'), around: tablet);
      await tester.pumpAndSettle();
      expect(find.text('3 characters'), findsOneWidget);
    });
  });

  group('the focus', () {
    testWidgets('the caret stays when the user goes to a different app and comes back', (tester) async {
      await tester.pumpMono(
        const MonoRichTextEditor(label: 'Text', initialValue: 'one two three'),
        around: computer,
      );
      await toText(tester);
      tester.editor.select(const TextSelection(baseOffset: 4, extentOffset: 7));
      await tester.pumpAndSettle();
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
      }
      expect(textNode(tester).hasFocus, isTrue);
      expect(tester.editor.selection, const TextSelection(baseOffset: 4, extentOffset: 7));
    }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS}));

    testWidgets('the caret stays when the focus goes to the next control and back, and shows only with the focus', (
      tester,
    ) async {
      await tester.pumpMono(
        Column(
          children: [
            const MonoRichTextEditor(label: 'Text', initialValue: 'one **two** three'),
            MonoButton(onPressed: () {}, child: const Text('Save')),
          ],
        ),
        around: computer,
      );
      await toText(tester);
      tester.editor.select(const TextSelection(baseOffset: 4, extentOffset: 7));
      await tester.pumpAndSettle();
      Color? fill() => tester.widget<ProseText>(find.byType(ProseText)).selectionFill;
      expect(fill(), isNotNull);
      expect(find.text('Bold, Paragraph'), findsOneWidget, reason: 'the footer tells the formats of the selection');
      await tester.tab();
      expect(textNode(tester).hasFocus, isFalse);
      expect(fill(), isNull);
      expect(find.text('Bold, Paragraph'), findsNothing);
      await tester.tab(back: true);
      expect(textNode(tester).hasFocus, isTrue);
      expect(tester.editor.selection, const TextSelection(baseOffset: 4, extentOffset: 7));
      expect(fill(), isNotNull);
    }, variant: computers);
  });

  group('the menu at the selection', () {
    Finder menu() => find.byWidgetPredicate((widget) => widget is EditorButton && !widget.canRequestFocus);

    Future<void> open(WidgetTester tester, {Around around = computer}) async {
      await tester.pumpMono(
        const Padding(
          padding: EdgeInsetsDirectional.only(start: 300, top: 200),
          child: MonoRichTextEditor(label: 'Text', initialValue: 'one two three'),
        ),
        around: around,
      );
      await tester.hover(editorText);
      await toText(tester);
    }

    Future<void> drag(WidgetTester tester, {PointerDeviceKind kind = PointerDeviceKind.mouse}) async {
      Offset at(int place) => tester.prose.localToGlobal(tester.prose.caretAt(TextPosition(offset: place)).center);
      final gesture = await tester.startGesture(at(4), kind: kind);
      await gesture.moveTo(at(5));
      await gesture.moveTo(at(7));
      await tester.pump();
      await gesture.up();
      await tester.pump();
    }

    testWidgets('rich-text-editor/selection-menu: it shows above the selection after 150 ms', (tester) async {
      await open(tester);
      await drag(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(menu(), findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(menu(), findsNWidgets(4));
      final area = tester.editor.touch.selectedArea!;
      final first = tester.getRect(menu().first), last = tester.getRect(menu().last);
      expect((first.left + last.right) / 2, closeTo(area.center.dx, 1));
      expect(first.bottom, closeTo(area.top - 8 - 4, 1));
      await tester.click(menu().first);
      await tester.pumpAndSettle();
      expect(tester.editor.model.markdown, 'one **two** three');
      expect(menu(), findsNWidgets(4), reason: 'the menu stays at the same text');
      await tester.pictureOfWindow('rich-text-editor-selection');
      expect(textNode(tester).hasFocus, isTrue);
    }, variant: computers);

    testWidgets('rich-text-editor/selection-menu: the menu is not below the camera', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const Padding(
            padding: EdgeInsets.only(top: 100),
            child: MonoRichTextEditor(label: 'Text', initialValue: 'a two'),
          ),
          around: Around(
            size: Windows.landscape,
            direction: direction,
            padding: const EdgeInsets.symmetric(horizontal: 47),
          ),
        );
        if (direction == TextDirection.values.first) await tester.hover(editorText);
        await toText(tester);
        tester.editor.select(const TextSelection(baseOffset: 0, extentOffset: 1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(tester.getRect(menu().first).left, greaterThanOrEqualTo(47), reason: '$direction');
        expect(tester.getRect(menu().last).right, lessThanOrEqualTo(844 - 47), reason: '$direction');
      }
    }, variant: computers);

    testWidgets('rich-text-editor/selection-menu-close: typing, a scroll, Escape, and the end of the selection', (
      tester,
    ) async {
      await open(tester);
      final ends = <String, Future<void> Function()>{
        'typing': () => tester.type('x'),
        'Escape': () => press(tester, LogicalKeyboardKey.escape),
        'the selection': () => press(tester, LogicalKeyboardKey.arrowRight),
        'the focus': () async => textNode(tester).unfocus(),
      };
      for (final MapEntry(key: name, value: end) in ends.entries) {
        await toText(tester);
        tester.editor.select(const TextSelection.collapsed(offset: 0));
        await tester.pumpAndSettle();
        tester.editor.select(const TextSelection(baseOffset: 0, extentOffset: 3));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(menu(), findsNWidgets(4), reason: name);
        await end();
        await tester.pumpAndSettle();
        expect(menu(), findsNothing, reason: name);
        if (name != 'Escape') continue;
        expect(textNode(tester).hasFocus, isTrue, reason: 'the first Escape only closes the menu');
      }
    }, variant: computers);

    testWidgets('rich-text-editor/selection-menu-touch: a finger gets the edit menu of the system', (tester) async {
      await open(tester, around: tablet);
      await tester.longPressAt(tester.prose.localToGlobal(tester.prose.caretAt(const TextPosition(offset: 5)).center));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.editor.selection, const TextSelection(baseOffset: 4, extentOffset: 7));
      expect(menu(), findsNothing);
      expect(find.text('Copy'), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    for (final reduced in [false, true]) {
      testWidgets('rich-text-editor/motion: the menu fades${reduced ? ', and does not move' : ''}', (tester) async {
        await open(tester, around: computer.copyWith(reducedMotion: reduced));
        tester.editor.select(const TextSelection(baseOffset: 0, extentOffset: 3));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 151));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final early = tester.getRect(menu().first);
        final fade = tester.widget<Opacity>(find.ancestor(of: menu().first, matching: find.byType(Opacity)).first);
        expect(fade.opacity, inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
        final end = tester.getRect(menu().first);
        reduced ? expect(early, end) : expect(early.top, greaterThan(end.top));
      }, variant: computers);
    }
  });

  testWidgets('rich-text-editor/caret: in a surface, the line of the caret is above the toolbar, and the page stays', (
    tester,
  ) async {
    Widget page() => Column(
      children: [
        const Text('The page'),
        Builder(
          builder: (context) => MonoButton(
            onPressed: () => showMonoSheet<void>(
              context: context,
              title: 'Edit the article',
              builder: (_) => const MonoRichTextEditor(label: 'Text', initialValue: 'one'),
            ),
            child: const Text('Edit'),
          ),
        ),
      ],
    );
    await tester.pumpMono(page(), around: tablet);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await toText(tester);
    final place = tester.getRect(find.text('The page'));
    await tester.pumpMono(page(), around: tablet.copyWith(keyboard: 300));
    await tester.pumpAndSettle();
    await tester.type([for (var i = 0; i < 30; i++) '\nline $i'].join());
    await tester.pumpAndSettle();
    final toolbar = tester.getRect(find.byType(EditorToolbar));
    expect(toolbar.bottom, 1112 - 300);
    final line = tester.prose.localToGlobal(tester.editor.caretLine.bottomLeft).dy;
    expect(line, lessThanOrEqualTo(toolbar.top));
    expect(line, greaterThan(tester.getRect(find.text('Edit the article')).bottom));
    expect(tester.getRect(find.text('The page')), place);
    // A press on the toolbar is not a press out of the sheet.
    await tester.tap(button('Bulleted list'));
    await tester.pumpAndSettle();
    expect(textNode(tester).hasFocus, isTrue);
    expect(tester.editor.model.markdown, endsWith('- line 29'));
    await tester.pictureOfWindow('rich-text-editor-sheet');
  });

  testWidgets('the end of the field with an open menu, a waiting error, and a press gives no error', (tester) async {
    await tester.pumpMono(
      const MonoRichTextEditor(label: 'Text', initialValue: 'one', limit: 1),
      around: computer,
    );
    await tester.hover(editorText);
    await toText(tester);
    tester.editor.selectAll();
    await tester.pump(const Duration(milliseconds: 160));
    final gesture = await tester.startGesture(const Offset(5, 5), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.pumpMono(const SizedBox(), around: computer);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(AnchoredSurface), findsNothing);
  });
}
