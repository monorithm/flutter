import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_text.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/toolbar.dart';

import '../../common/common_tests.dart';
import 'typing.dart';

void main() {
  final values = <String>[];
  setUp(values.clear);

  Widget page({String text = 'one', String label = 'Description', int? limit, String? error, bool enabled = true}) =>
      Column(
        children: [
          MonoRichTextEditor(
            label: label,
            help: 'Tell the buyer about the size.',
            placeholder: 'Write a description',
            initialValue: text,
            limit: limit,
            error: error,
            enabled: enabled,
            onChanged: values.add,
          ),
          MonoButton(onPressed: () {}, child: const Text('Save')),
        ],
      );

  final screen = find.byType(EditorText);
  final field = find.byType(MonoRichTextEditor);

  Future<List<MonoMomentEvent>> open(WidgetTester tester, {Widget? child, Around around = const Around()}) async {
    final moments = await tester.pumpMono(child ?? page(), around: around);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(screen, findsOneWidget);
    return moments;
  }

  const longLabel = 'Description of the article for the buyers';

  /// Cancel and Done are fully in the window, and the label is not below them.
  void expectHeader(WidgetTester tester, Around around, {String label = 'Description'}) {
    final [cancel, done] = [
      for (final name in ['Cancel', 'Done'])
        tester.getRect(find.ancestor(of: find.text(name), matching: find.byType(Pressable)).first),
    ];
    final window = Rect.fromLTWH(
      around.padding.left,
      0,
      around.size.width - around.padding.horizontal,
      around.size.height - around.keyboard,
    );
    final name = tester.getRect(find.text(label).last);
    for (final part in [cancel, done, name]) {
      expect(window.expandToInclude(part), window, reason: '$part $around');
    }
    expect(
      [cancel.overlaps(done), cancel.overlaps(name), done.overlaps(name)],
      [false, false, false],
      reason: '$around',
    );
  }

  sizeTests(
    'rich-text-editor full screen',
    {
      'a text': (_) => page(text: 'one\n\n- two\n\n```\nthree\n```', limit: 10),
      'a long label': (_) => page(label: longLabel),
    },
    examine: (tester, name, around) async {
      if (around.size.width >= 768) return;
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(screen, findsOneWidget);
      expect(tester.takeException(), isNull);
      expectHeader(tester, around, label: name == 'a text' ? 'Description' : longLabel);
    },
  );

  testWidgets('rich-text-editor/screen: Cancel and Done are in the window with each text size and each label', (
    tester,
  ) async {
    for (final (size, textSize) in [
      (Windows.narrow, 1.0),
      (Windows.narrow, 1.3),
      (Windows.narrow, 1.5),
      (Windows.narrow, 2.0),
      (Windows.narrow, 3.0),
      (const Size(360, 800), 1.5),
      (const Size(360, 800), 2.0),
      (Windows.phone, 2.0),
    ]) {
      for (final direction in TextDirection.values) {
        for (final label in ['Text', 'Description', longLabel]) {
          final around = Around(size: size, textSize: textSize, direction: direction);
          await tester.pumpWidget(const SizedBox());
          await open(
            tester,
            child: page(label: label),
            around: around,
          );
          expect(tester.takeException(), isNull, reason: '$label $around');
          expectHeader(tester, around, label: label);
        }
      }
    }
  });

  testWidgets('rich-text-editor/screen: a label that fits is in the center of the window, on one line', (tester) async {
    await open(tester);
    final label = tester.getRect(find.text('Description').last);
    expect(label.center.dx, moreOrLessEquals(Windows.phone.width / 2, epsilon: 0.5));
    expect(label.center.dy, moreOrLessEquals(tester.getCenter(find.text('Cancel')).dy, epsilon: 0.5));
    final header = tester.getRect(find.byType(DecoratedBox).hitTestable().first);
    expect(header.top, 0);
    expect(tester.getTopLeft(screen).dy, 52, reason: 'the height of the header');
  });

  testWidgets('rich-text-editor/screen: a tap on the field opens the editor, with the toolbar above the keyboard', (
    tester,
  ) async {
    final moments = await tester.pumpMono(page(text: '**one**'));
    expect(screen, findsNothing);
    expect(find.byType(EditorToolbar), findsNothing);
    expect(find.text('3 characters'), findsOneWidget);
    final data = tester.semanticsOf(find.descendant(of: field, matching: find.byType(ProseText)));
    expect(data.label, 'Edit Description');
    expect(data.value, 'one');
    expect(data.flagsCollection.isButton, isTrue);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(moments, [moment(MonoMoment.open, 'rich-text-editor')]);
    await tester.pumpMono(page(text: '**one**'), around: const Around(keyboard: 300));
    await tester.pumpAndSettle();
    final height = Windows.phone.height;
    expect(tester.getRect(find.byType(EditorToolbar)).bottom, height - 300);
    expect(tester.getRect(find.text('Cancel')).left, lessThan(tester.getRect(find.text('Done')).left));
    final names = [for (final element in find.byType(EditorButton).evaluate()) (element.widget as EditorButton).name];
    expect(names.first, 'Bold');
    expect(names.skip(8), ['Undo', 'Redo']);
    // The toolbar scrolls: its last button is out of the window.
    expect(tester.getRect(find.byType(EditorButton).last).left, greaterThan(Windows.phone.width));
    expect(tester.getSize(find.byType(EditorButton).first), const Size.square(44));
    await tester.pictureOfWindow('rich-text-editor-screen');
  });

  testWidgets('rich-text-editor/screen app-shell/safe-area: in landscape, no part of the editor is below the camera', (
    tester,
  ) async {
    const camera = EdgeInsets.symmetric(horizontal: 48);
    for (final direction in TextDirection.values) {
      final around = Around(size: const Size(740, 360), direction: direction, padding: camera);
      await tester.pumpWidget(const SizedBox());
      await open(tester, child: page(limit: 10), around: around);
      expectHeader(tester, around);
      final first = tester.getRect(find.byType(EditorButton).first);
      final count = tester.getRect(find.text('3 of 10 characters').last);
      for (final part in [tester.getRect(find.byType(ProseText).last), count, first]) {
        expect(part.left, greaterThanOrEqualTo(48), reason: '$direction');
        expect(part.right, lessThanOrEqualTo(740 - 48), reason: '$direction');
      }
      // The fill goes to the edge.
      expect(tester.getSize(find.byType(EditorToolbar)).width, 740);
    }
  });

  testWidgets('rich-text-editor/screen: the full-screen editor is a part of the field for the focus', (tester) async {
    final focus = <bool>[], node = FocusNode();
    addTearDown(node.dispose);
    final child = Column(
      children: [
        MonoRichTextEditor(label: 'Description', initialValue: 'one', onFocusChange: focus.add),
        Focus(focusNode: node, child: const SizedBox(height: 10)),
      ],
    );
    await open(tester, child: child);
    expect(focus, [true]);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect((screen.evaluate().length, focus.join(' ')), (0, 'true'));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(focus, [true, false]);
  });

  testWidgets('rich-text-editor/draft: Done gives the draft to the field, and Cancel keeps the text of before', (
    tester,
  ) async {
    final moments = await open(tester);
    await tester.type(' two');
    await tester.pumpAndSettle();
    expect(values, isEmpty, reason: 'the text is a draft');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(values, ['one two']);
    expect(screen, findsNothing);
    expect(tester.widget<ProseText>(find.byType(ProseText)).document.text, 'one two');
    expect(moments.last, moment(MonoMoment.close, 'rich-text-editor'));

    // With no change, the text of the app stays as it is.
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((values.length, screen.evaluate().length), (1, 0));

    // With a change, the editor asks first.
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.type(' three');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.pictureOfWindow('rich-text-editor-discard');
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(screen, findsNothing);
    expect(values, ['one two']);
  });

  testWidgets('rich-text-editor/draft: Back and Escape do not close an editor with a change', (tester) async {
    await open(tester);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(screen, findsNothing);

    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.type('x');
    await tester.pumpAndSettle();
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(screen, findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsNothing);
    expect(tester.editor.model.markdown, 'onex');
    expect(tester.widget<EditorText>(screen).focusNode.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(screen, findsOneWidget);
    expect(tester.widget<EditorText>(screen).focusNode.hasFocus, isFalse, reason: 'the focus is in the toolbar');
    // The change goes back to the text of before: there is nothing to lose.
    await tester.tap(screen);
    await tester.pumpAndSettle();
    tester.editor.undo();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(screen, findsNothing);
  });

  testWidgets('rich-text-editor/screen-focus: the text gets the focus and the keyboard, and the field gets it back', (
    tester,
  ) async {
    await open(tester);
    expect(tester.widget<EditorText>(screen).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.editor.selection.extentOffset, 3);
    // The page behind is not available: Tab stays in the editor.
    for (var i = 0; i < 6; i++) {
      await tester.tab();
      expect(Focus.of(tester.element(find.text('Save'))).hasFocus, isFalse);
    }
    expect(tester.spoken().where((text) => text.contains('Save')), isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorWidgetOfExactType<MonoRichTextEditor>(), isNotNull);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('rich-text-editor/name rich-text-editor/escape: the text box has the label, the help, and the keys', (
    tester,
  ) async {
    await open(tester, child: page(error: 'Too short', limit: 10));
    final data = tester.semanticsOf(find.descendant(of: screen, matching: find.byType(ProseText)));
    expect(data.label, 'Description');
    expect(data.hint, allOf(contains('Too short'), contains('3 of 10 characters'), isNot(contains('Escape'))));
    expect(data.validationResult, SemanticsValidationResult.invalid);
    // A phone with no keyboard has no Escape key.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(tester.semanticsOf(find.descendant(of: screen, matching: find.byType(ProseText))).hint, contains('Escape'));
  });

  testWidgets('rich-text-editor/caret: the line of the caret stays above the toolbar and the keyboard', (tester) async {
    final long = [for (var i = 0; i < 60; i++) 'line $i'].join('\n\n');
    await open(tester, child: page(text: long));
    await tester.pumpMono(page(text: long), around: const Around(keyboard: 300));
    await tester.pumpAndSettle();
    double bottom() => tester.prose.localToGlobal(tester.editor.caretLine.bottomLeft).dy;
    expect(bottom(), lessThanOrEqualTo(tester.getRect(find.byType(EditorToolbar)).top));
    await tester.type('\na\nb');
    await tester.pumpAndSettle();
    expect(bottom(), lessThanOrEqualTo(tester.getRect(find.byType(EditorToolbar)).top));
    expect(bottom(), greaterThan(tester.getRect(screen).top));
  });

  testWidgets('rich-text-editor/layout-change: a wide window keeps the draft', (tester) async {
    await open(tester);
    await tester.type('x');
    await tester.pumpMono(page(), around: const Around(size: Size(1000, 800)));
    await tester.pumpAndSettle();
    expect(tester.editor.model.markdown, 'onex');
    expect(tester.widget<EditorText>(screen).focusNode.hasFocus, isTrue);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(values, ['onex']);
    expect(find.byType(EditorToolbar), findsOneWidget, reason: 'the field has its toolbar now');
    expect(tester.editor.model.markdown, 'onex');
  });

  testWidgets('rich-text-editor/limit: a text that is too long shows its error after the editor closes', (
    tester,
  ) async {
    await open(tester, child: page(limit: 3));
    await tester.type('x');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('4 of 3 characters'), findsOneWidget);
    expect(find.text('1 character over the limit'), findsOneWidget);
  });

  group('the state of the full-screen text box', () {
    SemanticsData box(WidgetTester tester) =>
        tester.semanticsOf(find.descendant(of: screen, matching: find.byType(ProseText)));

    testWidgets('rich-text-editor/limit: the text box follows the draft, not the text of before', (tester) async {
      await open(tester, child: page(text: 'one two', limit: 4));
      expect(box(tester).hint, contains('3 characters over the limit'));
      expect(box(tester).validationResult, SemanticsValidationResult.invalid);
      await tester.erase(1);
      await tester.pump();
      expect(box(tester).hint, contains('2 characters over the limit'));
      await tester.erase(3);
      await tester.pump();
      expect(box(tester).hint, isNot(contains('over the limit')));
      expect(box(tester).hint, contains('Tell the buyer about the size.'));
      expect(box(tester).validationResult, SemanticsValidationResult.none);
      await tester.type('xyz');
      await tester.pump();
      expect(box(tester).hint, contains('2 characters over the limit'));
      expect(box(tester).validationResult, SemanticsValidationResult.invalid);
    });

    testWidgets('rich-text-editor/limit: an error of the form goes away with the first change of the draft', (
      tester,
    ) async {
      await tester.pumpMono(
        MonoRichTextEditor(
          label: 'Text',
          initialValue: 'one two',
          limit: 4,
          validator: (value) => value.contains('two') ? 'No numbers' : null,
        ),
      );
      expect(findField(tester, field).check(), isFalse);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(box(tester).hint, contains('No numbers'));
      await tester.erase(1);
      await tester.pump();
      expect(box(tester).hint, isNot(contains('No numbers')));
      expect(box(tester).hint, contains('2 characters over the limit'));
      await tester.erase(2);
      await tester.pump();
      expect(box(tester).validationResult, SemanticsValidationResult.none);
    });

    testWidgets('rich-text-editor/name: the text box tells its name and the error of the app one time', (tester) async {
      await open(
        tester,
        child: const MonoRichTextEditor(
          label: 'Text',
          semanticLabel: 'Text of the article',
          initialValue: 'one',
          help: 'Help',
          error: 'Write more',
          isRequired: true,
        ),
      );
      expect(box(tester).label, 'Text of the article, Required');
      expect(box(tester).hint, 'Not valid, Write more');
      expect('Not valid'.allMatches(box(tester).hint), hasLength(1), reason: box(tester).hint);
      // The error of the app stays until the app removes it.
      await tester.type('x');
      await tester.pump();
      expect(box(tester).hint, 'Not valid, Write more');
    });

    testWidgets('rich-text-editor/name: the name of an optional text has the word optional', (tester) async {
      await open(
        tester,
        child: const MonoRichTextEditor(label: 'Text', optional: true, help: 'Help'),
      );
      expect(box(tester).label, 'Text (optional)');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpMono(const SizedBox());
      await open(
        tester,
        child: const MonoRichTextEditor(
          label: 'Text',
          semanticLabel: 'Text of the article',
          optional: true,
          optionalLabel: '(you can add it later)',
        ),
      );
      expect(box(tester).label, 'Text of the article (you can add it later)');
    });

    testWidgets('rich-text-editor/limit: a screen reader hears one time that the text is too long', (tester) async {
      int said() => tester.spoken().where((text) => text.endsWith('over the limit')).length;
      Future<void> wait() async {
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }

      // The text was too long before: the text box tells it when it gets the focus.
      await open(tester, child: page(text: 'one two', limit: 4));
      await tester.type('x');
      await tester.pump(const Duration(milliseconds: 100));
      expect(said(), 0);
      await wait();

      // A text that becomes too long in the editor, and that goes to the field.
      await tester.erase(5);
      await tester.type('ab');
      await tester.pump(const Duration(milliseconds: 100));
      expect(said(), 1);
      await wait();
      await tester.tap(find.text('Done'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(values.last, 'oneab');
      expect(said(), 0);
      await wait();
    });
  });

  testWidgets('rich-text-editor/count: the count follows the app and a reset', (tester) async {
    Widget page(String value) => MonoRichTextEditor(label: 'Text', value: value);
    await tester.pumpMono(page('a'));
    await tester.pumpMono(page('**abc**'));
    expect(find.text('3 characters'), findsOneWidget);
    await tester.pumpMono(const MonoRichTextEditor(label: 'Text', initialValue: 'ab', key: ValueKey(1)));
    await open(
      tester,
      child: const MonoRichTextEditor(label: 'Text', initialValue: 'ab', key: ValueKey(1)),
    );
    await tester.type('c');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('3 characters'), findsOneWidget);
    findField(tester, field).reset();
    await tester.pumpAndSettle();
    expect(find.text('2 characters'), findsOneWidget);
  });

  testWidgets('rich-text-editor/disabled: a disabled field of a phone does not open', (tester) async {
    await tester.pumpMono(page(enabled: false));
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(screen, findsNothing);
  });

  testWidgets(
    'rich-text-editor/limit rich-text-editor/form: on a phone, the form does not send a text that is too long',
    (tester) async {
      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: const MonoRichTextEditor(label: 'Text', name: 'text', limit: 3, initialValue: 'abcd'),
        ),
      );
      expect(findField(tester, field).check(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('1 character over the limit'), findsOneWidget);
    },
  );

  testWidgets(
    'rich-text-editor/layout-change: a reset after a change to the phone layout removes the count and the error',
    (tester) async {
      const text = MonoRichTextEditor(label: 'Text', limit: 3);
      await tester.pumpMono(text, around: const Around(size: Size(1024, 768)));
      await tester.pumpMono(text, around: const Around(size: Size(744, 1133)));
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.type('abcde');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('5 of 3 characters'), findsOneWidget);
      expect(find.text('2 characters over the limit'), findsOneWidget);
      findField(tester, field).reset();
      await tester.pumpAndSettle();
      expect(find.text('0 of 3 characters'), findsOneWidget);
      expect(find.textContaining('over the limit'), findsNothing);
    },
  );

  testWidgets('the editor has space for a line of text on a phone in landscape with the keyboard', (tester) async {
    for (final textSize in [1.0, 2.0]) {
      final around = Around(size: const Size(667, 375), keyboard: 200, textSize: textSize);
      await tester.pumpMono(page(), around: around);
      await tester.tap(field, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final caret = tester.prose.localToGlobal(tester.editor.caretLine.topLeft).dy;
      expect(caret, greaterThanOrEqualTo(tester.getRect(screen).top), reason: '$textSize');
      expect(caret, lessThan(tester.getRect(find.byType(EditorToolbar)).top), reason: '$textSize');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('rich-text-editor/caret: in a wide phone window with the keyboard, the page scrolls to the line', (
    tester,
  ) async {
    Widget child() => SingleChildScrollView(
      child: Column(
        children: [
          page(text: 'one\n\ntwo'),
          const SizedBox(height: 600),
        ],
      ),
    );
    await tester.pumpMono(child(), around: const Around(size: Windows.landscape));
    tester.widget<EditorText>(screen).focusNode.requestFocus();
    await tester.pumpAndSettle();
    await tester.pumpMono(child(), around: const Around(size: Windows.landscape, keyboard: 200));
    await tester.pumpAndSettle();
    final line = tester.prose.localToGlobal(tester.editor.caretLine.topLeft).dy;
    expect(line, greaterThanOrEqualTo(0));
    final toolbar = tester.getRect(find.byType(EditorToolbar));
    expect(toolbar.bottom, 190);
    expect(line + tester.editor.caretLine.height, lessThanOrEqualTo(toolbar.top));
  });

  for (final reduced in [false, true]) {
    testWidgets('rich-text-editor/motion: the editor only fades${reduced ? ' with reduced motion' : ''}', (
      tester,
    ) async {
      await tester.pumpMono(page(), around: Around(reducedMotion: reduced));
      await tester.tap(field);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: screen, matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, inExclusiveRange(0, 1));
      final early = tester.getRect(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Cancel')), early);
      // The app removes the field while the editor is open.
      await tester.pumpMono(const SizedBox(), around: Around(reducedMotion: reduced));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
