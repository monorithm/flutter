import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/list_row/list_row.dart';

import '../../common/common_tests.dart';

/// A list of 40 rows that the app changes. A press on a row removes it.
class _Orders extends StatefulWidget {
  const _Orders({required this.isSliver, required this.scroll, this.count = 40});

  final bool isSliver;
  final ScrollController scroll;
  final int count;

  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  late List<String> titles = [for (var i = 0; i < widget.count; i++) 'Row $i.'];
  final List<String> presses = [];
  int builds = 0;

  void change(List<String> Function(List<String> titles) next) => setState(() => titles = next([...titles]));

  Widget _row(BuildContext context, int index) {
    builds++;
    final title = titles[index];
    return MonoListRow.link(
      title: title,
      text: 'Second line',
      onPressed: () {
        presses.add(title);
        change((titles) => titles..remove(title));
      },
    );
  }

  @override
  Widget build(BuildContext context) => FocusHome(
    label: 'Page',
    child: Column(
      children: [
        MonoButton(onPressed: () {}, child: const Text('Header')),
        Expanded(
          child: widget.isSliver
              ? CustomScrollView(
                  controller: widget.scroll,
                  slivers: [
                    const SliverPersistentHeader(pinned: true, delegate: _Bar()),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      sliver: MonoSliverList(
                        label: 'Orders',
                        itemCount: titles.length,
                        idOf: (index) => titles[index],
                        itemBuilder: _row,
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                )
              : MonoList.builder(
                  label: 'Orders',
                  controller: widget.scroll,
                  itemCount: titles.length,
                  idOf: (index) => titles[index],
                  itemBuilder: _row,
                ),
        ),
      ],
    ),
  );
}

class _Bar extends SliverPersistentHeaderDelegate {
  const _Bar();

  @override
  double get minExtent => 50;

  @override
  double get maxExtent => 50;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      const ColoredBox(color: Color.fromARGB(255, 0, 0, 0), child: SizedBox.expand());

  @override
  bool shouldRebuild(_Bar oldDelegate) => false;
}

void main() {
  String? focusedRow() => primaryFocus?.context?.findAncestorWidgetOfExactType<MonoListRow>()?.title;
  Finder row(String title) => find.widgetWithText(MonoListRow, title);
  MonoListRow order(String title) => MonoListRow.link(title: title, text: 'Second line', onPressed: () {});

  for (final isSliver in [false, true]) {
    group(isSliver ? 'MonoSliverList' : 'MonoList.builder', () {
      late ScrollController scroll;

      Future<_OrdersState> show(WidgetTester tester, {int count = 40}) async {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpMono(_Orders(isSliver: isSliver, scroll: scroll, count: count), alignment: null);
        return tester.state(find.byType(_Orders));
      }

      Rect window(WidgetTester tester) {
        final area = tester.getRect(find.byType(CustomScrollView));
        return isSliver ? Rect.fromLTRB(area.left, area.top + 50, area.right, area.bottom) : area;
      }

      /// The row with the focus shows fully.
      void expectShown(WidgetTester tester) {
        final area = window(tester);
        final rect = primaryFocus!.rect;
        expect(
          rect.top >= area.top - 0.01 && rect.bottom <= area.bottom + 0.01,
          isTrue,
          reason: '${focusedRow()}: $rect is not in $area',
        );
      }

      Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      testWidgets('list-row/list: the rows are the items of a list with a name, and the others are not built', (
        tester,
      ) async {
        await show(tester, count: 1000);
        SemanticsNode? list = tester.nodeOf(row('Row 1.'));
        while (list != null && list.role != SemanticsRole.list) {
          list = list.parent;
        }
        expect(list!.label, 'Orders');
        final roles = <SemanticsRole>[];
        list.visitChildren((node) {
          roles.add(node.role);
          return true;
        });
        expect(roles.toSet(), {SemanticsRole.listItem});
        expect(roles.length, inInclusiveRange(9, 20));
        expect(tester.getTopLeft(row('Row 1.')).dy, tester.getBottomLeft(row('Row 0.')).dy);
        expect(tester.getSize(row('Row 0.')).width, 390);
      });

      testWidgets('list-row/focus-stays: after a key, the next row, also when the first or the last one goes away', (
        tester,
      ) async {
        await show(tester);
        await tester.tab(times: 3);
        expect(focusedRow(), 'Row 1.');
        await key(tester, LogicalKeyboardKey.enter);
        expect(focusedRow(), 'Row 2.');
        await tester.tab(back: true);
        expect(focusedRow(), 'Row 0.');
        await key(tester, LogicalKeyboardKey.enter);
        expect(focusedRow(), 'Row 2.');
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        Focus.of(tester.element(find.text('Second line').last)).requestFocus();
        await tester.pumpAndSettle();
        expect(focusedRow(), 'Row 39.');
        await key(tester, LogicalKeyboardKey.enter);
        expect(focusedRow(), 'Row 38.');
        expectShown(tester);
      });

      testWidgets('list-row/focus-stays: a row keeps the focus when it moves', (tester) async {
        final state = await show(tester);
        await tester.tab(times: 3);
        final node = primaryFocus;
        for (final change in <List<String> Function(List<String>)>[
          (titles) => ['New 1.', 'New 2.', ...titles],
          (titles) => titles..remove('Row 0.'),
          (titles) => titles.reversed.toList(),
          (titles) => titles.reversed.toList(),
          (titles) => [for (var i = 0; i < 60; i++) 'Newer $i.', ...titles],
        ]) {
          state.change(change);
          await tester.pumpAndSettle();
          expect(focusedRow(), 'Row 1.');
          expect(primaryFocus, node);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('list-row/focus-stays: when all the rows are new, the first row, also after a scroll', (
        tester,
      ) async {
        final state = await show(tester);
        await tester.tab(times: 3);
        state.change((titles) => ['A.', 'B.']);
        await tester.pumpAndSettle();
        expect(focusedRow(), 'A.');
        state.change((titles) => [for (var i = 0; i < 300; i++) 'Alpha $i.']);
        await tester.pumpAndSettle();
        for (var i = 0; i < 30; i++) {
          await tester.tab();
        }
        expect(focusedRow(), 'Alpha 30.');
        expect(scroll.offset, greaterThan(1000));
        state.change((titles) => [for (var i = 0; i < 300; i++) 'Beta $i.']);
        await tester.pumpAndSettle();
        expect(focusedRow(), 'Beta 0.');
        expectShown(tester);
      });

      testWidgets('list-row/focus-stays: after a press with a pointer, the list, and the next key presses no row', (
        tester,
      ) async {
        final state = await show(tester);
        await tester.click(row('Row 1.'));
        await tester.pumpAndSettle();
        expect(focusedRow(), isNull);
        expect(FocusHome.maybeOf(tester.element(row('Row 2.')))!.hasPrimaryFocus, isTrue);
        await key(tester, LogicalKeyboardKey.space);
        await key(tester, LogicalKeyboardKey.enter);
        expect(state.presses, ['Row 1.']);
      });

      testWidgets('list-row/focus-stays: a change while the row with the focus is out of the window', (tester) async {
        final state = await show(tester);
        await tester.tab(times: 4);
        scroll.jumpTo(1500);
        await tester.pumpAndSettle();
        final node = primaryFocus;
        state.change((titles) => ['New.', ...titles]);
        await tester.pumpAndSettle();
        state.change((titles) => titles..remove('Row 0.'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(primaryFocus, node);
        expect(scroll.offset, moreOrLessEquals(1500, epsilon: 100));
        await tester.tab();
        await tester.pumpAndSettle();
        expect(focusedRow(), 'Row 3.');
        expectShown(tester);

        // The row with the focus goes away: a row near the window gets the focus, and the list does not move.
        scroll.jumpTo(1500);
        await tester.pumpAndSettle();
        state.change((titles) => titles..remove('Row 3.'));
        await tester.pumpAndSettle();
        expect(focusedRow(), isNotNull);
        expect(scroll.offset, moreOrLessEquals(1500, epsilon: 80));
      });

      testWidgets('list-row/focus: after a scroll, Tab and the arrow keys start from the row with the focus', (
        tester,
      ) async {
        await show(tester, count: 400);
        for (final (step, expected) in [
          (() => tester.tab(), 'Row 7.'),
          (() => tester.tab(back: true), 'Row 5.'),
          (() => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown), 'Row 7.'),
          (() => tester.sendKeyEvent(LogicalKeyboardKey.arrowUp), 'Row 5.'),
        ]) {
          for (final isFar in [false, true]) {
            scroll.jumpTo(0);
            await tester.pumpAndSettle();
            Focus.of(tester.element(find.descendant(of: row('Row 6.'), matching: find.text('Row 6.')))).requestFocus();
            await tester.pumpAndSettle();
            isFar ? scroll.jumpTo(20000) : await key(tester, LogicalKeyboardKey.pageDown);
            await tester.pumpAndSettle();
            expect(scroll.offset, greaterThan(600));
            expect(focusedRow(), 'Row 6.');
            await step();
            await tester.pumpAndSettle();
            expect(focusedRow(), expected, reason: 'From ${scroll.offset}');
            expectShown(tester);
          }
        }
      });

      testWidgets('list-row/focus: also from a row below the window, and at the two ends of the list', (tester) async {
        await show(tester);
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        Focus.of(tester.element(find.text('Second line').last)).requestFocus();
        await tester.pumpAndSettle();
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(focusedRow(), 'Row 39.');
        await tester.tab(back: true);
        await tester.pumpAndSettle();
        expect(focusedRow(), 'Row 38.');
        expectShown(tester);
        Focus.of(tester.element(find.text('Second line').last)).requestFocus();
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        Focus.of(tester.element(find.descendant(of: row('Row 0.'), matching: find.text('Row 0.')))).requestFocus();
        await tester.pumpAndSettle();
        scroll.jumpTo(1500);
        await tester.pumpAndSettle();
        await tester.tab(back: true);
        await tester.pumpAndSettle();
        expect(focusedRow(), isNull, reason: 'The button above the list');
        expect(primaryFocus!.rect.bottom, lessThanOrEqualTo(window(tester).top));
      });

      testWidgets('list-row/focus-stays: the search of a row builds only the rows near it', (tester) async {
        final state = await show(tester, count: 100000);
        await tester.tab(times: 3);
        state.builds = 0;
        state.change((titles) => titles..add('Last.'));
        await tester.pumpAndSettle();
        expect(state.builds, lessThan(60), reason: 'Each row is at its place');
        state.builds = 0;
        state.change((titles) => ['New.', ...titles]);
        await tester.pumpAndSettle();
        expect(state.builds, lessThan(60), reason: 'Each row moved by one place');
        state.builds = 0;
        await key(tester, LogicalKeyboardKey.enter);
        expect(focusedRow(), 'Row 2.');
        expect(state.builds, lessThan(200), reason: 'One row went away');
      });
    });
  }

  testWidgets('list-row/focus-stays: when the last row goes away, the page does not scroll', (tester) async {
    final scroll = ScrollController(initialScrollOffset: 300);
    addTearDown(scroll.dispose);
    var titles = ['Alpha'];
    await tester.pumpMono(
      FocusHome(
        label: 'Page',
        child: StatefulBuilder(
          builder: (context, setState) => CustomScrollView(
            controller: scroll,
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 900)),
              if (titles.length < 2)
                MonoSliverList(
                  label: 'Orders',
                  itemCount: titles.length,
                  idOf: (index) => titles[index],
                  itemBuilder: (context, index) => MonoListRow.link(
                    title: titles[index],
                    autofocus: true,
                    onPressed: () => setState(() => titles = []),
                  ),
                ),
              SliverToBoxAdapter(
                child: MonoButton(
                  onPressed: () => setState(() => titles = ['One', 'Two']),
                  child: const Text('Close the list'),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 900)),
            ],
          ),
        ),
      ),
      alignment: null,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(focusedRow(), 'Alpha');
    final before = scroll.offset;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(titles, isEmpty);
    expect(scroll.offset, before);
    final list = primaryFocus!;
    expect(list, isNot(isA<FocusScopeNode>()));
    await tester.tap(find.byType(MonoButton));
    await tester.pumpAndSettle();
    expect(primaryFocus, isNot(isA<FocusScopeNode>()), reason: 'The list goes away, and it has the focus');
    expect(primaryFocus, isNot(list));
  });

  testWidgets('list-row/focus: the rows of one day in a lazy list of the app', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView.builder(
        controller: scroll,
        itemCount: 60,
        itemBuilder: (context, day) => MonoList(
          label: 'Day $day',
          children: [
            for (final name in ['A', 'B', 'C']) order('$name$day'),
          ],
        ),
      ),
      alignment: null,
    );
    for (final (steps, back, expected) in [(3, false, 'A1'), (2, false, 'C0'), (4, true, 'C0'), (5, true, 'A1')]) {
      for (final offset in [1200.0, 6000.0]) {
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        Focus.of(tester.element(find.text('A0'))).requestFocus();
        await tester.pump();
        for (var i = 1; i < steps; i++) {
          await tester.tab();
        }
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(focusedRow(), expected, reason: '$steps, back $back, from $offset');
        expect(primaryFocus!.rect.top, inInclusiveRange(0, 844 - 72));
      }
    }
  });

  testWidgets('list-row/focus: two fast steps after a scroll, and an arrow key to the side', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      MonoList.builder(
        label: 'Orders',
        controller: scroll,
        itemCount: 400,
        idOf: (index) => index,
        itemBuilder: (context, index) => order('Row $index.'),
      ),
      alignment: null,
    );
    await tester.tab(times: 3);
    expect(focusedRow(), 'Row 2.');
    scroll.jumpTo(9000);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(scroll.offset, 9000);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focusedRow(), 'Row 4.');
  });

  testWidgets('list-row/focus-stays: a list that is out of the window does not scroll the page', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    late StateSetter change;
    var titles = [for (var i = 0; i < 20; i++) 'Row $i.'];
    await tester.pumpMono(
      FocusHome(
        label: 'Page',
        child: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return CustomScrollView(
              controller: scroll,
              slivers: [
                MonoSliverList(
                  label: 'Orders',
                  itemCount: titles.length,
                  idOf: (index) => titles[index],
                  itemBuilder: (context, index) => order(titles[index]),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 6000)),
                SliverToBoxAdapter(
                  child: MonoButton(onPressed: () {}, child: const Text('Below')),
                ),
              ],
            );
          },
        ),
      ),
      alignment: null,
    );
    await tester.tab(times: 3);
    for (final next in [
      [
        for (var i = 0; i < 20; i++)
          if (i != 2) 'Row $i.',
      ],
      [for (var i = 0; i < 20; i++) 'New $i.'],
    ]) {
      scroll.jumpTo(4000);
      await tester.pumpAndSettle();
      change(() => titles = next);
      await tester.pumpAndSettle();
      expect(scroll.offset, moreOrLessEquals(4000, epsilon: 80));
      expect(primaryFocus, isNot(isA<FocusScopeNode>()));
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focusedRow(), isNotNull);
    }
  });

  testWidgets('MonoList.builder: a build with no new item reads only the ids of the rows near the window', (
    tester,
  ) async {
    var reads = 0;
    late StateSetter change;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return MonoList.builder(
            label: 'Orders',
            itemCount: 50000,
            idOf: (index) {
              reads++;
              return index;
            },
            itemBuilder: (context, index) => order('Row $index.'),
          );
        },
      ),
      alignment: null,
    );
    await tester.tab(times: 2);
    reads = 0;
    change(() {});
    await tester.pumpAndSettle();
    expect(reads, lessThan(100));
  });

  testWidgets('MonoList.builder: a scroll that starts on a row presses nothing', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(_Orders(isSliver: false, scroll: scroll), alignment: null);
    final finger = await tester.startGesture(tester.getCenter(row('Row 3.')));
    await tester.pump(const Duration(milliseconds: 150));
    await finger.moveBy(const Offset(0, -30));
    await finger.moveBy(const Offset(0, -60));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.state<_OrdersState>(find.byType(_Orders)).presses, isEmpty);
    expect(scroll.offset, greaterThan(20));
  });

  testWidgets('MonoList.builder: two items with the same id give an error that tells the id', (tester) async {
    await tester.pumpMono(
      MonoList.builder(
        label: 'Orders',
        itemCount: 3,
        idOf: (index) => 'one',
        itemBuilder: (context, index) => MonoListRow.link(title: 'Row', onPressed: () {}),
      ),
      alignment: null,
    );
    expect('${tester.takeException()}', contains('have the id one'));
  });

  testWidgets('list-row/focus: from a place far below the list', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      CustomScrollView(
        controller: scroll,
        slivers: [
          MonoSliverList(
            label: 'Orders',
            itemCount: 50,
            idOf: (index) => index,
            itemBuilder: (context, index) => MonoListRow.link(title: 'Row $index.', onPressed: () {}),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 9000)),
        ],
      ),
      alignment: null,
    );
    await tester.tab(times: 3);
    scroll.jumpTo(12000);
    await tester.pumpAndSettle();
    expect(focusedRow(), 'Row 2.');
    await tester.tab();
    await tester.pumpAndSettle();
    expect(focusedRow(), 'Row 3.');
    expect(primaryFocus!.rect.top, inInclusiveRange(0, 844 - 72));
  });

  testWidgets('MonoList.builder: the padding, and the space of the system bars', (tester) async {
    Future<void> show(EdgeInsetsGeometry? padding) => tester.pumpMono(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 30, bottom: 40)),
          child: MonoList.builder(
            label: 'Orders',
            padding: padding,
            itemCount: 30,
            idOf: (index) => index,
            itemBuilder: (context, index) => MonoListRow.link(title: 'Row $index.', onPressed: () {}),
          ),
        ),
      ),
      alignment: null,
    );
    await show(null);
    expect(tester.getTopLeft(row('Row 0.')).dy, 30);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(row('Row 29.')).dy, moreOrLessEquals(844 - 40, epsilon: 0.01));
    await show(const EdgeInsetsDirectional.only(start: 20, top: 10));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row('Row 0.')), const Offset(20, 10));
  });

  removalTests(
    'list-row',
    build: (items, onRemove) => SizedBox(
      height: 400,
      child: MonoList.builder(
        label: 'Orders',
        itemCount: items.length,
        idOf: (index) => items[index],
        itemBuilder: (context, index) => MonoListRow.link(title: items[index], onPressed: () => onRemove(items[index])),
      ),
    ),
    remove: row,
  );
}
