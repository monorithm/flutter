import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/bottom_edge.dart';
import 'package:monorithm_ui/src/base/focus_after.dart';
import 'package:monorithm_ui/src/base/in_view.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/list_motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/roving.dart';
import 'package:monorithm_ui/src/base/tab_order.dart';
import 'package:monorithm_ui/src/base/tip_view.dart';
import 'package:monorithm_ui/src/base/visible_part.dart';
import 'package:monorithm_ui/src/components/action_bar/action_bar.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/document_row/document_row.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';

import '../common/common_tests.dart';

/// A row that a lazy list keeps while it is out of view, as the focus in a text field or a sound that plays holds it.
class _Kept extends StatefulWidget {
  const _Kept({required this.child});

  final Widget child;

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// A list keeps some rows while they are out of its view. Such a row has no place in the window: each number is NaN. A control
/// that is new in such a row also has no size.
void main() {
  late ScrollController scroll;
  setUp(() => scroll = ScrollController());
  tearDown(() => scroll.dispose());

  Widget button(String name, {FocusNode? node}) => Pressable(
    key: ValueKey(name),
    source: 'button',
    label: name,
    focusNode: node,
    onPressed: () {},
    builder: (_, _) => const SizedBox.square(dimension: 44),
  );

  /// The row at the top stays alive. Each other row has a button with its number.
  Widget list(Widget kept) => FocusHome(
    label: 'page',
    child: ListView.builder(
      controller: scroll,
      itemCount: 60,
      itemBuilder: (_, index) => index == 0 ? _Kept(child: kept) : FocusAfter(child: button('$index')),
    ),
  );

  Future<void> show(WidgetTester tester, Widget kept, {bool settle = true}) =>
      tester.pumpMono(list(kept), alignment: null, settle: settle);

  Future<void> scrollTo(WidgetTester tester, double offset) async {
    scroll.jumpTo(offset);
    await tester.pumpAndSettle();
  }

  String? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Pressable>()?.label;

  testWidgets('it has no place and no part that shows', (tester) async {
    final key = GlobalKey();
    await show(tester, SizedBox(key: key, height: 60));
    RenderBox box() => key.currentContext!.findRenderObject()! as RenderBox;
    expect((hasPlace(box()), visiblePartOf(box())), (true, Offset.zero & const Size(390, 60)));
    await scrollTo(tester, 2000);
    expect(box().localToGlobal(Offset.zero).dx, isNaN);
    expect((hasPlace(box()), visiblePartOf(box())), (false, Rect.zero));
    await scrollTo(tester, 20);
    expect((hasPlace(box()), visiblePartOf(box())), (true, const Rect.fromLTRB(0, 20, 390, 60)));
  });

  testWidgets('the tip of a control with the focus goes away, and only a new focus or a new hover shows it again', (
    tester,
  ) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tester.pumpMono(
      ListView.builder(
        controller: scroll,
        itemCount: 60,
        itemBuilder: (_, index) => MonoDocumentRow(name: 'file-$index.pdf', onView: () {}, onDownload: () {}),
      ),
      alignment: null,
    );
    final tips = find.byType(TipView);
    await tester.tab();
    await tester.pumpAndSettle();
    expect(tips, findsOne);
    for (final offset in [2400.0, 0.0]) {
      await scrollTo(tester, offset);
      expect(tester.takeException(), isNull);
      expect(tips, findsNothing);
    }
    await tester.tab();
    await tester.pumpAndSettle();
    expect(tips, findsOne, reason: 'a new focus');
    await scrollTo(tester, 2400);
    await scrollTo(tester, 0);
    expect(tips, findsNothing);
    await mouse.moveTo(tester.getCenter(find.byType(MonoIconButton).at(1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(tips, findsOne, reason: 'a new hover');
  });

  testWidgets('a list in it changes with no motion', (tester) async {
    Widget items(List<String> ids) => ListMotion(
      distance: 16,
      items: [
        for (final id in ids)
          MotionItem(
            id: id,
            group: 'today',
            child: SizedBox(height: 40, child: Text(id)),
          ),
      ],
    );
    await show(tester, items(['b', 'c']));
    await show(tester, items(['a', 'b', 'c']), settle: false);
    expect(tester.hasRunningAnimations, isTrue, reason: 'in view');
    await tester.pumpAndSettle();
    await show(tester, items(['b', 'c']));
    await scrollTo(tester, 2000);
    for (final ids in [
      ['a', 'b', 'c'],
      ['a', 'c'],
    ]) {
      await show(tester, items(ids), settle: false);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    }
    await scrollTo(tester, 0);
    expect(tester.getSize(find.byType(ListMotion)).height, 80);
  });

  testWidgets('a control in its own scroll view comes to the correct place', (tester) async {
    final inner = ScrollController();
    addTearDown(inner.dispose);
    late BuildContext target;
    await show(
      tester,
      BottomEdge(
        bars: 56,
        child: SizedBox(
          height: 400,
          child: SingleChildScrollView(
            controller: inner,
            child: Column(
              children: [
                const SizedBox(height: 1000),
                Builder(
                  builder: (context) {
                    target = context;
                    return const SizedBox(height: 50);
                  },
                ),
                const SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      ),
    );
    await scrollTo(tester, 2000);
    unawaited(bringIntoView(target, alignment: 0.5, animate: false));
    expect(inner.offset, 1025 - 200);
    inner.jumpTo(0);
    unawaited(bringIntoView(target, animate: false));
    expect(inner.offset, 1050 + 16 - 400);
  });

  testWidgets('a new control in it does not stop the keys of the page', (tester) async {
    Widget kept(List<String> names) => Column(children: [for (final name in names) button(name)]);
    await show(tester, kept(['old']));
    await scrollTo(tester, 600);
    focusIn(tester, find.bySemanticsLabel('20'));
    await tester.pump();
    await show(tester, kept(['old', 'new']));
    expect(tester.takeException(), isNull);
    await tester.tab();
    expect(focused(), '21');
    await tester.tab(back: true);
    expect(focused(), '20');
    expect(tester.takeException(), isNull);
  });

  testWidgets('when it goes away with the focus, a control after it gets the focus, also after a new build', (
    tester,
  ) async {
    Widget page(List<String> names) => Column(
      children: [
        button('before'),
        Expanded(
          child: list(
            names.isEmpty
                ? const SizedBox()
                : FocusAfter(child: Column(children: [for (final name in names) button(name)])),
          ),
        ),
        button('after'),
      ],
    );
    await tester.pumpMono(page(['kept']), alignment: null);
    await tester.tab(times: 2);
    expect(focused(), 'kept');
    await scrollTo(tester, 1500);
    await tester.pumpMono(page(['new', 'kept']), alignment: null);
    expect(tester.takeException(), isNull);
    expect(focused(), 'kept');
    await tester.pumpMono(page([]), alignment: null);
    expect((focused(), scroll.offset), ('after', 1500));
  });

  testWidgets('a control that gets the focus in it comes into view, and it has its sequence', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await show(tester, FocusAfter(child: button('kept', node: node)));
    await scrollTo(tester, 1500);
    focusIn(tester, find.bySemanticsLabel('40'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    showFocused(node);
    await tester.pumpAndSettle();
    expect((focused(), scroll.offset), ('kept', 0));
    await show(tester, const SizedBox());
    expect((focused(), scroll.offset), ('1', 0));
  });

  testWidgets('a group in it gets a new item', (tester) async {
    Widget group(List<String> names) => RovingGroup(
      child: Row(
        children: [
          for (final name in names)
            RovingItem(
              key: ValueKey(name),
              builder: (_, node, tabStop) => Pressable(
                source: 'tabs',
                label: name,
                focusNode: node,
                skipTraversal: !tabStop,
                onPressed: () {},
                builder: (_, _) => const SizedBox.square(dimension: 44),
              ),
            ),
        ],
      ),
    );
    await show(tester, group(['a', 'c']));
    await scrollTo(tester, 2000);
    await show(tester, group(['a', 'b', 'c']));
    expect(tester.takeException(), isNull);
    await scrollTo(tester, 0);
    focusIn(tester, find.bySemanticsLabel('a'));
    await tester.pump();
    for (final name in ['b', 'c']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focused(), name);
    }
  });

  testWidgets('the actions at the bottom edge of its page stay correct', (tester) async {
    final pages = PageController();
    addTearDown(pages.dispose);
    await tester.pumpMono(
      PageView(
        controller: pages,
        children: [
          _Kept(
            child: MonoActionBarView(
              bar: MonoActionBar(
                primary: MonoButton(onPressed: () {}, child: const Text('Save')),
              ),
              child: const SizedBox(height: 2000),
            ),
          ),
          const SizedBox(),
          const SizedBox(),
        ],
      ),
      alignment: null,
    );
    final place = tester.getRect(find.byType(MonoActionBar));
    for (final page in [2, 0]) {
      pages.jumpToPage(page);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(tester.getRect(find.byType(MonoActionBar)), place);
  });
}
