import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

const _phone = Around(padding: EdgeInsets.only(top: 47, bottom: 34));

/// The app of a developer with a router. It can show a detail page above the list, or in place of it.
class _Shop extends StatefulWidget {
  const _Shop({super.key, this.starts = false, this.keepsList = true, this.motion = true, this.header});

  final bool starts;
  final bool keepsList;
  final bool motion;
  final Widget? header;

  @override
  State<_Shop> createState() => _ShopState();
}

class _ShopState extends State<_Shop> {
  late bool _isOpen = widget.starts;
  int _index = 0;

  void open() => setState(() => _isOpen = true);

  void close() => setState(() => _isOpen = false);

  void leave() => setState(() {
    _isOpen = false;
    _index = 1;
  });

  @override
  Widget build(BuildContext context) {
    const detail = MonoPageBody(
      appBar: MonoAppBar.detail(title: 'Order 3', backTo: 'Orders'),
      child: Text('Body of 3'),
    );
    return MonoAppShell.router(
      label: 'Main',
      groups: [
        MonoDestinationGroup(
          destinations: [
            for (final name in ['Orders', 'Products', 'Sales'])
              MonoDestination(label: name, icon: const MonoIcon(MonoIcons.box)),
          ],
        ),
      ],
      currentIndex: _index,
      onSelected: (_) {},
      detail: _isOpen,
      header: widget.header,
      phoneHeader: _isOpen ? null : MonoAppBar.primary(title: 'First $_index'),
      child: Navigator(
        pages: [
          if (widget.keepsList || !_isOpen)
            MonoPage<void>(
              key: ValueKey('list $_index'),
              child: MonoPageBody(child: Text('List $_index')),
            ),
          if (_isOpen)
            widget.motion
                ? const MonoPage<void>(key: ValueKey('detail'), child: detail)
                : const _StillPage(key: ValueKey('detail'), child: detail),
        ],
        onDidRemovePage: (page) {
          if (_isOpen && page.key == const ValueKey('detail')) close();
        },
      ),
    );
  }
}

