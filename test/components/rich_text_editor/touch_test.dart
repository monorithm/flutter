import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/text_selection.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/editor_text.dart';

import '../../common/common_tests.dart';
import 'typing.dart';

const android = TargetPlatformVariant({TargetPlatform.android});
const iphone = TargetPlatformVariant({TargetPlatform.iOS});
const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

void main() {
  const tablet = Around(size: Size(834, 1112));

  Future<void> open(WidgetTester tester, String text, {bool readOnly = false, Around around = tablet}) =>
      tester.pumpMono(
        Padding(
          padding: const EdgeInsets.all(100),
          child: MonoRichTextEditor(label: 'Text', initialValue: text, readOnly: readOnly),
        ),
        around: around,
      );

  Offset place(WidgetTester tester, int at) =>
      tester.prose.localToGlobal(tester.prose.caretAt(TextPosition(offset: at)).center);

  Future<void> tapAt(WidgetTester tester, Offset point) async {
    await tester.tapAt(point);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
  }

  final handles = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && '${widget.painter.runtimeType}' == '_HandlePainter',
    description: 'a handle',
  );

  (int, int) selection(WidgetTester tester) => (tester.editor.selection.start, tester.editor.selection.end);

  testWidgets('a tap puts the caret and opens the keyboard: at the exact place on Android', (tester) async {
    await open(tester, 'one two three');
    await tapAt(tester, place(tester, 5));
    expect(selection(tester), (5, 5));
    expect(tester.testTextInput.isVisible, isTrue);
    expect(handles, findsOneWidget);
    await tester.type('x');
    expect(handles, findsNothing);
  }, variant: android);

  testWidgets('a tap puts the caret at the edge of a word on an iPhone, and a second tap opens the menu', (
    tester,
  ) async {
    await open(tester, 'one two three');
    await tapAt(tester, place(tester, 10));
    expect(selection(tester), (8, 8));
    expect(handles, findsNothing);
    expect(find.byType(TextMenu), findsNothing);
    await tapAt(tester, place(tester, 10));
    expect(find.byType(TextMenu), findsOneWidget);
    await tapAt(tester, place(tester, 10));
    expect(find.byType(TextMenu), findsNothing);
  }, variant: iphone);

  testWidgets('a double tap selects a word, with two handles and the edit menu', (tester) async {
    await open(tester, 'one **two** three');
    await tester.tapAt(place(tester, 5));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(place(tester, 5));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(selection(tester), (4, 7));
    expect(handles, findsNWidgets(2));
    expect(find.text('Cut'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    await tester.pictureOfWindow('rich-text-editor-touch');
    await tester.tap(find.text('Cut'));
    await tester.pumpAndSettle();
    expect(tester.editor.model.markdown, 'one  three');
    expect(find.byType(TextMenu), findsNothing);
  }, variant: phones);

  testWidgets('a drag of a handle changes the selection over the blocks, and the two do not cross', (tester) async {
    await open(tester, 'one two\n\n- three\n\n> four');
    await tester.longPressAt(place(tester, 5));
    await tester.pumpAndSettle();
    expect(selection(tester), (4, 7));
    final end = tester.getCenter(handles.last);
    final grip = place(tester, 7) - end;
    final drag = await tester.startGesture(end);
    await tester.pump(const Duration(milliseconds: 100));
    await drag.moveTo(place(tester, 10) - grip);
    await tester.pump();
    await drag.moveTo(place(tester, 16) - grip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(selection(tester), (4, 16));
    expect(find.byType(EntryMagnifier), findsOneWidget);
    expect(find.byType(TextMenu), findsNothing);
    await drag.moveTo(place(tester, 1) - grip);
    await tester.pump();
    expect(selection(tester).$1, 4);
    expect(selection(tester).$2, greaterThan(4));
    await drag.moveTo(place(tester, 16) - grip);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.byType(EntryMagnifier), findsNothing);
    expect(find.byType(TextMenu), findsOneWidget);

    final start = tester.getCenter(handles.first);
    final startGrip = place(tester, 4) - start;
    final back = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 100));
    await back.moveTo(place(tester, 2) - startGrip);
    await tester.pump();
    await back.moveTo(place(tester, 1) - startGrip);
    await tester.pump();
    await back.up();
    await tester.pumpAndSettle();
    expect(selection(tester), (1, 16));
  }, variant: android);

  // One of the two blocks goes from right to left.
  for (final (name, value, end) in [
    ('from a paragraph to a text from right to left', 'one two\n\n- three four\n\n\u05d0\u05d1\u05d2 \u05d3\u05d4', 21),
    ('from a text from right to left to a paragraph', '\u05d0\u05d1\u05d2 \u05d3\u05d4\n\n- three four\n\none two', 20),
  ]) {
    testWidgets('on an iPhone, the dot of a selection $name is above its start and below its end', (tester) async {
      await open(tester, value);
      await tester.longPressAt(place(tester, 5));
      await tester.pumpAndSettle();
      final from = tester.getCenter(handles.last);
      final by = place(tester, end) - place(tester, selection(tester).$2);
      final drag = await tester.startGesture(from);
      for (var i = 0; i < 20; i++) {
        await drag.moveBy(by / 20);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(selection(tester).$1, 4);
      expect(selection(tester).$2, inInclusiveRange(end - 1, end + 1));

      Rect caret(int offset, TextAffinity affinity) {
        final box = tester.prose.caretAt(TextPosition(offset: offset, affinity: affinity));
        return box.shift(tester.prose.localToGlobal(Offset.zero));
      }

      final first = caret(selection(tester).$1, TextAffinity.downstream);
      final last = caret(selection(tester).$2, TextAffinity.upstream);
      final startHandle = tester.getRect(handles.first), endHandle = tester.getRect(handles.last);
      expect(startHandle.center.dx, moreOrLessEquals(first.left, epsilon: 1.5));
      expect(startHandle.top, moreOrLessEquals(first.top - 10, epsilon: 0.5));
      expect(startHandle.bottom, moreOrLessEquals(first.bottom, epsilon: 0.5));
      expect(endHandle.center.dx, moreOrLessEquals(last.left, epsilon: 1.5));
      expect(endHandle.top, moreOrLessEquals(last.top, epsilon: 0.5));
      expect(endHandle.bottom, moreOrLessEquals(last.bottom + 10, epsilon: 0.5));
    }, variant: iphone);
  }

  testWidgets('a long press selects a word, and a drag after it selects more', (tester) async {
    await open(tester, 'one two three four');
    final press = await tester.startGesture(place(tester, 5));
    await tester.pump(kLongPressTimeout + kPressTimeout);
    expect(selection(tester), (4, 7));
    await press.moveTo(place(tester, 10));
    await tester.pump();
    expect(selection(tester), (4, 13));
    await press.up();
    await tester.pumpAndSettle();
    expect(find.byType(TextMenu), findsOneWidget);
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(selection(tester), (0, 18));
    expect(find.text('Select all'), findsNothing);
  }, variant: android);

  testWidgets('a long press in a text with the focus moves the caret on an iPhone, with a magnifier', (tester) async {
    await open(tester, 'one two three four');
    await tapAt(tester, place(tester, 0));
    final press = await tester.startGesture(place(tester, 5));
    await tester.pump(kLongPressTimeout + kPressTimeout);
    await press.moveTo(place(tester, 9));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(selection(tester), (9, 9));
    expect(find.byType(EntryMagnifier), findsOneWidget);
    await press.up();
    await tester.pumpAndSettle();
    expect(find.byType(EntryMagnifier), findsNothing);
    expect(find.text('Paste'), findsOneWidget);
  }, variant: iphone);

  testWidgets('a drag of a handle at the edge scrolls the text', (tester) async {
    await open(
      tester,
      [for (var i = 0; i < 60; i++) 'line $i'].join('\n\n'),
      around: const Around(size: Size(834, 800)),
    );
    await tester.longPressAt(place(tester, 1));
    await tester.pumpAndSettle();
    final box = tester.editor.visibleBox;
    final drag = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(milliseconds: 100));
    await drag.moveTo(box.center);
    await tester.pump();
    await drag.moveTo(box.bottomCenter + const Offset(0, 30));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    final reached = selection(tester).$2;
    await drag.up();
    await tester.pumpAndSettle();
    expect(reached, greaterThan(150));
    // The handle of the start is out of the box: it does not show over the page.
    final start = tester.prose.localToGlobal(tester.prose.caretAt(const TextPosition(offset: 0)).bottomLeft);
    expect(start.dy, lessThan(box.top));
  }, variant: android);

  testWidgets('a vertical drag scrolls the text and keeps the caret', (tester) async {
    await open(
      tester,
      [for (var i = 0; i < 60; i++) 'line $i'].join('\n\n'),
      around: const Around(size: Size(834, 800)),
    );
    await tapAt(tester, place(tester, 3));
    final at = selection(tester);
    final before = tester.prose.localToGlobal(Offset.zero).dy;
    await tester.drag(find.byType(EditorText), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(tester.prose.localToGlobal(Offset.zero).dy, lessThan(before - 50));
    expect(selection(tester), at);
  }, variant: phones);

  testWidgets('a horizontal drag scrolls a wide code block, and typing shows the caret in it', (tester) async {
    final code = 'word ' * 60;
    await open(tester, '```\n${code}end\n```');
    final box = tester.prose;
    final first = box.caretAt(const TextPosition(offset: 0)).left;
    await tester.drag(find.byType(EditorText), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(box.caretAt(const TextPosition(offset: 0)).left, lessThan(first - 100));
    tester.editor
      ..focusText()
      ..select(TextSelection.collapsed(offset: code.length + 3));
    await tester.pumpAndSettle();
    expect(tester.editor.caretLine.left, inInclusiveRange(0, box.size.width));
    // A copy of the block after a change keeps the scroll.
    await tester.type('x');
    await tester.pumpAndSettle();
    expect(tester.editor.caretLine.left, inInclusiveRange(0, box.size.width));
  }, variant: phones);

  testWidgets('rich-text-editor/read-only: a finger can select and copy the text', (tester) async {
    await open(tester, 'one two', readOnly: true);
    await tester.longPressAt(place(tester, 5));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Cut'), findsNothing);
    expect(find.text('Paste'), findsNothing);
    expect(tester.testTextInput.hasAnyClients, isFalse);
  }, variant: phones);

  testWidgets('rich-text-editor/selection-menu-touch: an iPhone opens the menu of the system', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return call.method == 'Clipboard.hasStrings' ? {'value': true} : null;
    });
    tester.platformDispatcher.supportsShowingSystemContextMenu = true;
    addTearDown(tester.platformDispatcher.resetSupportsShowingSystemContextMenu);
    await open(tester, 'one **two six** three');
    await tester.longPressAt(place(tester, 5));
    await tester.pumpAndSettle();
    tester.editor.select(const TextSelection(baseOffset: 4, extentOffset: 11));
    await tester.pumpAndSettle();
    final shown = calls.where((call) => call.method == 'ContextMenu.showSystemContextMenu');
    expect(shown, isNotEmpty);
    final items = (shown.last.arguments as Map)['items'] as List;
    expect([for (final item in items) (item as Map)['type']], ['custom', 'custom', 'paste', 'selectAll']);
    expect(find.byType(TextMenu), findsNothing);
    // The menu of the system copies through the editor, thus the formats stay.
    final copy = (items[1] as Map)['id'];
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.platform.name,
      SystemChannels.platform.codec.encodeMethodCall(MethodCall('ContextMenu.onPerformCustomAction', [0, copy])),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('Clipboard.setData'));
    expect(calls.map((call) => call.method), contains('ContextMenu.hideSystemContextMenu'));
    // Without the menu, the same words come from a suggestion of the keyboard: they get the formats at the caret.
    await tester.pump(const Duration(seconds: 1));
    await tester.send(17, 17, 'two six');
    expect(tester.editor.model.markdown, 'one **two six** threetwo six');
    await tester.erase(7);

    // Paste of the system comes as a text of the input method, when the menu closes.
    Future<void> openMenu() async {
      final before = shown.length;
      tester.editor.touch.showMenu();
      await tester.pumpAndSettle();
      expect(shown.length, greaterThan(before));
    }

    Future<void> systemHides() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.platform.name,
        SystemChannels.platform.codec.encodeMethodCall(const MethodCall('ContextMenu.onDismissSystemContextMenu')),
        (_) {},
      );
    }

    await openMenu();
    await systemHides();
    expect(tester.editor.touch.hasMenu, isFalse);
    await tester.send(17, 17, 'two six');
    expect(tester.editor.model.markdown, 'one **two six** three**two six**');
    await tester.erase(7);
    // Some versions of the system give the text first.
    await openMenu();
    await tester.send(17, 17, 'two six');
    expect(tester.editor.model.markdown, 'one **two six** three**two six**');
    await tester.erase(7);
    // A different text has no format.
    await openMenu();
    await tester.send(17, 17, 'two seven');
    expect(tester.editor.model.markdown, 'one **two six** threetwo seven');
  }, variant: iphone);

  testWidgets('when the system takes the finger away, the text and the selection stop, and the magnifier goes away', (
    tester,
  ) async {
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    for (final isLongPress in [true, false]) {
      // On an iPhone, the scroll area of a long text takes the drag, and the caret stays.
      final lines = isLongPress || isAndroid ? 60 : 1;
      await open(tester, [for (var i = 0; i < lines; i++) 'line $i of the text'].join('\n\n'));
      if (!isLongPress) await tapAt(tester, place(tester, 0));
      final finger = await tester.startGesture(place(tester, isLongPress ? 5 : 0));
      if (isLongPress) await tester.pump(const Duration(milliseconds: 700));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(6, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(EntryMagnifier), findsOneWidget);
      // At the edge, a long text scrolls while the finger stays.
      await finger.moveTo(tester.editor.visibleBox.bottomCenter + const Offset(0, 30));
      final scroll = Scrollable.of(tester.editor.textContext).position;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      if (lines > 1) expect(scroll.pixels, greaterThan(0));
      await finger.cancel();
      await tester.pump(const Duration(milliseconds: 300));
      final (stopped, selected) = (scroll.pixels, selection(tester));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(scroll.pixels, closeTo(stopped, 1), reason: 'long press: $isLongPress');
      expect(selection(tester), selected);
      expect(find.byType(EntryMagnifier), findsNothing);
      await tester.pumpMono(const SizedBox());
    }
  }, variant: phones);

  testWidgets('the edit menu of a mouse opens at the pointer', (tester) async {
    await open(tester, 'one two three');
    await tester.tapAt(place(tester, 5), buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsNothing);
    expect(tester.widget<EditorText>(find.byType(EditorText)).focusNode.hasFocus, isTrue);
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('the end of the editor during a drag of a handle gives no error', (tester) async {
    await open(tester, 'one two three');
    await tester.longPressAt(place(tester, 5));
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(milliseconds: 100));
    await drag.moveBy(const Offset(30, 0));
    await tester.pump();
    await tester.pumpMono(const SizedBox(), around: tablet);
    await drag.up();
    await tester.pumpAndSettle();
    expect(handles, findsNothing);
  }, variant: phones);

  group('in a lazy list, while its row is out of view:', () {
    late ScrollController scroll;
    setUp(() => scroll = ScrollController());
    tearDown(() => scroll.dispose());

    Widget page() => ListView.builder(
      controller: scroll,
      itemCount: 40,
      itemBuilder: (_, index) => index == 1
          ? const MonoRichTextEditor(label: 'Text', initialValue: 'one two three\n\nfour')
          : const SizedBox(height: 100),
    );

    /// Opens the page with the caret in the first word, and scrolls away from the editor.
    Future<void> openAway(WidgetTester tester, {int taps = 1}) async {
      await tester.pumpMono(page(), around: tablet, alignment: null);
      for (var i = 0; i < taps; i++) {
        await tester.tapAt(place(tester, 2));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      scroll.jumpTo(2500);
      await tester.pumpAndSettle();
    }

    testWidgets('typing and the keys of the caret come back to the caret', (tester) async {
      await openAway(tester);
      final steps = <String, Future<void> Function()>{
        'typing': () => tester.type('x'),
        for (final key in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.pageDown, LogicalKeyboardKey.pageUp])
          key.keyLabel: () => tester.sendKeyEvent(key),
      };
      for (final MapEntry(key: name, value: step) in steps.entries) {
        scroll.jumpTo(2500);
        await tester.pumpAndSettle();
        await step();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
        final caret = tester.prose.localToGlobal(tester.prose.caretAt(tester.editor.selection.extent).topLeft);
        expect(caret.dy, inInclusiveRange(0, 1112), reason: name);
      }
    }, variant: android);

    testWidgets('the edit menu goes away when the window changes, and the list stays', (tester) async {
      await openAway(tester, taps: 2);
      expect(find.byType(TextMenu), findsOneWidget);
      await tester.pumpMono(page(), around: const Around(size: Size(1112, 834)), alignment: null);
      expect(tester.takeException(), isNull);
      expect(find.byType(TextMenu), findsNothing);
      expect(scroll.offset, 2500);
    }, variant: phones);
  });
}
