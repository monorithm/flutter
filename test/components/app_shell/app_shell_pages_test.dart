import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/app/page_look.dart';
import 'package:monorithm_ui/src/app/toast_layer.dart';
import 'package:monorithm_ui/src/base/destination_control.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_shell/skip_link.dart';
import 'package:monorithm_ui/icons.dart';

import '../../common/common_tests.dart';

const _wide = Around(size: Size(1200, 800), density: MonoDensity.pointer);
const _middle = Around(size: Size(834, 800));

MonoDestination _d(String label) => MonoDestination(label: label, icon: const MonoIcon(MonoIcons.box));

Widget _control(String name, {VoidCallback? onPressed, double height = 44}) => Pressable(
  source: 'button',
  moment: null,
  onPressed: onPressed ?? () {},
  builder: (context, state) => SizedBox(height: height, child: Text(state.focused ? '[$name]' : name)),
);

Widget _shell({
  List<String> labels = const ['A', 'B', 'C', 'D'],
  int index = 0,
  IndexedWidgetBuilder? builder,
  Widget? router,
  Widget? phoneHeader,
  ValueChanged<int>? onSelected,
}) {
  final groups = [
    MonoDestinationGroup(label: 'Sell', destinations: [for (final label in labels) _d(label)]),
  ];
  const header = MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop'));
  return router != null
      ? MonoAppShell.router(
          label: 'Main',
          groups: groups,
          currentIndex: index,
          onSelected: onSelected ?? (_) {},
          header: header,
          phoneHeader: phoneHeader,
          child: router,
        )
      : MonoAppShell(
          label: 'Main',
          groups: groups,
          currentIndex: index,
          onSelected: onSelected ?? (_) {},
          header: header,
          phoneHeaderBuilder: phoneHeader == null ? null : (_, _) => phoneHeader,
          builder: builder!,
        );
}

String? _focused(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context?.findAncestorWidgetOfExactType<SkipLink>() != null) return 'skip';
  if (context?.findAncestorWidgetOfExactType<MonoAppShellToggle>() != null) return 'toggle';
  final control = context?.findAncestorWidgetOfExactType<DestinationControl>();
  if (control != null) return control.destination.label;
  final own = find.byWidgetPredicate((widget) => widget is Text && (widget.data?.startsWith('[') ?? false));
  if (own.evaluate().isNotEmpty) return tester.widget<Text>(own.first).data;
  return FocusManager.instance.primaryFocus?.debugLabel;
}

