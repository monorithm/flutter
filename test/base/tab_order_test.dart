import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_bar/app_bar.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/side_space.dart';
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
