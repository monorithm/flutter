import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';

import '../common/common_tests.dart';

void main() {
  Widget group({
    Axis? axis,
    Set<int> disabled = const {},
    int selected = -1,
    int count = 4,
    bool visits = false,
    bool returns = false,
    Set<int> gone = const {},
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Pressable(source: 'button', onPressed: () {}, builder: (context, state) => const Text('before')),
      RovingGroup(
        axis: axis,
        visitsDisabled: visits,
        returnsToSelected: returns,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              if (!gone.contains(i))
                RovingItem(
                  key: ValueKey(i),
                  enabled: !disabled.contains(i),
                  selected: i == selected,
                  builder: (context, node, tabStop) => Pressable(
                    source: 'tabs',
                    focusNode: node,
                    skipTraversal: !tabStop,
                    onPressed: disabled.contains(i) ? null : () {},
                    builder: (context, state) => Text(state.focused ? '[$i]' : '$i'),
                  ),
                ),
          ],
        ),
      ),
      Pressable(source: 'button', onPressed: () {}, builder: (context, state) => const Text('after')),
    ],
  );

  int? focused() {
    for (var i = 0; i < 9; i++) {
      if (find.text('[$i]').evaluate().isNotEmpty) return i;
    }
    return null;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  testWidgets('the group has one Tab stop, and the arrow keys move in it', (tester) async {
    await tester.pumpMono(group());
    await tester.tab(times: 2);
    expect(focused(), 0);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 1);
    await press(tester, LogicalKeyboardKey.end);
    expect(focused(), 3);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 0, reason: 'After the last comes the first');
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focused(), 3);
    await tester.tab();
    expect(focused(), isNull, reason: 'Tab leaves the group');
    await tester.tab(back: true);
    expect(focused(), 3, reason: 'Tab goes back to the last item');
  });

  testWidgets('in a layout from right to left, the left arrow goes to the next item', (tester) async {
    await tester.pumpMono(group(), around: const Around(direction: TextDirection.rtl));
    await tester.tab(times: 2);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focused(), 1);
  });

  testWidgets('the selected item is the Tab stop, and the keys jump over a disabled item', (tester) async {
    await tester.pumpMono(group(selected: 2, disabled: {3, 1}));
    await tester.tab(times: 2);
    expect(focused(), 2);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 0);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 2);
  });

  testWidgets('a group can visit a disabled item', (tester) async {
    await tester.pumpMono(group(disabled: {1}, visits: true));
    await tester.tab(times: 2);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 1);
  });

  testWidgets('a new item and a removed item keep one Tab stop', (tester) async {
    await tester.pumpMono(group(count: 2));
    await tester.tab(times: 2);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 1);
    await tester.pumpMono(group(count: 5));
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 2);
    await tester.pumpMono(group(count: 1));
    await tester.tab(times: 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('from outside, Tab goes to the selected item, not to the last one', (tester) async {
    await tester.pumpMono(group(selected: 1));
    await tester.tab(times: 2);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 2);
    await tester.tab();
    await tester.tab(back: true);
    expect(focused(), 1);
    await tester.tab(back: true);
    await tester.pumpMono(group(selected: 3));
    await tester.tab();
    expect(focused(), 3, reason: 'The app selected a different item');
  });

  testWidgets('when the item with the focus goes away, the nearest item gets the focus', (tester) async {
    Future<int?> after(Set<int> gone, {Set<int> disabled = const {}, bool returns = false}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMono(group(selected: 0, visits: true));
      await tester.tab(times: 2);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(focused(), 2);
      await tester.pumpMono(group(selected: 0, gone: gone, disabled: disabled, returns: returns));
      return focused();
    }

    expect(await after({2}), 3);
    expect(await after({2, 3}), 1);
    expect(await after({2}, disabled: {3}), 1);
    expect(await after({1, 2, 3}), 0);
    expect(await after({2}, returns: true), 0);
    expect(await after({0}), 2, reason: 'A different item went away');
  });

  testWidgets('an item that goes away without the focus takes no focus', (tester) async {
    await tester.pumpMono(group());
    await tester.pumpMono(group(gone: {1}));
    expect(focused(), isNull);
  });

  testWidgets('a key scrolls to the item, and the arrow keys stay in a text', (tester) async {
    final text = TextEditingController(text: 'abc');
    final node = FocusNode();
    addTearDown(text.dispose);
    addTearDown(node.dispose);
    await tester.pumpMono(
      RovingGroup(
        child: SizedBox(
          width: 100,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < 6; i++)
                  RovingItem(
                    builder: (context, node, tabStop) => Pressable(
                      source: 'tabs',
                      focusNode: node,
                      skipTraversal: !tabStop,
                      onPressed: () {},
                      builder: (context, state) => SizedBox(width: 60, child: Text(state.focused ? '[$i]' : '$i')),
                    ),
                  ),
                SizedBox(
                  width: 60,
                  child: EditableText(
                    controller: text,
                    focusNode: node,
                    style: const TextStyle(),
                    cursorColor: const Color(0xff000000),
                    backgroundCursorColor: const Color(0xff000000),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tab();
    final view = tester.getRect(find.byType(SingleChildScrollView));
    for (var i = 1; i < 4; i++) {
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(focused(), i);
      expect(tester.getRect(find.text('[$i]')).right, lessThanOrEqualTo(view.right));
    }
    await press(tester, LogicalKeyboardKey.home);
    expect(tester.getRect(find.text('[0]')).left, view.left);
    node.requestFocus();
    await tester.pump();
    text.selection = const TextSelection.collapsed(offset: 1);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(node.hasFocus, isTrue);
    expect(text.selection.baseOffset, 2);
  });

  test('the reading order permits items of different heights in a row', () {
    const rects = [
      Rect.fromLTWH(200, 10, 50, 20),
      Rect.fromLTWH(0, 100, 50, 20),
      Rect.fromLTWH(0, 0, 100, 60),
      Rect.fromLTWH(200, 104, 50, 20),
    ];
    List<int> order(TextDirection direction) => inReadingOrder([0, 1, 2, 3], (i) => rects[i], direction: direction);
    expect(order(TextDirection.ltr), [2, 0, 1, 3]);
    expect(order(TextDirection.rtl), [0, 2, 3, 1]);
  });

  testWidgets('with no arrow keys, each item is a Tab stop, and the group keeps the focus', (tester) async {
    Widget bar({int? without}) => RovingGroup(
      movesByKey: false,
      returnsToSelected: true,
      child: Row(
        children: [
          for (var i = 0; i < 4; i++)
            if (i != without)
              RovingItem(
                key: ValueKey(i),
                selected: i == 1,
                builder: (context, node, tabStop) => Pressable(
                  source: 'tab-bar',
                  focusNode: node,
                  skipTraversal: !tabStop,
                  onPressed: () {},
                  builder: (context, state) => Text(state.focused ? '[$i]' : '$i'),
                ),
              ),
        ],
      ),
    );
    await tester.pumpMono(bar());
    await tester.tab(times: 4);
    expect(focused(), 3);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focused(), 2, reason: 'The arrow keys of the app, with no loop');
    await tester.pumpMono(bar(without: 2));
    expect(focused(), 1);
  });

  testWidgets('after a new sequence, Tab goes to the first item on the screen', (tester) async {
    Widget row(List<int> items) => RovingGroup(
      child: Row(
        children: [
          for (final item in items)
            RovingItem(
              key: ValueKey(item),
              builder: (context, node, tabStop) => Pressable(
                source: 'tabs',
                focusNode: node,
                skipTraversal: !tabStop,
                onPressed: () {},
                builder: (context, state) => Text(state.focused ? '[$item]' : '$item'),
              ),
            ),
        ],
      ),
    );
    await tester.pumpMono(row([0, 1, 2]));
    await tester.pumpMono(row([2, 1, 0]));
    await tester.tab();
    expect(focused(), 2);
  });

  testWidgets('a control with autofocus in the place of an item gets the focus', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    Widget page({required bool edits}) => Column(
      children: [
        RovingGroup(
          child: Row(
            children: [
              for (var i = 0; i < 2; i++)
                if (i == 0 || !edits)
                  RovingItem(
                    key: ValueKey(i),
                    builder: (context, node, tabStop) => Pressable(
                      source: 'tabs',
                      focusNode: node,
                      skipTraversal: !tabStop,
                      onPressed: () {},
                      builder: (context, state) => Text(state.focused ? '[$i]' : '$i'),
                    ),
                  ),
            ],
          ),
        ),
        if (edits) Focus(focusNode: field, autofocus: true, child: const Text('field')),
      ],
    );
    await tester.pumpMono(page(edits: false));
    await tester.tab();
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 1);
    await tester.pumpMono(page(edits: true));
    expect(field.hasFocus, isTrue);
  });

  testWidgets('a group with no available item is one Tab stop', (tester) async {
    Widget row({int? selected}) => Row(
      children: [
        RovingGroup(
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                RovingItem(
                  enabled: false,
                  selected: i == selected,
                  builder: (context, node, tabStop) => Focus(
                    focusNode: node,
                    skipTraversal: !tabStop,
                    child: Builder(builder: (context) => Text(Focus.of(context).hasPrimaryFocus ? '[$i]' : '$i')),
                  ),
                ),
            ],
          ),
        ),
        Pressable(source: 'button', onPressed: () {}, builder: (context, state) => Text(state.focused ? '[8]' : '8')),
      ],
    );
    for (final selected in [null, 1]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(row(selected: selected));
      await tester.tab();
      expect(focused(), selected ?? 0);
      await tester.tab();
      expect(focused(), 8);
    }
  });
}
