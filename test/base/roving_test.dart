import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';

import '../common/common_tests.dart';

void main() {
  Widget group({Axis? axis, Set<int> disabled = const {}, int selected = -1, int count = 4, bool visits = false}) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pressable(source: 'button', onPressed: () {}, builder: (context, state) => const Text('before')),
          RovingGroup(
            axis: axis,
            visitsDisabled: visits,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < count; i++)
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
}
