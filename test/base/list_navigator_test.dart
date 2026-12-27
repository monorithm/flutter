import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/list_navigator.dart';

void main() {
  const names = ['Accra', 'Aarhus', 'Berlin', 'New York', 'Newcastle', 'Zurich'];

  ListNavigator list({bool loop = false, Set<int> disabled = const {}, List<String> items = names, int pageSize = 3}) {
    final list = ListNavigator(loop: loop, pageSize: pageSize)
      ..setItems(items.length, canVisit: (i) => !disabled.contains(i), labelOf: (i) => items[i]);
    addTearDown(list.dispose);
    return list;
  }

  test('the keys move the active item and jump over an item that cannot be active', () {
    final navigator = list(disabled: {0, 2, 5});
    navigator.move(1);
    expect(navigator.active, 1);
    navigator.move(1);
    expect(navigator.active, 3);
    navigator.move(1);
    navigator.move(1);
    expect(navigator.active, 4, reason: 'The last item is disabled, and there is no loop');
    navigator.move(-3);
    expect(navigator.active, 1);
    navigator.move(3);
    expect(navigator.active, 4);
    navigator.active = 2;
    expect(navigator.active, isNull);
    navigator.move(-1);
    expect(navigator.active, 4);
  });

  test('with a loop, the first item comes after the last one', () {
    final navigator = list(loop: true, disabled: {0})..last();
    navigator.move(1);
    expect(navigator.active, 1);
    navigator.move(-1);
    expect(navigator.active, 5);
    navigator.move(3);
    expect(navigator.active, 5, reason: 'A page does not go around');
  });

  test('an empty list and a list with only disabled items have no active item', () {
    for (final navigator in [
      list(items: const []),
      list(disabled: {0, 1, 2, 3, 4, 5}, loop: true),
    ]) {
      navigator
        ..move(1)
        ..move(-3)
        ..first()
        ..last();
      expect(navigator.active, isNull);
      navigator.type('a');
      expect(navigator.active, isNull);
    }
  });

  test('new items keep the active item by its place, or by its id', () {
    final navigator = list()..active = 2;
    navigator.setItems(2);
    expect(navigator.active, isNull);
    navigator
      ..setItems(3, idOf: (i) => names[i])
      ..active = 2
      ..setItems(2, idOf: (i) => ['Paris', 'Berlin'][i]);
    expect(navigator.active, 1);
    navigator.setItems(1, idOf: (i) => 'Paris');
    expect(navigator.active, isNull);
  });

  testWidgets('typed characters find an item', (tester) async {
    final navigator = list()..type('a');
    expect(navigator.active, 0);
    navigator.type('a');
    expect(navigator.active, 1, reason: 'The same character goes to the next item');
    navigator.type('a');
    expect(navigator.active, 0);
    await tester.pump(const Duration(milliseconds: 1100));
    navigator
      ..type('n')
      ..type('e')
      ..type('w')
      ..type('c');
    expect(navigator.active, 4);
    await tester.pump(const Duration(milliseconds: 1100));
    navigator.active = null;
    navigator
      ..type('q')
      ..type('z');
    expect(navigator.active, isNull);
    await tester.pump(const Duration(milliseconds: 1100));
    navigator.type('\u017a');
    expect(navigator.active, 5, reason: 'An accent has no effect');
    await tester.pump(const Duration(milliseconds: 1100));
  });

  testWidgets('Enter, Escape, Tab, and Space are not typed text', (tester) async {
    final navigator = list();
    final node = FocusNode();
    addTearDown(node.dispose);
    final passed = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) passed.add(event.logicalKey);
          return KeyEventResult.handled;
        },
        child: Focus(
          focusNode: node,
          onKeyEvent: (_, event) => navigator.onKey(event, typeahead: true),
          child: const SizedBox(),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN, character: 'n');
    expect(navigator.active, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter, character: '\r');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape, character: '\u001b');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab, character: '\t');
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
    expect(passed, [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.space,
    ]);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(navigator.active, 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    expect(navigator.active, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(navigator.active, 1);
    await tester.pump(const Duration(milliseconds: 1100));
  });

  test('an arrow key ends the typed text, thus Space selects the item', () {
    final navigator = list(items: ['Save', 'Share', 'Stop']);
    KeyEventResult press(LogicalKeyboardKey key, PhysicalKeyboardKey place, [String? character]) => navigator.onKey(
      KeyDownEvent(logicalKey: key, physicalKey: place, character: character, timeStamp: Duration.zero),
      typeahead: true,
    );
    press(LogicalKeyboardKey.keyS, PhysicalKeyboardKey.keyS, 's');
    expect(press(LogicalKeyboardKey.space, PhysicalKeyboardKey.space, ' '), KeyEventResult.handled);
    press(LogicalKeyboardKey.arrowDown, PhysicalKeyboardKey.arrowDown);
    expect(press(LogicalKeyboardKey.space, PhysicalKeyboardKey.space, ' '), KeyEventResult.ignored);
  });
}
