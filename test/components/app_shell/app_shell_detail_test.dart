import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/app/toast_layer.dart';
import 'package:monorithm_ui/src/base/fit_row.dart';

import '../../common/common_tests.dart';

const _phone = Around();
const _side = Around(size: Size(844, 390));
const _tablet = Around(size: Size(834, 1194));
const _wide = Around(size: Size(1440, 900), density: MonoDensity.pointer);

const _names = ['Overview', 'Orders', 'Products'];
final _groups = [
  MonoDestinationGroup(
    label: 'Sell',
    destinations: [for (final name in _names) MonoDestination(label: name, icon: const MonoIcon(MonoIcons.box))],
  ),
];
const _header = MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop'));

Widget _button(String name, VoidCallback onPressed) => MonoButton(onPressed: onPressed, child: Text(name));

Widget _detail(int order) => Builder(
  builder: (context) => MonoPageBody(
    appBar: MonoAppBar.detail(title: 'Order $order', backTo: 'Orders'),
    child: Column(
      children: [
        Text('Body of $order'),
        _button(
          'Sheet of $order',
          () => showMonoSheet<void>(context: context, title: 'Filter', builder: (_) => const Text('In sheet')),
        ),
      ],
    ),
  ),
);

/// A small app. The first level of a destination has a list with a detail page for each row, or [first].
class _Shop extends StatefulWidget {
  const _Shop({super.key, this.first, this.observers, this.headerAction});

  final WidgetBuilder? first;
  final List<NavigatorObserver> Function(MonoDestination destination)? observers;
  final ValueChanged<BuildContext>? headerAction;

  @override
  State<_Shop> createState() => _ShopState();
}

class _ShopState extends State<_Shop> {
  int index = 0;

  void go(int next) => setState(() => index = next);

  @override
  Widget build(BuildContext context) => MonoAppShell(
    label: 'Main',
    groups: _groups,
    currentIndex: index,
    onSelected: go,
    observersBuilder: widget.observers,
    header: _header,
    phoneHeaderBuilder: (context, index) => widget.headerAction == null
        ? MonoAppBar.primary(title: _names[index])
        : MonoAppBar.header(child: Builder(builder: (context) => _button('Help', () => widget.headerAction!(context)))),
    builder: (context, index) => index == 0 && widget.first != null
        ? widget.first!(context)
        : MonoPageBody(
            child: Column(
              children: [
                MonoPageHead(title: '${_names[index]} page'),
                for (var row = 0; row < 20; row++)
                  _button(
                    'row $index $row',
                    () => MonoAppShell.openDetail<void>(context, (_) => _detail(row)).ignore(),
                  ),
              ],
            ),
          ),
  );
}

/// A shell with a router. The detail page is the same as with [MonoAppShell.openDetail].
class _RouterShop extends StatefulWidget {
  const _RouterShop({super.key});

  @override
  State<_RouterShop> createState() => _RouterShopState();
}

class _RouterShopState extends State<_RouterShop> {
  bool _isOpen = false;

  void open() => setState(() => _isOpen = true);

  @override
  Widget build(BuildContext context) => MonoAppShell.router(
    label: 'Main',
    groups: _groups,
    currentIndex: 0,
    onSelected: (_) {},
    detail: _isOpen,
    header: _header,
    phoneHeader: _isOpen ? null : const MonoAppBar.primary(title: 'Overview'),
    child: Navigator(
      pages: [
        const MonoPage<void>(
          key: ValueKey('list'),
          child: MonoPageBody(child: Text('List')),
        ),
        if (_isOpen) MonoPage<void>(key: const ValueKey('detail'), child: _detail(3)),
      ],
      onDidRemovePage: (page) {
        if (_isOpen && page.key == const ValueKey('detail')) setState(() => _isOpen = false);
      },
    ),
  );
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> with RestorationMixin {
  final RestorableInt _value = RestorableInt(0);

  @override
  String get restorationId => 'counter';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) => registerForRestoration(_value, 'value');

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _button('count ${_value.value}', () => setState(() => _value.value++));
}

class _Names extends NavigatorObserver {
  final List<String?> pushed = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route.settings.name);
}

