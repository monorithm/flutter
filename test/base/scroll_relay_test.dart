import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/scroll_relay.dart';

import '../common/common_tests.dart';

void main() {
  const barKey = Key('bar'), content = Size(300, 600);
  Widget rows(int count, String name) =>
      Column(children: [for (var row = 0; row < count; row++) SizedBox(height: 40, child: Text('$name $row'))]);

  // A bar of 100 px at the start side of a page.
  Widget show(Widget page, {int destinations = 3, VoidCallback? onPressed, GlobalKey? key, bool hasBar = true}) {
    final content = key ?? GlobalKey();
    return SizedBox(
      width: 400,
      height: 600,
      child: Row(
        children: [
          if (hasBar)
            ScrollRelay(
              content: content,
              child: SizedBox(
                key: barKey,
                width: 100,
                child: CustomScrollView(
                  primary: false,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          for (var place = 0; place < destinations; place++)
                            Pressable(
                              source: 'sample',
                              onPressed: onPressed ?? () {},
                              builder: (context, state) => SizedBox(width: 100, height: 48, child: Text('Item $place')),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: KeyedSubtree(
              key: content,
              child: SizedBox(child: page),
            ),
          ),
        ],
      ),
    );
  }

  final pages = <String, Widget Function(ScrollController controller)>{
    'slivers': (controller) => CustomScrollView(
      controller: controller,
      slivers: [SliverToBoxAdapter(child: rows(80, 'Row'))],
    ),
    'a single child, moved to a side': (controller) => Transform.translate(
      offset: const Offset(8, 0),
      child: SingleChildScrollView(controller: controller, child: rows(80, 'Row')),
    ),
    'a list in the page': (controller) => ListView(
      controller: controller,
      children: [
        SizedBox(height: 560, child: ListView(primary: false, children: [rows(80, 'Inner')])),
        rows(80, 'Row'),
      ],
    ),
    'a page that does not show, before the page': (controller) => Stack(
      fit: StackFit.expand,
      children: [
        Offstage(child: SingleChildScrollView(primary: false, child: rows(80, 'Hidden'))),
        SingleChildScrollView(controller: controller, child: rows(80, 'Row')),
      ],
    ),
    'a row that scrolls to the side': (controller) => SingleChildScrollView(
      primary: false,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 900,
        child: SingleChildScrollView(controller: controller, child: rows(80, 'Row')),
      ),
    ),
  };

  for (final MapEntry(key: name, value: page) in pages.entries) {
    testWidgets('a finger and a pen on the bar move the page: $name', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpMono(show(page(controller)));
      expect(tester.getSize(find.byKey(barKey)).width + content.width, 400);
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
        controller.jumpTo(0);
        final finger = await tester.startGesture(tester.getCenter(find.text('Item 1')), kind: kind);
        for (var step = 0; step < 6; step++) {
          await finger.moveBy(const Offset(0, -20));
          await tester.pump(const Duration(milliseconds: 100));
        }
        // The first part of the movement decides that it is a scroll.
        expect(controller.offset, inInclusiveRange(100, 120), reason: '$name, ${kind.name}');
        // The page follows the finger back.
        await finger.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.offset, inInclusiveRange(60, 80));
        await finger.up();
        await tester.pumpAndSettle();
        expect(controller.position.isScrollingNotifier.value, isFalse);
      }
    });
  }

  testWidgets('a fast movement continues after the finger goes up', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpMono(show(pages['slivers']!(controller)));
    await tester.fling(find.byKey(barKey), const Offset(0, -200), 1500);
    await tester.pump();
    final before = controller.offset;
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(before + 100));
  });

  testWidgets('a press on a control of the bar operates, and a scroll that starts on it does not', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var presses = 0;
    await tester.pumpMono(show(pages['slivers']!(controller), onPressed: () => presses++));
    await tester.tap(find.text('Item 1'));
    await tester.pumpAndSettle();
    expect((presses, controller.offset), (1, 0));
    await tester.drag(find.text('Item 1'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(presses, 1);
    expect(controller.offset, greaterThan(0));
  });

  testWidgets('a mouse and a movement to the side do not move the page', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpMono(show(pages['slivers']!(controller)));
    await tester.drag(find.byKey(barKey), const Offset(0, -200), kind: PointerDeviceKind.mouse);
    await tester.drag(find.byKey(barKey), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
  });

  testWidgets('a bar that scrolls keeps the movement', (tester) async {
    final controller = ScrollController(), key = GlobalKey();
    addTearDown(controller.dispose);
    await tester.pumpMono(show(pages['slivers']!(controller), destinations: 30, key: key));
    await tester.drag(find.byKey(barKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(tester.getRect(find.text('Item 0')).top, lessThan(tester.getRect(find.byKey(barKey)).top));
    // The bar becomes shorter, and it has nothing to scroll.
    await tester.pumpMono(show(pages['slivers']!(controller), key: key));
    await tester.drag(find.byKey(barKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(100));
  });

  testWidgets('a wheel and a trackpad on the bar move the page', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpMono(show(pages['slivers']!(controller)));
    final at = tester.getCenter(find.byKey(barKey));
    await tester.sendEventToBinding(PointerScrollEvent(position: at, scrollDelta: const Offset(0, 120)));
    await tester.pumpAndSettle();
    expect(controller.offset, 120);
    final trackpad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await trackpad.panZoomStart(at);
    for (var step = 1; step <= 10; step++) {
      await trackpad.panZoomUpdate(at, pan: Offset(0, -10.0 * step));
    }
    await trackpad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(200));
  });

  testWidgets('a page with nothing to scroll, and a bar that goes away during the movement', (tester) async {
    await tester.pumpMono(show(const Text('Short')));
    await tester.drag(find.byKey(barKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final controller = ScrollController(), key = GlobalKey();
    addTearDown(controller.dispose);
    await tester.pumpMono(show(pages['slivers']!(controller), key: key));
    final finger = await tester.startGesture(tester.getCenter(find.byKey(barKey)));
    await finger.moveBy(const Offset(0, -60));
    await finger.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(controller.position.isScrollingNotifier.value, isTrue);
    await tester.pumpMono(show(pages['slivers']!(controller), key: key, hasBar: false));
    expect(controller.position.isScrollingNotifier.value, isFalse, reason: 'The page does not stay in a scroll');
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
