import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/text_selection.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';

import '../common/mono_tester.dart';

/// A word in Arabic, two times on two lines.
const _arabic = '\u0645\u0631\u062d\u0628\u0627 \u0645\u0631\u062d\u0628\u0627\n\u0645\u0631\u062d\u0628\u0627';

final Finder _handles = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && '${widget.painter.runtimeType}' == '_HandlePainter',
);

void main() {
  const iphone = TargetPlatformVariant({TargetPlatform.iOS});
  const android = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.fuchsia});
  const computers = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux});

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

  EditableTextState editable(WidgetTester tester) => tester.state<EditableTextState>(find.byType(EditableText));

  /// The parts of the selection on the screen, one for each line.
  List<Rect> selected(WidgetTester tester) {
    final render = editable(tester).renderEditable;
    return [
      for (final box in render.getBoxesForSelection(text.selection))
        box.toRect().shift(render.localToGlobal(Offset.zero)),
    ];
  }

  /// Shows [value] and selects it with a long press, then from [start] to its end.
  Future<void> select(WidgetTester tester, String value, {int start = 0, Around around = const Around()}) async {
    text.text = value;
    await tester.pumpMono(
      Center(
        child: SizedBox(
          width: 300,
          child: TextEntry(controller: text, focusNode: node, maxLines: 4),
        ),
      ),
      around: around,
    );
    final render = editable(tester).renderEditable;
    final caret = render.getLocalRectForCaret(TextPosition(offset: start + 1));
    await tester.longPressAt(render.localToGlobal(caret.center));
    await tester.pumpAndSettle();
    editable(tester).userUpdateTextEditingValue(
      text.value.copyWith(
        selection: TextSelection(baseOffset: start, extentOffset: value.length),
      ),
      SelectionChangedCause.drag,
    );
    await tester.pumpAndSettle();
  }

  for (final (name, value, around) in [
    ('a text', 'one two\nthree', const Around()),
    ('a text of 200 %', 'one two\nthree', const Around(textSize: 2)),
  ]) {
    testWidgets('on an iPhone, $name has a line with a dot: above the start, and below the end', (tester) async {
      await select(tester, value, around: around);
      expect(_handles, findsNWidgets(2));
      final lines = selected(tester);
      final start = tester.getRect(_handles.first), end = tester.getRect(_handles.last);
      expect(lines.first.bottom, lessThan(lines.last.bottom));

      // The start: the line goes along the first line of the text, and the dot of 10 px is above it.
      expect(start.width, 20);
      expect(start.center.dx, moreOrLessEquals(lines.first.left, epsilon: 1));
      expect(start.bottom, moreOrLessEquals(lines.first.bottom, epsilon: 1));
      expect(start.top, moreOrLessEquals(lines.first.top - 10, epsilon: 1));
      // The end: the dot is below the last line.
      expect(end.center.dx, moreOrLessEquals(lines.last.right, epsilon: 1));
      expect(end.top, moreOrLessEquals(lines.last.top, epsilon: 1));
      expect(end.bottom, moreOrLessEquals(lines.last.bottom + 10, epsilon: 1));

      final color = tester.element(find.byType(TextEntry)).mono.color.accent;
      expect(
        tester.renderObject(_handles.first),
        paints
          ..rect(rect: Rect.fromLTRB(9, 5, 11, start.height), color: color)
          ..circle(x: 10, y: 5, radius: 5, color: color),
      );
      expect(
        tester.renderObject(_handles.last),
        paints
          ..rect(rect: Rect.fromLTRB(9, 0, 11, end.height - 5), color: color)
          ..circle(x: 10, y: end.height - 5, radius: 5, color: color),
      );
    }, variant: iphone);
  }

  testWidgets('on an iPhone, the start of a text from right to left also has its dot above it', (tester) async {
    text.value = const TextEditingValue(
      text: _arabic,
      selection: TextSelection(baseOffset: 0, extentOffset: _arabic.length),
    );
    final entry = GlobalKey<EditableTextState>();
    final controls = EntrySelectionControls(directionOf: () => entry.currentState?.renderEditable.textDirection);
    await tester.pumpMono(
      EditableText(
        key: entry,
        controller: text,
        focusNode: node,
        autofocus: true,
        maxLines: 4,
        style: const TextStyle(fontFamily: 'Inter', height: 1.5),
        cursorColor: const Color.fromARGB(255, 0, 0, 0),
        backgroundCursorColor: const Color.fromARGB(255, 0, 0, 0),
        showSelectionHandles: true,
        selectionControls: controls,
        contextMenuBuilder: null,
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    await tester.pumpAndSettle();
    entry.currentState!.renderEditable.selectWordsInRange(from: Offset.zero, cause: SelectionChangedCause.longPress);
    entry.currentState!.userUpdateTextEditingValue(
      text.value.copyWith(selection: const TextSelection(baseOffset: 0, extentOffset: _arabic.length)),
      SelectionChangedCause.drag,
    );
    await tester.pumpAndSettle();
    final lines = selected(tester);
    final start = tester.getRect(_handles.first), end = tester.getRect(_handles.last);
    expect(start.center.dx, moreOrLessEquals(lines.first.right, epsilon: 1));
    expect(start.top, moreOrLessEquals(lines.first.top - 10, epsilon: 1));
    expect(start.bottom, moreOrLessEquals(lines.first.bottom, epsilon: 1));
    expect(end.center.dx, moreOrLessEquals(lines.last.left, epsilon: 1));
    expect(end.top, moreOrLessEquals(lines.last.top, epsilon: 1));
    expect(end.bottom, moreOrLessEquals(lines.last.bottom + 10, epsilon: 1));
  }, variant: iphone);

  testWidgets('on an iPhone, the two dots of a field from right to left are at the outer ends', (tester) async {
    await select(tester, _arabic, around: const Around(direction: TextDirection.rtl));
    final lines = selected(tester);
    expect(tester.getRect(_handles.first).center.dx, moreOrLessEquals(lines.first.right, epsilon: 1));
    expect(tester.getRect(_handles.first).top, moreOrLessEquals(lines.first.top - 10, epsilon: 1));
    expect(tester.getRect(_handles.last).bottom, moreOrLessEquals(lines.last.bottom + 10, epsilon: 1));
  }, variant: iphone);

  // A finger moves a small distance in each frame.
  Future<TextSelection> drag(WidgetTester tester, Offset from, Offset by) async {
    final finger = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(by / 20);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await tester.pumpAndSettle();
    return text.selection;
  }

  for (final distance in [0.0, 9.0, 20.0]) {
    testWidgets('on an iPhone, a finger drags each end from $distance px next to its line', (tester) async {
      await select(tester, 'one two three');
      final line = selected(tester).single;
      final shorter = await drag(tester, line.centerRight + Offset(distance, 0), const Offset(-50, 0));
      expect([shorter.start, shorter.end], [0, lessThan(13)]);
      final later = await drag(tester, line.centerLeft - Offset(distance, 0), const Offset(50, 0));
      expect([later.start, later.end], [greaterThan(0), shorter.end]);
    }, variant: iphone);
  }

  testWidgets('on an iPhone, a caret has no handle', (tester) async {
    await select(tester, 'one two');
    await tester.tapAt(selected(tester).single.centerRight + const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(text.selection.isCollapsed, isTrue);
    expect(_handles, findsNothing);
    final controls = EntrySelectionControls.instance;
    final context = tester.element(find.byType(TextEntry));
    expect(controls.buildHandle(context, TextSelectionHandleType.collapsed, 20), isA<SizedBox>());
  }, variant: iphone);

  testWidgets('on Android, the handles are drops below the text, also one below the caret', (tester) async {
    await select(tester, 'one two');
    final line = selected(tester).single;
    expect(
      tester.getRect(_handles.first),
      rectMoreOrLessEquals(line.bottomLeft - const Offset(20, 0) & const Size.square(20), epsilon: 1),
    );
    expect(tester.getRect(_handles.last), rectMoreOrLessEquals(line.bottomRight & const Size.square(20), epsilon: 1));
    expect(tester.renderObject(_handles.first), paints..rrect());
    await tester.tapAt(line.centerRight + const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(text.selection.isCollapsed, isTrue);
    expect(_handles, findsOneWidget);
  }, variant: android);

  testWidgets('on a computer, there is no handle and no target of a handle', (tester) async {
    expect(EntrySelectionControls.instance.getHandleSize(20), Size.zero);
  }, variant: computers);
}
