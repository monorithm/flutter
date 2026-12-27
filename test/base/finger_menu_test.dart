import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/finger_menu.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/text_selection.dart';

import '../common/common_tests.dart';

/// The menu of a text in a browser. The browser has a menu for the right click of a mouse, but no menu for a finger.
void main() {
  late TextEditingController text;
  late FocusNode node;

  setUp(() {
    browserOwnsMenu = true;
    text = TextEditingController(text: 'one second three');
    node = FocusNode();
  });

  tearDown(() {
    browserOwnsMenu = false;
    text.dispose();
    node.dispose();
  });

  const all = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });
  const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  final menu = find.byType(TextMenu);

  Widget entry() => SizedBox(
    width: 300,
    child: TextEntry(controller: text, focusNode: node),
  );

  EditableTextState editable(WidgetTester tester) => tester.state(find.byType(EditableText));

  Offset at(WidgetTester tester, int offset) {
    final render = editable(tester).renderEditable;
    return render.localToGlobal(render.getLocalRectForCaret(TextPosition(offset: offset)).center);
  }

  Future<void> hold(WidgetTester tester) async {
    await tester.longPressAt(at(tester, 6));
    await tester.pumpAndSettle();
  }

  Future<void> doubleTap(WidgetTester tester) async {
    await tester.tapAt(at(tester, 6));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(tester, 6));
    await tester.pumpAndSettle();
  }

  List<String> clipboard(WidgetTester tester) {
    final copies = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copies.add((call.arguments as Map)['text'] as String);
        if (call.method == 'Clipboard.getData') return {'text': 'new'};
        return call.method == 'Clipboard.hasStrings' ? {'value': true} : null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return copies;
  }

  testWidgets('a long press shows the menu, and each action does its work', (tester) async {
    final copies = clipboard(tester);
    await tester.pumpMono(entry());
    await hold(tester);
    // A browser has no Look Up, no Search Web, and no Share.
    expect(tester.widgetList<Text>(find.descendant(of: menu, matching: find.byType(Text))).map((label) => label.data), [
      'Cut',
      'Copy',
      'Paste',
      if (defaultTargetPlatform == TargetPlatform.android) 'Select all',
    ]);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copies, ['second']);
    expect(menu, findsNothing);

    await doubleTap(tester);
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(text.text, 'one new three');
    expect(menu, findsNothing);
  }, variant: phones);

  testWidgets('a double tap at the caret selects the word', (tester) async {
    clipboard(tester);
    await tester.pumpMono(entry());
    await tester.tapAt(at(tester, 6));
    await tester.pump(const Duration(seconds: 1));
    await doubleTap(tester);
    expect(text.selection.textInside(text.text), 'second');
    expect(menu, findsOneWidget);
  }, variant: phones);

  testWidgets('a double tap shows the menu, and a text from the keyboard closes it', (tester) async {
    clipboard(tester);
    await tester.pumpMono(entry());
    await doubleTap(tester);
    expect(text.selection.textInside(text.text), 'second');
    expect(menu, findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'other');
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  }, variant: phones);

  testWidgets('the second button of a mouse leaves the menu to the browser, also after a finger', (tester) async {
    clipboard(tester);
    await tester.pumpMono(entry());
    Future<void> rightClick() async {
      await tester.tapAt(at(tester, 6), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
    }

    await rightClick();
    await hold(tester);
    expect(menu, findsOneWidget);
    await rightClick();
    // The place of the right click is not the place of the next menu, and the menu does not cover the text.
    await hold(tester);
    final TextSelectionToolbarAnchors(:primaryAnchor, :secondaryAnchor) = tester.widget<TextMenu>(menu).anchors;
    final place = tester.getRect(find.byType(EditableText));
    expect((secondaryAnchor ?? primaryAnchor).dy, moreOrLessEquals(place.bottom, epsilon: 4));
  }, variant: all);

  testWidgets('a drag of a handle closes the menu, and the end of the drag opens it again', (tester) async {
    clipboard(tester);
    await tester.pumpMono(entry());
    await hold(tester);
    final handles = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter.runtimeType.toString() == '_HandlePainter',
    );
    final gesture = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(at(tester, 14) - at(tester, 10) + const Offset(2, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(1, 0));
    await tester.pump();
    expect(menu, findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(text.selection.end, greaterThan(12));
    expect(menu, findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Escape, a lost focus, and a removed text close the menu', (tester) async {
    clipboard(tester);
    await tester.pumpMono(entry());
    await hold(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(node.hasFocus, isTrue);

    await hold(tester);
    expect(menu, findsOneWidget);
    node.unfocus();
    await tester.pumpAndSettle();
    expect(menu, findsNothing);

    await hold(tester);
    expect(menu, findsOneWidget);
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  }, variant: phones);

  testWidgets('the menu moves with the text when the page scrolls, and it goes away with the text', (tester) async {
    clipboard(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      SizedBox(
        height: 400,
        child: SingleChildScrollView(
          controller: scroll,
          child: Column(children: [const SizedBox(height: 200), entry(), const SizedBox(height: 1500)]),
        ),
      ),
    );
    await hold(tester);
    final before = tester.widget<TextMenu>(menu).anchors.primaryAnchor;
    scroll.jumpTo(50);
    await tester.pumpAndSettle();
    expect(tester.widget<TextMenu>(menu).anchors.primaryAnchor, before - const Offset(0, 50));
    scroll.jumpTo(700);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
  }, variant: phones);
}