void main() {
  testWidgets('app-shell/skip: with a Navigator as the content, the first Tab stop is the link', (tester) async {
    await tester.pumpMono(
      _shell(
        router: Navigator(
          onGenerateRoute: (_) => MonoPageRoute<void>(builder: (context) => Center(child: _control('inside'))),
        ),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.tab();
    expect(_focused(tester), 'skip');
  });

  testWidgets('sequence of Tab with a Navigator as the content', (tester) async {
    await tester.pumpMono(
      _shell(
        router: Navigator(
          onGenerateRoute: (_) =>
              MonoPageRoute<void>(builder: (context) => Column(children: [_control('one'), _control('two')])),
        ),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.click(find.text('D'));
    await tester.pumpAndSettle();
    final seen = <String?>[];
    for (var i = 0; i < 9; i++) {
      await tester.tab();
      seen.add(_focused(tester));
    }
    expect(seen, ['[one]', '[two]', 'skip', 'toggle', 'A', 'B', 'C', 'D', '[one]']);
  });

  testWidgets('app-shell/skip: after the link, the keys of the keyboard scroll the content', (tester) async {
    await tester.pumpMono(
      _shell(
        builder: (context, index) => const MonoPageBody(child: SizedBox(height: 4000, child: Text('text'))),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.tab();
    expect(_focused(tester), 'skip');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.descendant(of: find.byType(MonoPageBody), matching: find.byType(Scrollable)).first)
        .position;
    expect(position.pixels, greaterThan(0));
  });

  testWidgets('control: a page with no shell scrolls with the keys', (tester) async {
    await tester.pumpMono(
      const MonoPageBody(child: SizedBox(height: 4000, child: Text('text'))),
      around: _wide,
      alignment: null,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(position.pixels, greaterThan(0));
  });

  testWidgets('a destination that goes away while its screen shows gives no error', (tester) async {
    Widget app(List<String> pages, int index) =>
        _shell(labels: pages, index: index, builder: (context, index) => Text('page ${pages[index]}'));
    await tester.pumpMono(app(['A', 'B', 'C', 'D'], 3), alignment: null);
    await tester.pumpMono(app(['A', 'B', 'C'], 0), alignment: null);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app-shell/keep: a new destination before the current one keeps the content', (tester) async {
    Widget app(List<String> pages, int index) => _shell(
      labels: pages,
      index: index,
      builder: (context, index) => MonoPageBody(child: SizedBox(height: 3000, child: Text('page ${pages[index]}'))),
    );
    await tester.pumpMono(app(['A', 'B', 'C'], 1), alignment: null);
    ScrollPosition position() => tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(MonoPageBody).hitTestable(), matching: find.byType(Scrollable)).first,
        )
        .position;
    position().jumpTo(500);
    await tester.pump();
    await tester.pumpMono(app(['New', 'A', 'B', 'C'], 2), alignment: null);
    expect(position().pixels, 500);
  });

  for (final keyboard in [1.0, 60.0]) {
    testWidgets('app-shell/focus-hidden: a keyboard bar of $keyboard px does not put the content below the tab bar', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpMono(
        _shell(
          builder: (context, index) => Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Focus(
                  focusNode: node,
                  child: const SizedBox(key: Key('field'), height: 44, width: 300),
                ),
              ),
            ),
          ),
        ),
        around: Around(padding: const EdgeInsets.only(top: 47, bottom: 34), keyboard: keyboard),
        alignment: null,
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const Key('field'))).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(MonoTabBar)).top),
      );
    });
  }

  testWidgets('app-shell/focus-hidden: MonoPageBody with a keyboard bar of 60 px ends above the tab bar', (
    tester,
  ) async {
    await tester.pumpMono(
      _shell(
        builder: (context, index) =>
            MonoPageBody(child: Column(children: [const SizedBox(height: 2000), _control('last')])),
      ),
      around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34), keyboard: 60),
      alignment: null,
    );
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('last')).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(MonoTabBar)).top - 48),
    );
  });

  testWidgets('app-shell/focus-hidden: Tab to a field below the tab bar with a keyboard bar of 60 px', (tester) async {
    await tester.pumpMono(
      _shell(
        builder: (context, index) =>
            MonoPageBody(child: Column(children: [for (var i = 0; i < 40; i++) _control('row $i')])),
      ),
      around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34), keyboard: 60),
      alignment: null,
    );
    await tester.click(find.text('row 0'));
    final bar = tester.getRect(find.byType(MonoTabBar)).top;
    for (var i = 0; i < 25; i++) {
      await tester.tab();
      await tester.pumpAndSettle();
      final name = _focused(tester)!;
      expect(tester.getRect(find.text(name)).top, lessThan(bar), reason: name);
    }
  });

  testWidgets('Back in the app bar of a phone goes back in the Navigator of the content', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      _shell(
        phoneHeader: const MonoAppBar.detail(title: 'Order 1047'),
        router: Navigator(
          key: navigator,
          onGenerateRoute: (_) => MonoPageRoute<void>(builder: (context) => const Text('first')),
        ),
      ),
      alignment: null,
    );
    navigator.currentState!.push(MonoPageRoute<void>(builder: (context) => const Text('second'))).ignore();
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    await tester.tap(find.byType(MonoIconButton).first);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('Back of the system goes back in the Navigator of the content', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      _shell(
        router: Navigator(
          key: navigator,
          onGenerateRoute: (_) => MonoPageRoute<void>(builder: (context) => const Text('first')),
        ),
      ),
      alignment: null,
    );
    navigator.currentState!.push(MonoPageRoute<void>(builder: (context) => const Text('second'))).ignore();
    await tester.pumpAndSettle();
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('app-shell/page-actions: controls of the package in the actions of a wide page', (tester) async {
    for (final Widget action in [
      MonoSegmentedControl<int>(
        label: 'Period',
        value: 1,
        onChanged: (_) {},
        segments: const [
          MonoSegment(value: 1, label: 'Day'),
          MonoSegment(value: 2, label: 'Week'),
        ],
      ),
      LayoutBuilder(builder: (context, constraints) => const SizedBox(width: 80, height: 40)),
      const MonoMeter(label: 'Space', value: 0.4),
    ]) {
      await tester.pumpMono(
        MonoPageHead(title: 'Page', text: 'Text', actions: [action]),
        around: _middle,
      );
      expect(tester.takeException(), isNull, reason: '${action.runtimeType}');
    }
  });

  testWidgets('a toast keeps out of a tab bar whose height changed while it did not show', (tester) async {
    Widget app(List<String> labels) => _shell(labels: labels, builder: (context, index) => const SizedBox.expand());
    await tester.pumpMono(app(['A', 'B', 'C']), alignment: null);
    await tester.pumpMono(app(['A', 'B', 'C']), around: _middle, alignment: null);
    await tester.pumpMono(app(['A very long label of a place', 'B', 'C', 'D', 'E']), around: _middle, alignment: null);
    await tester.pumpMono(app(['A very long label of a place', 'B', 'C', 'D', 'E']), alignment: null);
    final height = tester.getSize(find.byType(MonoTabBar)).height;
    expect(height, greaterThan(56));
    final layer = tester.state<ToastLayerState>(find.byType(ToastLayer));
    expect(layer.space.value.bottom, height);
  });

  testWidgets('app-shell/focus-stays: a text field in the content keeps its focus and text at a change of the width', (
    tester,
  ) async {
    Widget app() => _shell(
      builder: (context, index) => const MonoPageBody(child: MonoTextField(label: 'Name')),
    );
    await tester.pumpMono(app(), alignment: null);
    await tester.enterText(find.byType(EditableText), 'Sam');
    final node = FocusManager.instance.primaryFocus;
    for (final around in [_middle, _wide, const Around()]) {
      await tester.pumpMono(app(), around: around, alignment: null);
      expect(FocusManager.instance.primaryFocus, node);
      expect(find.text('Sam'), findsOneWidget);
    }
  });

  testWidgets('app-shell/new-screen: a press on a destination and a new page with an autofocus field', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      _shell(
        router: Navigator(
          key: navigator,
          onGenerateRoute: (_) => MonoPageRoute<void>(builder: (context) => const Text('first')),
        ),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.click(find.text('B'));
    navigator.currentState!
        .push(MonoPageRoute<void>(builder: (context) => const MonoTextField(label: 'Search', autofocus: true)))
        .ignore();
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoTextField>(), isNotNull);
  });

  testWidgets('app-shell/narrow: landscape of a small phone with safe areas at 200 %', (tester) async {
    await tester.pumpMono(
      _shell(
        labels: ['Overview', 'Orders', 'Products', 'Messages', 'Settings'],
        builder: (context, index) => const MonoPageBody(
          child: MonoPageHead(title: 'Orders', text: 'One line'),
        ),
      ),
      around: const Around(
        size: Size(667, 320),
        textSize: 2,
        padding: EdgeInsets.only(left: 47, right: 47, bottom: 21),
      ),
      alignment: null,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Orders').first).left, greaterThanOrEqualTo(47 + 16));
  });

  testWidgets('app-shell/keep: the pages, the scroll, and the focus of a Navigator stay', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    Widget app() => _shell(
      phoneHeader: const MonoAppBar.primary(title: 'A'),
      router: Navigator(
        key: navigator,
        onGenerateRoute: (_) => MonoPageRoute<void>(
          builder: (context) =>
              MonoPageBody(child: Column(children: [for (var i = 0; i < 60; i++) _control('row $i')])),
        ),
      ),
    );
    await tester.pumpMono(app(), around: _wide, alignment: null);
    await tester.click(find.text('row 5'));
    final position = tester
        .state<ScrollableState>(find.descendant(of: find.byType(MonoPageBody), matching: find.byType(Scrollable)).first)
        .position;
    position.jumpTo(100);
    await tester.pump();
    for (final around in [
      _middle,
      const Around(),
      const Around(size: Size(844, 390), padding: EdgeInsets.only(left: 47, right: 47)),
      _wide,
    ]) {
      await tester.pumpMono(app(), around: around, alignment: null);
      expect(position.pixels, 100, reason: '$around');
      expect(_focused(tester), '[row 5]', reason: '$around');
    }
  });

  testWidgets('a change of the width during a press on a destination', (tester) async {
    final selected = <int>[];
    Widget app() => _shell(onSelected: selected.add, builder: (context, index) => const SizedBox.expand());
    await tester.pumpMono(app(), alignment: null);
    final finger = await tester.startGesture(tester.getCenter(find.byType(DestinationControl).at(1)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpMono(app(), around: _middle, alignment: null);
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(selected, isEmpty);
  });

  testWidgets('app-shell/focus-stays: the shell goes away with the focus in a bar', (tester) async {
    await tester.pumpMono(_shell(builder: (context, index) => const SizedBox.expand()), around: _wide, alignment: null);
    await tester.click(find.text('B'));
    await tester.pumpMono(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final around in [const Around(), _middle]) {
    testWidgets('app-shell/page-motion-own: the page follows the finger from the start edge of the content, $around', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(
        _shell(
          router: Navigator(
            key: navigator,
            onGenerateRoute: (_) =>
                MonoPageRoute<void>(builder: (context) => const SizedBox.expand(child: Text('first'))),
          ),
        ),
        around: around,
        alignment: null,
      );
      navigator.currentState!
          .push(MonoPageRoute<void>(builder: (context) => const SizedBox.expand(child: Text('second'))))
          .ignore();
      await tester.pumpAndSettle();
      final place = tester.getTopLeft(find.text('second'));
      final finger = await tester.startGesture(place + const Offset(5, 300));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(45, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.getTopLeft(find.text('second')).dx, greaterThan(place.dx + 200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('second'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('app-shell/keep: a destination keeps its detail page and its focus when its label changes', (
    tester,
  ) async {
    Widget show(List<String> labels) => MonoAppShell(
      label: 'Main',
      groups: [
        MonoDestinationGroup(
          destinations: [
            for (final (index, label) in labels.indexed)
              MonoDestination(id: '$index', label: label, icon: const MonoIcon(MonoIcons.box)),
          ],
        ),
      ],
      currentIndex: 1,
      onSelected: (_) {},
      builder: (context, index) => MonoButton(
        onPressed: () => MonoAppShell.openDetail<void>(context, (context) => Text('detail $index')),
        child: Text('open $index'),
      ),
    );

    await tester.pumpMono(show(['Overview', 'Messages', 'Team']), around: _wide, alignment: null);
    await tester.tap(find.text('open 1'));
    await tester.pumpAndSettle();
    Focus.of(tester.element(find.text('Messages').last)).requestFocus();
    await tester.pumpAndSettle();
    expect(_focused(tester), 'Messages');
    await tester.pumpMono(show(['Overview', 'Inbox', 'Team']), around: _wide, alignment: null);
    expect(find.text('detail 1').hitTestable(), findsOneWidget);
    expect(_focused(tester), 'Inbox');
  });

  group('app-shell/page-push of the route', () {
    final nav = GlobalKey<NavigatorState>();
    double dx(WidgetTester t, String n) => t.getCenter(find.text(n)).dx;
    PageCanvas canvasOf(WidgetTester t, String n) =>
        t.widget(find.ancestor(of: find.text(n), matching: find.byType(PageCanvas)).first);
    Route<void> two() => MonoPageRoute<void>(builder: (_) => const Center(child: Text('two')));

    for (final size in [Windows.phone, Windows.tablet]) {
      testWidgets(
        'app-shell/page-push: 360 ms in and 280 ms out, ease-out, 30 % for the page below, and a black shade: $size',
        (tester) async {
          await tester.pumpMono(
            const Center(child: Text('one')),
            around: Around(size: size),
            alignment: null,
            navigatorKey: nav,
          );
          final mono = tester.monoAt(find.text('one'));
          final c = size.width / 2;
          nav.currentState!.push(two());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 90));
          final p = mono.easing.easeOut.transform(0.25);
          expect(dx(tester, 'two') - c, closeTo((1 - p) * size.width, 1));
          expect(dx(tester, 'one') - c, closeTo(-0.3 * p * size.width, 1));
          expect(canvasOf(tester, 'two').veil.withValues(alpha: 1), const Color(0xFF000000));
          expect(canvasOf(tester, 'two').veil.a, closeTo(0.3 * p, 0.01));
          await tester.pump(const Duration(milliseconds: 269));
          expect(tester.hasRunningAnimations, isTrue);
          await tester.pump(const Duration(milliseconds: 2));
          expect(dx(tester, 'two'), c);
          await tester.pumpAndSettle();
          nav.currentState!.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 70));
          expect(dx(tester, 'two') - c, closeTo(p * size.width, 1));
        },
      );
    }

    for (final isKey in [true, false]) {
      testWidgets('app-shell/page-push-input: a ${isKey ? 'key' : 'press'} does not end a push', (tester) async {
        await tester.pumpMono(const Center(child: Text('one')), alignment: null, navigatorKey: nav);
        nav.currentState!.push(two());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final before = dx(tester, 'two');
        if (isKey) {
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        } else {
          await tester.tapAt(const Offset(300, 700));
        }
        await tester.pump();
        expect(dx(tester, 'two'), closeTo(before, 1));
        await tester.pumpAndSettle();
      });
    }
  });

  group('app-shell/page-push on a phone', () {
    late int below;
    late int above;

    double dx(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dx;

    /// Starts to open the detail page of the shell.
    Future<void> open(WidgetTester tester, {TextDirection direction = TextDirection.ltr}) async {
      below = above = 0;
      await tester.pumpMono(
        _shell(
          builder: (context, _) => Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => below++,
                  child: const ColoredBox(
                    color: Color(0x00000000),
                    child: SizedBox.expand(key: ValueKey('list')),
                  ),
                ),
              ),
              Center(
                child: MonoButton(
                  onPressed: () => MonoAppShell.openDetail<void>(
                    context,
                    (context) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => above++,
                      child: const SizedBox.expand(key: ValueKey('detail')),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ],
          ),
        ),
        around: Around(direction: direction),
        alignment: null,
      );
      await tester.tap(find.text('open'));
      await tester.pump();
    }

    final list = find.byKey(const ValueKey('list'));
    final detail = find.byKey(const ValueKey('detail'));
    final bar = find.byType(MonoTabBar);

    testWidgets('app-shell/page-push: a detail page comes in for 360 ms and goes back in 280 ms, with the tab bar', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final side = direction == TextDirection.ltr ? 1 : -1;
        await open(tester, direction: direction);
        await tester.pump(const Duration(milliseconds: 100));
        final page = dx(tester, detail) * side;
        expect(page, allOf(greaterThan(0), lessThan(390)));
        final moved = dx(tester, list) * side;
        expect(moved, closeTo(-0.3 * (390 - page), 1));
        // The bar belongs to the page below, thus it moves with it.
        expect(dx(tester, bar) * side, closeTo(moved, 1));
        await tester.pump(const Duration(milliseconds: 255));
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pump(const Duration(milliseconds: 6));
        await tester.pump();
        expect(dx(tester, detail), 0);
        await tester.pumpAndSettle();

        await tester.binding.handlePopRoute();
        await tester.idle();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 275));
        expect(detail, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 6));
        await tester.pump();
        expect(detail, findsNothing);
        expect(dx(tester, list), 0);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('app-shell/page-push-input: a press goes to the page that the user goes to, and the push continues', (
      tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(milliseconds: 40));
      final page = dx(tester, detail);
      expect(page, greaterThan(20));
      await tester.tapAt(const Offset(4, 200));
      expect(below, 0);
      await tester.pump(const Duration(milliseconds: 10));
      expect(dx(tester, detail), allOf(greaterThan(0), lessThan(page)));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(4, 200));
      expect((above, below), (1, 0));

      await tester.binding.handlePopRoute();
      await tester.idle();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(dx(tester, detail), greaterThan(20));
      await tester.tapAt(const Offset(4, 200));
      expect((above, below), (1, 1));
      await tester.pumpAndSettle();
      expect(detail, findsNothing);
    });

    testWidgets('app-shell/page-push-gesture: a detail page follows the finger, and it comes back before one half', (
      tester,
    ) async {
      await open(tester);
      await tester.pumpAndSettle();
      for (final (distance, stays) in const [(120.0, true), (240.0, false)]) {
        final finger = await tester.startGesture(const Offset(4, 400));
        // The first part is the slop of the drag.
        for (var moved = 0.0; moved < distance; moved += 20) {
          await finger.moveBy(const Offset(20, 0));
          await tester.pump(const Duration(milliseconds: 100));
        }
        final page = dx(tester, detail);
        expect(page, closeTo(distance, 21));
        expect(dx(tester, list), closeTo(-0.3 * (390 - page), 1));
        await finger.up();
        await tester.pumpAndSettle();
        expect(detail, stays ? findsOneWidget : findsNothing);
      }
      expect(dx(tester, list), 0);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
  });

  testWidgets('two destinations with the same label give a clear error', (tester) async {
    await tester.pumpMono(
      MonoAppShell(
        label: 'Main',
        groups: [
          MonoDestinationGroup(label: 'Shop', destinations: [_d('Overview'), _d('Orders')]),
          MonoDestinationGroup(label: 'Team', destinations: [_d('Overview')]),
        ],
        currentIndex: 0,
        onSelected: (_) {},
        builder: (context, index) => const SizedBox.expand(),
      ),
      around: _wide,
      alignment: null,
    );
    expect('${tester.takeException()}', contains('id "Overview"'));
  });

  group('app-shell/scroll-top: on a computer, a destination with two lists with no controller', () {
    Widget list(String name) => ListView.builder(itemCount: 100, itemBuilder: (_, row) => Text('$name $row'));
    final pages = <String, Widget>{
      'next to each other': Row(
        children: [
          Expanded(child: list('b')),
          SizedBox(width: 200, child: list('a')),
        ],
      ),
      'in tabs': MonoTabs<int>(
        label: 'Lists',
        expands: true,
        tabs: [
          MonoTab(value: 1, label: 'First', panel: list('a')),
          MonoTab(value: 2, label: 'Second', panel: list('b')),
        ],
      ),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      testWidgets('$name: each list scrolls, and a press on the current destination scrolls the list that shows', (
        tester,
      ) async {
        await tester.pumpMono(
          MonoAppShell(
            label: 'Main',
            groups: const [
              MonoDestinationGroup(
                destinations: [
                  MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.box)),
                  MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.bag)),
                ],
              ),
            ],
            currentIndex: 0,
            onSelected: (_) {},
            builder: (context, index) => page,
          ),
          around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
          alignment: null,
        );
        if (name == 'in tabs') {
          await tester.tap(find.text('Second'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        final row = find.text('b 3').hitTestable();
        final place = tester.getRect(row);
        await tester.sendEventToBinding(
          PointerScrollEvent(position: tester.getCenter(row), scrollDelta: const Offset(0, 400)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(row, findsNothing);
        await tester.tap(find.text('Overview').first);
        await tester.pumpAndSettle();
        expect(tester.getRect(row), place);
      }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows}));
    }
  });

  testWidgets(
    'app-shell/keep: a page of a phone at its end stays at its place in the fade and after the return, also when the '
    'other destination has a higher bar',
    (tester) async {
      final names = ['Orders', 'Products', 'Sales'];
      var index = 0;
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return MonoAppShell(
              label: 'Main',
              groups: [
                MonoDestinationGroup(destinations: [for (final name in names) _d(name)]),
              ],
              currentIndex: index,
              onSelected: (_) {},
              phoneHeaderBuilder: (context, index) => switch (index) {
                0 => MonoAppBar.primary(title: names[0]),
                1 => MonoAppBar.account(switcher: Text(names[1])),
                _ => const SizedBox(height: 180, child: Text('A high bar')),
              },
              builder: (context, index) => MonoPageBody(
                head: MonoPageHead(title: names[index]),
                child: Column(children: [const SizedBox(height: 2000), Text('End of $index')]),
              ),
            );
          },
        ),
        around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
        alignment: null,
      );
      for (final from in [0, 1, 2]) {
        set(() => index = from);
        await tester.pumpAndSettle();
        final end = find.text('End of $from');
        final position = Scrollable.of(tester.element(end)).position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        final place = tester.getRect(end), pixels = position.pixels;
        for (final other in [0, 1, 2]) {
          set(() => index = other);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 30));
          if (end.evaluate().isNotEmpty) expect(tester.getRect(end), place, reason: '$from to $other, in the fade');
          await tester.pumpAndSettle();
        }
        set(() => index = from);
        await tester.pumpAndSettle();
        expect(position.pixels, pixels, reason: '$from');
        expect(tester.getRect(end), place, reason: '$from');
      }
    },
  );
}
