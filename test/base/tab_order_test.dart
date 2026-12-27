import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_bar/app_bar.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/side_space.dart';
import 'package:monorithm_ui/src/components/combobox/combobox.dart';
import 'package:monorithm_ui/src/components/multi_combobox/multi_combobox.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

Widget _control(String name) => Pressable(
  source: 'button',
  moment: null,
  onPressed: () {},
  builder: (context, state) => SizedBox(height: 44, child: Text(state.focused ? '[$name]' : name)),
);

void main() {
  final own = find.byWidgetPredicate((widget) => widget is Text && (widget.data?.startsWith('[') ?? false));
  String focused(WidgetTester tester) => tester.widget<Text>(own).data!;

  final page = Column(
    children: [
      MonoAppBar.primary(title: 'Orders', end: [_control('find')]),
      Expanded(
        child: ListView(
          children: [
            for (var row = 0; row < 10; row++) _control('row $row'),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [for (var chip = 0; chip < 6; chip++) SizedBox(width: 120, child: _control('chip $chip'))],
              ),
            ),
            for (var row = 10; row < 16; row++) _control('row $row'),
          ],
        ),
      ),
      _control('send'),
    ],
  );

  testWidgets('after a scroll, Shift and Tab stay in the content, and the bar comes before all of it', (tester) async {
    await tester.pumpMono(page, alignment: null, around: const Around(size: Size(390, 420)));
    final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    list.jumpTo(250);
    await tester.pumpAndSettle();
    await tester.click(find.text('row 8'));
    await tester.pumpAndSettle();
    for (final name in ['row 7', 'row 6', 'row 5', 'row 4', 'row 3']) {
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect(focused(tester), '[$name]');
      expect(own.hitTestable(), findsOneWidget, reason: name);
    }
  });

  testWidgets('each control that gets the focus with Tab is in view, also from the last one to the first one', (
    tester,
  ) async {
    await tester.pumpMono(
      SingleChildScrollView(child: Column(children: [for (var row = 0; row < 30; row++) _control('row $row')])),
      alignment: null,
      around: const Around(size: Size(390, 420)),
    );
    for (var row = 0; row < 32; row++) {
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focused(tester), '[row ${row % 30}]');
      expect(own.hitTestable(), findsOneWidget, reason: 'row $row');
    }
    // Back from the first row to the last one.
    await tester.tab(back: true, times: 2);
    await tester.pumpAndSettle();
    expect(focused(tester), '[row 29]');
    expect(own.hitTestable(), findsOneWidget);
  });

  testWidgets('a row that a lazy list keeps out of view has its place in the list', (tester) async {
    await tester.pumpMono(
      Column(
        children: [
          _control('first'),
          Expanded(
            child: ListView.builder(
              itemCount: 40,
              itemBuilder: (_, row) => row < 3 || row == 30 ? _Kept(child: _control('row $row')) : _control('row $row'),
            ),
          ),
          _control('last'),
        ],
      ),
      alignment: null,
      around: const Around(size: Size(390, 420)),
    );
    final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    Future<List<String>> walk(int count, {bool back = false}) async {
      final log = <String>[];
      for (var i = 0; i < count; i++) {
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(own.hitTestable(), findsOneWidget);
        log.add(focused(tester));
      }
      return log;
    }

    // Also the row 30 is now in the list, before its last rows.
    for (final offset in [44.0 * 28, list.maxScrollExtent]) {
      list.jumpTo(offset);
      await tester.pumpAndSettle();
    }
    await tester.click(find.text('row 39'));
    await tester.pumpAndSettle();
    expect(await walk(4), ['[last]', '[first]', '[row 0]', '[row 1]']);
    // The list does not have its last rows now, only the row 30 that it keeps.
    expect(await walk(4, back: true), ['[row 0]', '[first]', '[last]', '[row 30]']);
    expect(await walk(2), ['[row 31]', '[row 32]']);
    // The two parts of the list that it keeps.
    list.jumpTo(44.0 * 15);
    await tester.pumpAndSettle();
    await tester.click(find.text('row 18'));
    await tester.pumpAndSettle();
    expect(await walk(2, back: true), ['[row 17]', '[row 16]']);
    expect(await walk(4), ['[row 17]', '[row 18]', '[row 19]', '[row 20]']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new control in a row that a lazy list keeps out of view does not stop the keys', (tester) async {
    Widget page(List<String> kept) => ListView.builder(
      itemCount: 40,
      itemBuilder: (_, row) =>
          row == 0 ? _Kept(child: Column(children: [for (final name in kept) _control(name)])) : _control('row $row'),
    );
    const around = Around(size: Size(390, 420));
    await tester.pumpMono(page(['old']), alignment: null, around: around);
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(44.0 * 10);
    await tester.pumpAndSettle();
    await tester.pumpMono(page(['old', 'new']), alignment: null, around: around);
    await tester.click(find.text('row 12'));
    await tester.pumpAndSettle();
    for (final (back, name) in [(false, 'row 13'), (true, 'row 12'), (true, 'row 11')]) {
      await tester.tab(back: back);
      await tester.pumpAndSettle();
      expect(focused(tester), '[$name]');
    }
    expect(tester.takeException(), isNull);
  });

  // The fields have a different form in a small window. The list then keeps the new form out of view.
  for (final (kind, field) in [
    ('combobox', (FocusNode node) => MonoCombobox<int>(label: 'Field', options: const [], focusNode: node)),
    ('multi-combobox', (FocusNode node) => MonoMultiCombobox<int>(label: 'Field', options: const [], focusNode: node)),
  ]) {
    testWidgets('a $kind with the focus that a smaller window moves out of view does not stop the keys', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final page = Column(
        children: [
          Expanded(
            child: ListView(
              children: [_control('before'), const SizedBox(height: 640), field(node), const SizedBox(height: 1500)],
            ),
          ),
          _control('after'),
        ],
      );
      for (final (back, name) in [(false, 'after'), (true, 'before')]) {
        await tester.pumpMono(page, alignment: null, around: const Around(size: Size(1280, 800)));
        node.requestFocus();
        await tester.pumpAndSettle();
        await tester.pumpMono(page, alignment: null, around: const Around(size: Size(500, 400)));
        expect(node.hasFocus, isTrue);
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(focused(tester), '[$name]');
        await tester.pumpMono(const SizedBox());
      }
    });
  }

  testWidgets('bottom-sheet/side-sheet: each page leaves the space of a side sheet free, one time', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final inner = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      Navigator(
        key: inner,
        onGenerateRoute: (_) => MonoPageRoute<void>(builder: (_) => const SizedBox.expand(key: Key('first'))),
      ),
      navigatorKey: navigator,
      alignment: null,
      around: const Around(size: Size(1280, 800), density: MonoDensity.pointer),
    );
    inner.currentState!.push(MonoPageRoute<void>(builder: (_) => const SizedBox.expand(key: Key('second')))).ignore();
    await tester.pumpAndSettle();
    final holder = Object();
    final space = SideSpace.of(tester.element(find.byKey(const Key('second'))))..hold(holder, 400);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('second'))).width, 880);
    navigator.currentState!
        .push(MonoPageRoute<void>(builder: (_) => const SizedBox.expand(key: Key('third'))))
        .ignore();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('third'))).width, 880);
    space.release(holder);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('third'))).width, 1280);
  });
}

/// A row that its list keeps while it is out of view.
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