/// A page of the app with no motion.
class _StillPage extends Page<void> {
  const _StillPage({super.key, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => child,
  );
}

void main() {
  final list = find.text('List 0', skipOffstage: false);
  final title = find.text('First 0');
  final tabBar = find.byType(MonoTabBar);
  // In the first frame of a push, the page is in the tree, and the app does not draw it.
  final page = find.ancestor(
    of: find.text('Body of 3', skipOffstage: false),
    matching: find.byType(MonoPageBody, skipOffstage: false),
  );
  const steps = [0, 16, 44, 100];

  Future<_ShopState> start(WidgetTester tester, _Shop Function(Key key) app, {Around around = _phone}) async {
    final key = GlobalKey<_ShopState>();
    await tester.pumpMono(app(key), around: around, alignment: null);
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  void expectAtRest(WidgetTester tester) {
    expect(title.hitTestable(), findsOneWidget);
    expect(tabBar.hitTestable(), findsOneWidget);
    expect(find.text('Body of 3'), findsNothing);
    expect(tester.getRect(find.byType(MonoAppBar)).top, 0);
    expect(tester.getRect(tabBar).bottom, _phone.size.height);
  }

  testWidgets('app-shell/page-push: with a router, the bars of a phone move with the first level, and nothing jumps', (
    tester,
  ) async {
    final app = await start(tester, (key) => _Shop(key: key));
    final place = tester.getRect(list);
    final bars = tester.getRect(tabBar);
    // The bars and the list have the same distance at each time.
    void expectOneLevel(String reason) {
      final at = tester.getRect(list);
      expect(at.top, closeTo(place.top, 1), reason: reason);
      expect(title, findsOneWidget, reason: reason);
      expect(tabBar, findsOneWidget, reason: reason);
      expect(tester.getRect(tabBar).left - at.left, closeTo(bars.left - place.left, 1), reason: reason);
      expect(tester.getRect(tabBar).bottom, closeTo(bars.bottom, 1), reason: reason);
      final body = tester.getRect(page);
      expect((body.top, body.bottom), (0, _phone.size.height), reason: reason);
    }

    app.open();
    for (final step in steps) {
      await tester.pump(Duration(milliseconds: step));
      expectOneLevel('push, $step ms');
    }
    await tester.pumpAndSettle();
    expect(tabBar.hitTestable(), findsNothing);
    expect(title.hitTestable(), findsNothing);
    await tester.systemBack();
    for (final step in steps) {
      await tester.pump(Duration(milliseconds: step));
      expectOneLevel('back, $step ms');
    }
    await tester.pumpAndSettle();
    expectAtRest(tester);
    expect(tester.getRect(list), place);
  });

  testWidgets('app-shell/page-push: the finger that goes back shows the bars below the page', (tester) async {
    final app = await start(tester, (key) => _Shop(key: key));
    final place = tester.getRect(list);
    app.open();
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(4, 400));
    for (var step = 0; step < 6; step++) {
      await finger.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(title, findsOneWidget);
    expect(tabBar, findsOneWidget);
    expect(tester.getRect(list).top, closeTo(place.top, 1));
    expect(tester.getRect(page).left, greaterThan(100));
    await finger.up();
    await tester.pumpAndSettle();
    expectAtRest(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('app-shell/page-push: after a turn of the phone, the finger that goes back shows the bar of the phone', (
    tester,
  ) async {
    const header = MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop'));
    final key = GlobalKey<_ShopState>();
    final app = _Shop(key: key, header: header);
    await tester.pumpMono(app, around: const Around(size: Size(932, 430)), alignment: null);
    expect(find.text('Sample shop').hitTestable(), findsOneWidget);
    expect(title, findsNothing);
    key.currentState!.open();
    await tester.pumpAndSettle();
    await tester.pumpMono(app, around: _phone, alignment: null);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(const Offset(4, 400));
    for (var step = 0; step < 6; step++) {
      await finger.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Sample shop'), findsNothing);
    expect(title, findsOneWidget);
    await finger.up();
    await tester.pumpAndSettle();
    expectAtRest(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('app-shell/page-push: with a router that starts at the detail page, Back brings the bars', (
    tester,
  ) async {
    await start(tester, (key) => _Shop(key: key, starts: true));
    expect(tabBar.hitTestable(), findsNothing);
    await tester.systemBack();
    for (final step in steps) {
      await tester.pump(Duration(milliseconds: step));
      final body = tester.getRect(page);
      expect((body.top, body.bottom), (0, _phone.size.height), reason: '$step ms');
    }
    await tester.pumpAndSettle();
    expectAtRest(tester);
  });

  for (final (name, app) in [
    ('takes the place of the list', (Key key) => _Shop(key: key, keepsList: false)),
    ('has no motion', (Key key) => _Shop(key: key, motion: false)),
  ]) {
    testWidgets('app-shell/page-push: a detail page of a router that $name has no bar, and the bars come back', (
      tester,
    ) async {
      final shop = await start(tester, app);
      final place = tester.getRect(list);
      for (var turn = 0; turn < 2; turn++) {
        shop.open();
        await tester.pumpAndSettle();
        expect(tabBar.hitTestable(), findsNothing);
        final body = tester.getRect(page);
        expect((body.top, body.bottom), (0, _phone.size.height));
        shop.close();
        await tester.pumpAndSettle();
        expectAtRest(tester);
        expect(tester.getRect(list), place);
      }
    });
  }

  testWidgets('app-shell/page-push: the app goes from a detail page of a router to a different destination', (
    tester,
  ) async {
    final app = await start(tester, (key) => _Shop(key: key));
    app.open();
    await tester.pumpAndSettle();
    app.leave();
    await tester.pumpAndSettle();
    expect(find.text('First 1').hitTestable(), findsOneWidget);
    expect(find.text('List 1').hitTestable(), findsOneWidget);
    expect(tabBar.hitTestable(), findsOneWidget);
    app.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('First 1'), findsOneWidget);
    expect(tabBar, findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('app-shell/page-push: in a wide window, the bars of the shell stay at a push of a router', (
    tester,
  ) async {
    final app = await start(
      tester,
      (key) => _Shop(key: key),
      around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
    );
    final bar = tester.getRect(find.byType(MonoSidebar));
    app.open();
    for (final step in steps) {
      await tester.pump(Duration(milliseconds: step));
      expect(tester.getRect(find.byType(MonoSidebar)), bar);
    }
    await tester.pumpAndSettle();
    app.close();
    await tester.pumpAndSettle();
    expect(find.text('List 0').hitTestable(), findsOneWidget);
  });
}