/// The text sizes of Android 14 at 200 %: a large size does not change.
class _AndroidScaler extends TextScaler {
  const _AndroidScaler();

  @override
  double scale(double fontSize) => fontSize >= 100 ? fontSize : fontSize * 2;

  @override
  // The method is abstract in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => 2;
}

void main() {
  Finder on(Finder finder) => finder.hitTestable();
  final body = find.text('Body of 3');
  final tabBar = find.byType(MonoTabBar);

  Future<void> open(WidgetTester tester, {Around around = _phone, Widget app = const _Shop()}) async {
    await tester.pumpMono(app, around: around, alignment: null);
    await tester.tap(on(find.text('row 0 3')));
    await tester.pumpAndSettle();
    expect(on(body), findsOneWidget);
  }

  testWidgets('app-shell/detail: a detail page of a phone stays in its destination when the user turns the phone', (
    tester,
  ) async {
    await open(tester);
    expect(tester.getSize(find.byType(MonoPageBody).last), const Size(390, 844));
    expect(on(tabBar), findsNothing);
    await tester.pumpMono(const _Shop(), around: _side, alignment: null);
    expect(on(body), findsOneWidget);
    expect(on(find.byType(MonoNavigationRail)), findsOneWidget);
    await tester.pumpMono(const _Shop(), alignment: null);
    expect(tester.getSize(find.byType(MonoPageBody).last), const Size(390, 844));
    expect(on(tabBar), findsNothing);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(on(find.text('row 0 3')), findsOneWidget);
    expect(on(tabBar), findsOneWidget);
  });

  testWidgets('app-shell/detail: with a detail page open on a phone, a new currentIndex shows its destination', (
    tester,
  ) async {
    final app = GlobalKey<_ShopState>();
    await open(tester, app: _Shop(key: app));
    final place = tester.getRect(find.byType(MonoPageBody).last);
    app.currentState!.go(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // The old page does not move while the new content comes in.
    expect(tester.getRect(find.ancestor(of: body, matching: find.byType(MonoPageBody))), place);
    await tester.pumpAndSettle();
    expect(on(find.text('row 1 3')), findsOneWidget);
    expect(on(tabBar), findsOneWidget);
    // The page is there again when the user goes back to its destination.
    await tester.tap(find.descendant(of: tabBar, matching: find.text('Overview')).last);
    await tester.pumpAndSettle();
    expect(on(body), findsOneWidget);
    expect(on(tabBar), findsNothing);
  });

  testWidgets('app-shell/detail: openDetail with the context of the shell itself keeps the sidebar', (tester) async {
    await tester.pumpMono(const _Shop(), around: _wide, alignment: null);
    MonoAppShell.openDetail<void>(tester.element(find.byType(MonoAppShell)), (_) => _detail(3)).ignore();
    await tester.pumpAndSettle();
    expect(on(body), findsOneWidget);
    expect(on(find.byType(MonoSidebar)), findsOneWidget);
  });

  group('app-shell/detail: openDetail from a surface:', () {
    testWidgets('a side sheet opens the page next to it, and the sidebar stays', (tester) async {
      await open(tester, around: _wide);
      await tester.tap(find.text('Sheet of 3'));
      await tester.pumpAndSettle();
      MonoAppShell.openDetail<void>(tester.element(find.text('In sheet')), (_) => _detail(4)).ignore();
      await tester.pumpAndSettle();
      expect(on(find.text('Body of 4')), findsOneWidget);
      expect(on(find.text('In sheet')), findsOneWidget);
      expect(on(find.byType(MonoSidebar)), findsOneWidget);
    });

    testWidgets('a sheet that covers the page gets the page above it', (tester) async {
      await open(tester);
      await tester.tap(find.text('Sheet of 3'));
      await tester.pumpAndSettle();
      MonoAppShell.openDetail<void>(tester.element(find.text('In sheet')), (_) => _detail(4)).ignore();
      await tester.pumpAndSettle();
      expect(on(find.text('Body of 4')), findsOneWidget);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(on(find.text('In sheet')), findsOneWidget);
    });

    testWidgets('a sheet that closes opens the page in the destination', (tester) async {
      await open(tester);
      await tester.tap(find.text('Sheet of 3'));
      await tester.pumpAndSettle();
      final sheet = tester.element(find.text('In sheet'));
      Navigator.of(sheet).pop();
      MonoAppShell.openDetail<void>(sheet, (_) => _detail(4)).ignore();
      await tester.pumpAndSettle();
      expect(on(find.text('Body of 4')), findsOneWidget);
      await tester.pumpMono(const _Shop(), around: _tablet, alignment: null);
      expect(on(find.byType(MonoNavigationRail)), findsOneWidget);
    });

    testWidgets('with no shell, an assertion tells it', (tester) async {
      await tester.pumpMono(const Text('No shell'));
      expect(
        () => MonoAppShell.openDetail<void>(tester.element(find.text('No shell')), (_) => _detail(4)),
        throwsA(isA<AssertionError>().having((error) => '${error.message}', 'message', contains('No MonoAppShell'))),
      );
    });
  });

  testWidgets('app-shell/page-push: all the bars of a phone move with the first level, and come back with it', (
    tester,
  ) async {
    await tester.pumpMono(const _Shop(), alignment: null);
    final title = find.descendant(of: find.byType(MonoAppBar), matching: find.text('Overview'));
    final row = find.text('row 0 3', skipOffstage: false);
    // The center, because a pressed button is a little smaller.
    Offset place(Finder finder) => tester.getCenter(finder);
    final starts = [place(title), place(tabBar), place(row)];
    await tester.tap(find.text('row 0 3'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final now = [place(title), place(tabBar), place(row)];
    final moved = now.first.dx - starts.first.dx;
    expect(moved, lessThan(-20));
    for (final (i, center) in now.indexed) {
      expect(center, offsetMoreOrLessEquals(starts[i].translate(moved, 0), epsilon: 0.1));
    }
    // The title of the page does not come into the content below.
    expect(find.text('Overview page'), findsNothing);
    await tester.pumpAndSettle();
    await tester.systemBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final back = place(tabBar).dx - starts[1].dx;
    expect(back, allOf(lessThan(-5), closeTo(place(row).dx - starts.last.dx, 0.1)));
    await tester.pumpAndSettle();
    expect([place(title), place(tabBar), place(row)], starts);
  });

  testWidgets('app-shell/page-push: a page of a window that became narrow stays at its place while it goes back', (
    tester,
  ) async {
    await open(tester, around: _tablet);
    await tester.pumpMono(const _Shop(), alignment: null);
    final page = find.byType(MonoPageBody).last;
    final before = tester.getRect(page);
    await tester.tap(find.bySemanticsLabel(RegExp('Back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final after = tester.getRect(page);
    expect((after.top, after.bottom), (before.top, before.bottom));
    await tester.pumpAndSettle();
    expect(tester.getSize(tabBar).width, 390);
  });

  testWidgets('app-shell/page-push: with a router on a phone, the bar of a page moves with its page', (tester) async {
    final app = GlobalKey<_RouterShopState>();
    await tester.pumpMono(
      _RouterShop(key: app),
      around: _phone.copyWith(padding: const EdgeInsets.only(top: 47, bottom: 34)),
      alignment: null,
    );
    app.currentState!.open();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Sample shop'), findsNothing);
    // The bars of the first level are below the page.
    expect(find.text('Overview').first, findsOneWidget);
    expect(tabBar, findsOneWidget);
    final page = tester.getRect(find.ancestor(of: body, matching: find.byType(MonoPageBody)));
    expect(page.left, greaterThan(200));
    expect(tester.getRect(find.text('Order 3')).center.dx, closeTo(page.center.dx, 1));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Order 3')).top, greaterThan(47));
  });

  testWidgets('app-shell/detail: one detail page operates with a router in each window: it has one Back', (
    tester,
  ) async {
    for (final around in [_phone, _side, _tablet, _wide]) {
      final app = GlobalKey<_RouterShopState>();
      await tester.pumpMono(_RouterShop(key: app), around: around, alignment: null);
      app.currentState!.open();
      await tester.pumpAndSettle();
      expect(on(body), findsOneWidget);
      final back = find.bySemanticsLabel(RegExp('Back'));
      expect(back, findsOneWidget, reason: '$around');
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(on(find.text('List')), findsOneWidget);
      expect(find.byType(MonoTabBar), around == _phone ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('app-shell/content: below the bar of a page of a phone, there are 16 px, also with a notch', (
    tester,
  ) async {
    await open(tester, around: _phone.copyWith(padding: const EdgeInsets.only(top: 47, bottom: 34)));
    final bar = tester.getRect(on(find.byType(MonoAppBar)));
    expect(bar.top, 0);
    expect(tester.getRect(body).top - bar.bottom, closeTo(16, 1));
  });

  testWidgets('app-shell/page-title: the app bar of a page body tells the page head about its title', (tester) async {
    Widget page(MonoAppBar bar) => MonoPageBody(
      appBar: bar,
      child: const MonoPageHead(title: 'Order 1047', text: 'Paid'),
    );
    await tester.pumpMono(page(const MonoAppBar.detail(title: 'Order 1047')), alignment: null);
    expect(find.text('Order 1047'), findsOneWidget);
    await tester.pumpMono(page(_header), alignment: null);
    expect(find.text('Order 1047'), findsOneWidget);
  });

  testWidgets('app-shell/page-head: the space for the title follows the text size, also with the scale of Android 14', (
    tester,
  ) async {
    Future<double> space(TextScaler scaler) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: MonoPageHead(title: 'Orders', actions: [_button('Export', () {})]),
          ),
        ),
        around: _tablet,
        alignment: null,
      );
      return tester.widget<FitRow>(find.byType(FitRow)).minTextWidth;
    }

    final normal = await space(TextScaler.noScaling);
    expect(await space(const TextScaler.linear(2)), normal * 2);
    expect(await space(const _AndroidScaler()), normal * 2);
  });

  testWidgets('app-shell/page-title: a screen reader of Android gets the name of a page that has only a page head', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final (platform, names) in [(TargetPlatform.android, true), (TargetPlatform.iOS, false)]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpMono(
        MonoPageBody(
          key: ValueKey(platform),
          child: const MonoPageHead(title: 'Order 1047'),
        ),
        around: _tablet,
        alignment: null,
      );
      final node = tester.semanticsOf(find.text('Order 1047'));
      debugDefaultTargetPlatformOverride = null;
      expect((node.label, node.headingLevel, node.flagsCollection.namesRoute), ('Order 1047', 1, names));
    }
    semantics.dispose();
  });

  testWidgets('app-shell/role: a detail page on a phone is in the main region', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    var regions = 0;
    var isIn = false;
    for (SemanticsNode? node = tester.getSemantics(body); node != null; node = node.parent) {
      if (node.getSemanticsData().role == SemanticsRole.main) regions++;
      isIn = true;
    }
    semantics.dispose();
    expect((isIn, regions), (true, 1));
  });

  testWidgets('app-shell/new-screen: a link in the content gives the focus to the new content, also after Tab went '
      'through the navigation', (tester) async {
    final app = GlobalKey<_ShopState>();
    await tester.pumpMono(
      _Shop(
        key: app,
        first: (_) => MonoPageBody(child: _button('All orders', () => app.currentState!.go(1))),
      ),
      around: _wide,
      alignment: null,
    );
    bool isInContent() =>
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoPageBody>() != null ||
        FocusManager.instance.primaryFocus!.ancestors.any((node) => node.debugLabel == 'MonoAppShell content');
    // The link of the shell, the toggle, three destinations, and the link in the content.
    await tester.tab(times: 6);
    expect(isInContent(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(on(find.text('row 1 0')), findsOneWidget);
    var inBar = false;
    FocusManager.instance.primaryFocus!.context!.visitAncestorElements(
      (element) => !(inBar = element.widget is MonoSidebar || element.widget is MonoAppBar),
    );
    expect(inBar, isFalse, reason: '${FocusManager.instance.primaryFocus}');
  });

  testWidgets('app-shell/new-screen: a control of the bar of a phone gets the focus back after its detail page', (
    tester,
  ) async {
    await tester.pumpMono(
      _Shop(headerAction: (context) => MonoAppShell.openDetail<void>(context, (_) => _detail(3)).ignore()),
      alignment: null,
    );
    bool isOnHelp() =>
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoButton>()?.child is Text &&
        find
            .descendant(
              of: find.byElementPredicate((e) => e == FocusManager.instance.primaryFocus!.context),
              matching: find.text('Help'),
            )
            .evaluate()
            .isNotEmpty;
    for (var i = 0; i < 4 && !isOnHelp(); i++) {
      await tester.tab();
    }
    expect(isOnHelp(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(on(body), findsOneWidget);
    expect(isOnHelp(), isFalse);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(isOnHelp(), isTrue, reason: '${FocusManager.instance.primaryFocus}');
  });

  testWidgets('tab-bar/reselect: a press on the current destination moves a list with no controller to its top', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpMono(
        _Shop(
          key: ValueKey(platform),
          first: (_) => ListView.builder(itemCount: 100, itemBuilder: (_, row) => Text('line $row')),
        ),
        alignment: null,
      );
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)),
      );
      scroll.position.jumpTo(600);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: tabBar, matching: find.text('Overview')).last);
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
      expect(scroll.position.pixels, 0, reason: platform.name);
    }
  });

  testWidgets('the state of a destination comes back after the system stopped the app', (tester) async {
    await tester.pumpWidget(
      MonoApp(
        restorationScopeId: 'app',
        onGenerateRoute: (settings) => MonoPageRoute<void>(
          settings: settings,
          builder: (_) => _Shop(first: (_) => const _Counter()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(on(find.text('count 0')));
    await tester.pumpAndSettle();
    await tester.restartAndRestore();
    await tester.pumpAndSettle();
    expect(on(find.text('count 1')), findsOneWidget);
  });

  testWidgets('each destination has its own observers, and a detail page can have a name', (tester) async {
    final observers = <String, _Names>{};
    final app = GlobalKey<_ShopState>();
    await tester.pumpMono(
      _Shop(
        key: app,
        observers: (destination) {
          expect(observers.containsKey(destination.id), isFalse, reason: 'one time for each destination');
          return [observers[destination.id] = _Names()];
        },
        first: (context) => _button(
          'Open',
          () => MonoAppShell.openDetail<void>(
            context,
            (_) => _detail(3),
            settings: const RouteSettings(name: 'order'),
          ).ignore(),
        ),
      ),
      alignment: null,
    );
    app.currentState!.go(1);
    await tester.pumpAndSettle();
    app.currentState!.go(0);
    await tester.pumpAndSettle();
    await tester.tap(on(find.text('Open')));
    await tester.pumpAndSettle();
    expect(observers.keys, ['Overview', 'Orders']);
    expect(observers['Overview']!.pushed.last, 'order');
    Navigator.of(tester.element(body)).popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    expect(on(find.text('Open')), findsOneWidget);
  });

  testWidgets('sidebar/scroll: a finger on the sidebar moves the content', (tester) async {
    await tester.pumpMono(const _Shop(), around: _wide.copyWith(size: const Size(1440, 500)), alignment: null);
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: find.byType(MonoPageBody), matching: find.byType(Scrollable)).first,
    );
    await tester.drag(find.byType(MonoSidebar), const Offset(0, -120));
    expect(scroll.position.pixels, greaterThan(90));
  });

  testWidgets('the toasts keep out of the tab bar only while it shows, also after larger text below a detail page', (
    tester,
  ) async {
    double reserved() => tester.widget<ToastSpace>(find.byType(ToastSpace, skipOffstage: false).first).bottom;
    await tester.pumpMono(const _Shop(), alignment: null);
    final normal = reserved();
    await open(tester);
    expect(reserved(), 0);
    await tester.pumpMono(const _Shop(), around: _phone.copyWith(textSize: 2), alignment: null);
    expect(tester.takeException(), isNull);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(reserved(), greaterThanOrEqualTo(normal));
    expect(reserved(), tester.getSize(tabBar).height);
  });
}
