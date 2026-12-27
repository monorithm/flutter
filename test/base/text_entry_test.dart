import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/text_selection.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  late TextEditingController text;
  late FocusNode node;

  setUp(() {
    text = TextEditingController();
    node = FocusNode();
  });

  tearDown(() {
    text.dispose();
    node.dispose();
  });

  Widget entry({
    bool enabled = true,
    bool readOnly = false,
    bool obscure = false,
    bool autocorrect = true,
    int? maxLines = 1,
    String? placeholder,
    List<TextInputFormatter>? formatters,
    Iterable<String>? hints,
    String Function(String)? copyText,
    Widget Function(BuildContext, Widget)? frame,
  }) => SizedBox(
    width: 300,
    child: TextEntry(
      controller: text,
      focusNode: node,
      enabled: enabled,
      readOnly: readOnly,
      obscureText: obscure,
      autocorrect: autocorrect,
      maxLines: maxLines,
      placeholder: placeholder,
      inputFormatters: formatters,
      autofillHints: hints,
      copyText: copyText,
      frame: frame,
    ),
  );

  EditableTextState editable(WidgetTester tester) => tester.state<EditableTextState>(find.byType(EditableText));

  /// The place of the character [offset] on the screen.
  Offset at(WidgetTester tester, int offset) {
    final render = editable(tester).renderEditable;
    final caret = render.getLocalRectForCaret(TextPosition(offset: offset));
    return render.localToGlobal(caret.center);
  }

  List<String> clipboard(WidgetTester tester, {String paste = ''}) {
    final copies = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copies.add((call.arguments as Map)['text'] as String);
      if (call.method == 'Clipboard.getData') return {'text': paste};
      if (call.method == 'Clipboard.hasStrings') return {'value': true};
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return copies;
  }

  const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  const android = TargetPlatformVariant({TargetPlatform.android});
  const iphone = TargetPlatformVariant({TargetPlatform.iOS});
  const computers = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux});
  const mac = TargetPlatformVariant({TargetPlatform.macOS});

  Finder handles() => find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter.runtimeType.toString() == '_HandlePainter',
  );

  testWidgets('a long press selects a word, and shows the handles and the menu', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(entry());
    await tester.longPressAt(at(tester, 6));
    await tester.pumpAndSettle();
    expect(text.selection.textInside(text.text), 'second');
    expect(find.byType(TextMenu), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(handles(), findsNWidgets(2));
  }, variant: android);

  testWidgets('a double tap selects a word on each phone', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(entry());
    await tester.tapAt(at(tester, 6));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(tester, 6));
    await tester.pumpAndSettle();
    expect(text.selection.textInside(text.text), 'second');
    expect(handles(), findsNWidgets(2));
    expect(find.byType(TextMenu), findsOneWidget);
  }, variant: phones);

  testWidgets('a drag of a handle makes the selection larger', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(entry());
    await tester.longPressAt(at(tester, 6));
    await tester.pumpAndSettle();
    final end = tester.getCenter(handles().last);
    final gesture = await tester.startGesture(end);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(at(tester, 14) - at(tester, 10) + const Offset(2, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(1, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(text.selection.start, 4);
    expect(text.selection.end, greaterThan(12));
  }, variant: android);

  testWidgets('the magnifier shows during a long press and stays in the window', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(entry());
    final gesture = await tester.startGesture(at(tester, 1));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(4, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EntryMagnifier), findsOneWidget);
    final lens = tester.getRect(find.byType(RawMagnifier));
    expect((Offset.zero & Windows.phone).contains(lens.topLeft), isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(EntryMagnifier), findsNothing);
  }, variant: phones);

  testWidgets('a tap with a mouse shows no handle, and the second button opens a list of actions', (tester) async {
    text.text = 'one second three';
    clipboard(tester);
    await tester.pumpMono(
      entry(),
      around: const Around(density: MonoDensity.pointer, size: Windows.desktop),
    );
    await tester.tapAt(at(tester, 6), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(handles(), findsNothing);
    await tester.tapAt(at(tester, 13), buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byType(TextMenu), findsOneWidget);
    final paste = tester.getTopLeft(find.text('Paste'));
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      // A Mac selects the word below the pointer.
      expect(text.selection.textInside(text.text), 'three');
      expect(tester.getTopLeft(find.text('Copy')).dx, paste.dx);
      return;
    }
    expect(paste.dx, tester.getTopLeft(find.text('Select all')).dx, reason: 'The actions are one below the other');
    await tester.tap(find.text('Select all'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(text.selection.textInside(text.text), 'one second three');
  }, variant: computers);

  testWidgets('each action of the menu has a name and the size of a target', (tester) async {
    text.text = 'one second three';
    clipboard(tester);
    await tester.pumpMono(entry());
    await tester.longPressAt(at(tester, 6));
    await tester.pumpAndSettle();
    for (final name in ['Cut', 'Copy', 'Paste', 'Share']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    final side = tester.monoAt(find.byType(TextEntry)).size.targetMin;
    for (final name in ['Cut', 'Copy', 'Paste']) {
      final node = tester.getSemantics(find.text(name));
      expect(node.rect.height, greaterThanOrEqualTo(side));
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    }
  }, variant: android);

  testWidgets('the menu stays in a narrow window with a large text, also in right-to-left', (tester) async {
    text.text = 'one second three';
    clipboard(tester);
    await tester.pumpMono(
      entry(),
      around: const Around(size: Windows.narrow, textSize: 2, direction: TextDirection.rtl),
    );
    await tester.longPressAt(at(tester, 6));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final menu = tester.getRect(find.descendant(of: find.byType(TextMenu), matching: find.byType(DecoratedBox)).first);
    expect(menu.left, greaterThanOrEqualTo(0));
    expect(menu.right, lessThanOrEqualTo(Windows.narrow.width));
  }, variant: android);

  testWidgets('paste, cut, and undo operate with the keyboard', (tester) async {
    final copies = clipboard(tester, paste: 'new ');
    text.text = 'one two';
    await tester.pumpMono(entry());
    node.requestFocus();
    await tester.pumpAndSettle();
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    await tester.pump(const Duration(seconds: 1));
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump(const Duration(seconds: 1));
    }

    await press(LogicalKeyboardKey.keyX);
    expect(copies, ['one']);
    expect(text.text, ' two');
    await press(LogicalKeyboardKey.keyV);
    expect(text.text, 'new  two');
    await press(LogicalKeyboardKey.keyZ);
    expect(text.text, ' two');
    await press(LogicalKeyboardKey.keyZ);
    expect(text.text, 'one two');
  }, variant: mac);

  testWidgets('a copy can have a different text than the screen', (tester) async {
    final copies = clipboard(tester);
    text.text = '\u22125.00';
    await tester.pumpMono(entry(copyText: (value) => value.replaceAll('\u2212', '-')));
    node.requestFocus();
    await tester.pumpAndSettle();
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pump();
    Actions.invoke(node.context!, CopySelectionTextIntent.copy);
    await tester.pump();
    expect(copies.last, '-5.00');
    copies.clear();
    editable(tester).showToolbar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cut'));
    await tester.pump();
    expect(copies.last, '-5.00');
    expect(text.text, isEmpty);
  });

  testWidgets('a password goes to no clipboard and to no memory of the keyboard', (tester) async {
    final copies = clipboard(tester);
    text.text = 'secret';
    await tester.pumpMono(entry(obscure: true));
    node.requestFocus();
    await tester.pumpAndSettle();
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 6);
    editable(tester).copySelection(SelectionChangedCause.keyboard);
    await tester.pump();
    expect(copies, isEmpty);
    expect(tester.testTextInput.setClientArgs!['enableIMEPersonalizedLearning'], isFalse);
    expect(tester.testTextInput.setClientArgs!['obscureText'], isTrue);
  });

  testWidgets('a composition of an Asian keyboard stays, with its underline', (tester) async {
    final changes = <String>[];
    await tester.pumpMono(entry());
    node.requestFocus();
    await tester.pumpAndSettle();
    text.addListener(() => changes.add(text.text));
    for (final (value, composing) in [
      ('\u306b', const TextRange(start: 0, end: 1)),
      ('\u306b\u307b', const TextRange(start: 0, end: 2)),
      ('\u65e5\u672c', TextRange.empty),
    ]) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
          composing: composing,
        ),
      );
      await tester.pump();
      expect(text.value.composing, composing, reason: 'No part of the entry changes the composition');
    }
    expect(changes.last, '\u65e5\u672c');
  });

  testWidgets('an accent of a dead key replaces its letter', (tester) async {
    await tester.pumpMono(entry());
    node.requestFocus();
    await tester.pumpAndSettle();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '\u00b4',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      ),
    );
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(text: '\u00e9', selection: TextSelection.collapsed(offset: 1)),
    );
    await tester.pump();
    expect(text.text, '\u00e9');
  });

  testWidgets('the entry never stops autofill, and tells the meaning of the text', (tester) async {
    await tester.pumpMono(entry());
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.setClientArgs!['autofill'], isNotNull);
    await tester.pumpMono(entry(hints: const [AutofillHints.email]));
    expect(editable(tester).widget.autofillHints, [AutofillHints.email]);
  });

  testWidgets('a name or a code gets no correction and no smart quotes', (tester) async {
    await tester.pumpMono(entry(autocorrect: false));
    expect(editable(tester).widget.smartQuotesType, SmartQuotesType.disabled);
    expect(editable(tester).widget.smartDashesType, SmartDashesType.disabled);
    expect(editable(tester).widget.autocorrect, isFalse);
  });

  testWidgets('the direction comes from the text, and the start side from the layout', (tester) async {
    await tester.pumpMono(
      entry(placeholder: 'Name'),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(editable(tester).widget.textDirection, TextDirection.rtl);
    text.text = 'Sam';
    await tester.pump();
    expect(editable(tester).widget.textDirection, TextDirection.ltr);
    expect(at(tester, 3).dx, moreOrLessEquals(tester.getRect(find.byType(TextEntry)).right, epsilon: 4));
    await tester.pumpMono(entry());
    text.text = '\u0633\u0627\u0645';
    await tester.pump();
    expect(editable(tester).widget.textDirection, TextDirection.rtl);
    expect(at(tester, 0).dx, lessThan(tester.getCenter(find.byType(TextEntry)).dx));
  });

  testWidgets('the text and the placeholder start at the same edge, also in right-to-left', (tester) async {
    for (final direction in TextDirection.values) {
      text.text = '';
      await tester.pumpMono(
        entry(placeholder: 'Sam'),
        around: Around(direction: direction),
      );
      final sample = tester.getRect(find.text('Sam'));
      text.text = 'Sam';
      await tester.pump();
      final isLtr = direction == TextDirection.ltr;
      final edge = at(tester, isLtr ? 0 : 3).dx;
      expect(edge, moreOrLessEquals(isLtr ? sample.left : sample.right, epsilon: 1.1), reason: '$direction');
    }
  });

  testWidgets('the placeholder shows only for an empty text, and is not a name', (tester) async {
    await tester.pumpMono(entry(placeholder: 'Your full name'));
    expect(find.text('Your full name'), findsOneWidget);
    expect(tester.spoken().join(), isNot(contains('Your full name')));
    await tester.enterText(find.byType(EditableText), 'S');
    await tester.pump();
    expect(find.text('Your full name'), findsNothing);
  });

  testWidgets('a text with more lines is as high as its placeholder, and a text with one line cuts it', (tester) async {
    const example = 'The name of a shop, a street, or a city, and then more words than one line has';
    for (final direction in TextDirection.values) {
      final heights = <int?, double>{};
      for (final lines in [1, null, 5]) {
        await tester.pumpMono(
          entry(placeholder: example, maxLines: lines),
          around: Around(direction: direction, textSize: 2),
        );
        final shown = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(example), matching: find.byType(RichText)),
        );
        heights[lines] = shown.size.height;
        expect(tester.getSize(find.byType(TextEntry)).height, shown.size.height, reason: '$direction $lines');
        if (lines != 1) expect(shown.size.height, shown.getMaxIntrinsicHeight(300), reason: '$direction $lines');
      }
      expect(heights[null], greaterThanOrEqualTo(3 * heights[1]!), reason: '$direction');
      expect(heights[5], heights[null], reason: '$direction');
    }
  });

  testWidgets('a disabled entry opens no keyboard, and keeps the focus that it has', (tester) async {
    text.text = 'Sam';
    await tester.pumpMono(entry());
    await tester.tap(find.byType(TextEntry));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.pumpMono(entry(enabled: false));
    expect(node.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.pumpMono(entry());
    expect(tester.testTextInput.isVisible, isTrue, reason: 'The user continues at the same place');
  });

  testWidgets('a read-only entry permits a copy and no change', (tester) async {
    final copies = clipboard(tester);
    text.text = 'Sam';
    await tester.pumpMono(entry(readOnly: true));
    await tester.longPressAt(at(tester, 1));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Cut'), findsNothing);
    expect(find.text('Paste'), findsNothing);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copies, ['Sam']);
  }, variant: phones);

  testWidgets('a press in the frame puts the caret in the text', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(
      entry(
        frame: (context, child) => Padding(padding: const EdgeInsets.all(30), child: child),
      ),
    );
    await tester.tapAt(tester.getTopLeft(find.byType(TextEntry)) + const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    expect(text.selection.baseOffset, 0);
  }, variant: android);

  testWidgets('a press on a computer out of the text removes the focus, and a finger does not', (tester) async {
    await tester.pumpMono(entry());
    node.requestFocus();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20), kind: PointerDeviceKind.touch);
    await tester.pump();
    expect(node.hasFocus, isTrue);
    await tester.tapAt(const Offset(20, 20), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(node.hasFocus, isFalse);
  }, variant: phones);

  testWidgets('the text field ends in the middle of a selection', (tester) async {
    text.text = 'one second three';
    await tester.pumpMono(entry());
    final gesture = await tester.startGesture(at(tester, 6));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpMono(const SizedBox());
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextMenu), findsNothing);
  }, variant: phones);

  testWidgets('on an iPhone, the system draws the menu of a text that the user can change', (tester) async {
    text.text = 'one second three';
    Future<void> show({String Function(String)? copyText}) => tester.pumpMono(
      entry(copyText: copyText),
      builder: (context, page) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(supportsShowingSystemContextMenu: true), child: page!),
    );
    await show();
    await tester.tapAt(at(tester, 6));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(tester, 6));
    await tester.pumpAndSettle();
    expect(find.byType(SystemContextMenu), findsOneWidget);
    expect(find.byType(TextMenu), findsNothing);
    editable(tester).hideToolbar();
    await show(copyText: (value) => value);
    editable(tester).showToolbar();
    await tester.pumpAndSettle();
    expect(find.byType(TextMenu), findsOneWidget, reason: 'The system copies the text of the screen');
  }, variant: iphone);
}
