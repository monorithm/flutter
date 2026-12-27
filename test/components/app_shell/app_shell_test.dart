import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/page_look.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/base/destination_control.dart';
import 'package:monorithm_ui/src/base/fit_row.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_bar/app_bar.dart';
import 'package:monorithm_ui/src/components/app_shell/app_shell.dart';
import 'package:monorithm_ui/src/components/app_shell/skip_link.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/side_space.dart';
import 'package:monorithm_ui/src/components/navigation_rail/navigation_rail.dart';
import 'package:monorithm_ui/src/components/sidebar/sidebar.dart';
import 'package:monorithm_ui/src/components/tab_bar/tab_bar.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const _wide = Around(size: Size(1200, 800), density: MonoDensity.pointer);
const _middle = Around(size: Size(834, 800));
const _phone = Around();

const _groups = [
  MonoDestinationGroup(
    label: 'Sell',
    destinations: [
      MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
      MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 128),
      MonoDestination(label: 'Payouts', icon: MonoIcon(MonoIcons.wallet), inTabBar: false),
    ],
  ),
  MonoDestinationGroup(
    label: 'Page',
    destinations: [MonoDestination(label: 'Messages', icon: MonoIcon(MonoIcons.message), hasDot: true)],
  ),
];
const _names = ['Overview', 'Orders', 'Payouts', 'Messages'];

Widget _control(String name, {VoidCallback? onPressed, FocusNode? node, double height = 44}) => Pressable(
  source: 'button',
  moment: null,
  focusNode: node,
  onPressed: onPressed ?? () {},
  builder: (context, state) => SizedBox(height: height, child: Text(state.focused ? '[$name]' : name)),
);

class _App extends StatefulWidget {
  const _App({
    super.key,
    this.detail = false,
    this.phoneHeader = true,
    this.header,
    this.content,
    this.router,
    this.onReselected,
  });

  final bool detail;
  final bool phoneHeader;
  final Widget? header;
  final IndexedWidgetBuilder? content;
  final Widget? router;
  final ValueChanged<int>? onReselected;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  int index = 0;

  void select(int next) => setState(() => index = next);

  @override
  Widget build(BuildContext context) {
    final header =
        widget.header ??
        MonoAppBar.header(
          start: const MonoAppShellToggle(),
          end: [_control('search')],
          child: const Text('Sample shop'),
        );
    final phoneHeader = !widget.phoneHeader
        ? null
        : widget.detail
        ? MonoAppBar.detail(title: 'Order 1047', onBack: () {})
        : MonoAppBar.primary(title: _names[index], end: [_control('find')]);
    final router =
        widget.router ??
        (widget.detail ? Builder(builder: (context) => (widget.content ?? _list)(context, index)) : null);
    if (router != null) {
      return MonoAppShell.router(
        label: 'Main',
        groups: _groups,
        currentIndex: index,
        onSelected: select,
        onReselected: widget.onReselected,
        header: header,
        phoneHeader: phoneHeader,
        detail: widget.detail,
        child: router,
      );
    }
    return MonoAppShell(
      label: 'Main',
      groups: _groups,
      currentIndex: index,
      onSelected: select,
      onReselected: widget.onReselected,
      header: header,
      phoneHeaderBuilder: phoneHeader == null ? null : (context, index) => phoneHeader,
      builder: widget.content ?? _list,
    );
  }
}

Widget _list(BuildContext context, int index) => MonoPageBody(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonoPageHead(title: '${_names[index]} page', text: 'One line of text.', actions: [_control('Export $index')]),
      for (var row = 0; row < 40; row++) _control('row $index $row'),
    ],
  ),
);

void main() {
  Finder destination(String label) =>
      find.ancestor(of: find.text(label).hitTestable(), matching: find.byType(DestinationControl)).first;
  FocusNode? focus() => FocusManager.instance.primaryFocus;
  String? focused(WidgetTester tester) {
    final context = focus()?.context;
    final control = context?.findAncestorWidgetOfExactType<DestinationControl>();
    if (control != null) return control.destination.label;
    final own = find.byWidgetPredicate((widget) => widget is Text && (widget.data?.startsWith('[') ?? false));
    if (own.evaluate().isNotEmpty) return tester.widget<Text>(own).data;
    // The home of the focus in a page is the content.
    final label = focus()?.debugLabel;
    return label == 'focus home' ? 'app shell content' : label;
  }

  ScrollPosition scroll(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: find.byType(MonoPageBody).hitTestable(), matching: find.byType(Scrollable)).first,
      )
      .position;
  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('app-shell/role: one navigation with a name and one main region', (tester) async {
    for (final around in [_phone, _middle, _wide]) {
      await tester.pumpMono(const _App(), around: around, alignment: null);
      final roles = <SemanticsRole>[];
      final names = <String>[];
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        roles.add(data.role);
        if (data.role == SemanticsRole.navigation) names.add(data.label);
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
      expect(roles.where((role) => role == SemanticsRole.main), hasLength(1), reason: '$around');
      expect(names, ['Main'], reason: '$around');
    }
  });

  testWidgets('app-shell/layouts app-shell/destinations: the width selects one bar with the same destinations', (
    tester,
  ) async {
    for (final (width, bar, labels) in [
      (320.0, MonoTabBar, ['Overview', 'Orders', 'Messages']),
      (767.0, MonoTabBar, ['Overview', 'Orders', 'Messages']),
      (768.0, MonoNavigationRail, _names),
      (1023.0, MonoNavigationRail, _names),
      (1024.0, MonoSidebar, _names),
    ]) {
      await tester.pumpMono(const _App(), around: Around(size: Size(width, 800)), alignment: null);
      final bars = [
        MonoTabBar,
        MonoNavigationRail,
        MonoSidebar,
      ].where((type) => find.byType(type).evaluate().isNotEmpty);
      expect(bars, [bar], reason: '$width');
      final shown = tester.widgetList<DestinationControl>(find.byType(DestinationControl));
      expect([for (final item in shown) item.destination.label], labels, reason: '$width');
      expect(find.text('\u206699+\u2069'), findsOneWidget, reason: 'The same maximum at $width');
      expect(tester.spoken().where((text) => text.contains('Orders, 128 new')), hasLength(1), reason: '$width');
    }
  });

  testWidgets('app-shell/keep: a change of the width keeps the destination, the content, and the scroll position', (
    tester,
  ) async {
    await tester.pumpMono(const _App(), alignment: null);
    await tester.tap(destination('Orders'));
    await tester.pumpAndSettle();
    scroll(tester).jumpTo(300);
    await tester.pump();
    final state = scroll(tester);
    for (final around in [_middle, _wide, _phone]) {
      await tester.pumpMono(const _App(), around: around, alignment: null);
      expect(scroll(tester), state, reason: '$around');
      expect(state.pixels, 300, reason: '$around');
      expect(tester.widget<DestinationControl>(destination('Orders')).current, isTrue);
    }
    // Each destination has its own position.
    await tester.tap(destination('Overview'));
    await tester.pumpAndSettle();
    expect(scroll(tester).pixels, 0);
    await tester.tap(destination('Orders'));
    await tester.pumpAndSettle();
    expect(scroll(tester).pixels, 300);
  });

  group('app-shell/focus-stays:', () {
    testWidgets('a destination keeps the focus in the bar that shows', (tester) async {
      await tester.pumpMono(const _App(), around: _wide, alignment: null);
      await tester.click(destination('Messages'));
      await tester.pumpAndSettle();
      for (final around in [_middle, _phone, _wide]) {
        await tester.pumpMono(const _App(), around: around, alignment: null);
        expect(focused(tester), 'Messages', reason: '$around');
      }
      // A destination with no place in the tab bar gives the focus to the current one.
      await tester.tab(back: true);
      expect(focused(tester), 'Payouts');
      await tester.pumpMono(const _App(), alignment: null);
      expect(focused(tester), 'Messages');
    });

    testWidgets('with no bar in its place, the content gets the focus', (tester) async {
      await tester.pumpMono(const _App(), alignment: null);
      await tester.click(destination('Orders'));
      await tester.pumpAndSettle();
      await tester.pumpMono(const _App(detail: true), alignment: null);
      expect(focused(tester), 'app shell content');
      await tester.tab();
      expect(focused(tester), '[Export 1]');
    });

    testWidgets('the app bar that shows gets the focus of the toggle', (tester) async {
      await tester.pumpMono(const _App(), around: _wide, alignment: null);
      await tester.tab(times: 2);
      expect(tester.widget<MonoAppShellToggle>(find.byType(MonoAppShellToggle)), isNotNull);
      final toggle = focus()!;
      expect(toggle.context!.findAncestorWidgetOfExactType<MonoAppShellToggle>(), isNotNull);
      await tester.pumpMono(const _App(), around: _middle, alignment: null);
      expect(focused(tester), '[search]');
      await tester.pumpMono(const _App(), alignment: null);
      expect(focused(tester), '[find]');
    });

    testWidgets('a surface from a bar gives the focus back to a control that shows', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      Widget app() => _App(
        header: MonoAppBar.header(
          end: [
            AnchoredSurface(
              controller: controller,
              source: 'menu',
              surface: (context) => _control('item', onPressed: controller.close),
              child: _control('menu', onPressed: controller.open),
            ),
          ],
          child: const Text('Sample shop'),
        ),
      );
      await tester.pumpMono(app(), around: _wide, alignment: null);
      await tester.tab(times: 2);
      expect(focused(tester), '[menu]');
      await key(tester, LogicalKeyboardKey.enter);
      expect(focused(tester), '[item]');
      await key(tester, LogicalKeyboardKey.enter);
      expect(focused(tester), '[menu]');
      await key(tester, LogicalKeyboardKey.enter);
      await tester.pumpMono(app(), alignment: null);
      expect(focused(tester), '[find]', reason: 'The control of the menu does not show on a phone');
    });

    testWidgets('a press on an empty place does not give the focus to a bar', (tester) async {
      await tester.pumpMono(const _App(), around: _wide, alignment: null);
      await tester.click(destination('Orders'));
      await tester.pumpAndSettle();
      focus()!.unfocus();
      await tester.pumpAndSettle();
      expect(focus(), isA<FocusScopeNode>());
    });
  });

  group('app-shell/new-screen:', () {
    testWidgets('the content gets the focus of the old content, and a bar keeps its focus', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      Route<void> page(String name) => MonoPageRoute(
        builder: (context) => Column(
          children: [
            _control('open $name', onPressed: () => navigator.currentState!.push(page('$name+'))),
            Text(name),
          ],
        ),
      );
      await tester.pumpMono(
        _App(
          router: Navigator(key: navigator, onGenerateRoute: (_) => page('a')),
        ),
        around: _wide,
        alignment: null,
      );
      await tester.click(find.text('open a'));
      await tester.pumpAndSettle();
      expect(find.text('a+'), findsOneWidget);
      expect(focused(tester), 'app shell content');
      await tester.tab();
      expect(focused(tester), '[open a+]');
      // Back gives the focus to the control of the page before.
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(focused(tester), '[open a]');
      await tester.click(destination('Orders'));
      navigator.currentState!.push(page('b')).ignore();
      await tester.pumpAndSettle();
      expect(find.text('b'), findsOneWidget);
      expect(focused(tester), 'Orders');
    });

    testWidgets('a different destination from a link in the content', (tester) async {
      final app = GlobalKey<_AppState>();
      await tester.pumpMono(
        _App(
          key: app,
          content: (context, index) =>
              Column(children: [_control('to $index', onPressed: () => app.currentState!.select(1))]),
        ),
        around: _middle,
        alignment: null,
      );
      await tester.click(find.text('to 0'));
      await tester.pumpAndSettle();
      expect(find.text('to 1'), findsOneWidget);
      expect(focused(tester), 'app shell content');
    });

    testWidgets('the app can move the focus to a better place', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(
        _App(
          router: Navigator(
            key: navigator,
            onGenerateRoute: (_) => MonoPageRoute(
              builder: (context) => _control(
                'open',
                onPressed: () => navigator.currentState!.push(
                  MonoPageRoute<void>(
                    builder: (context) => const Focus(autofocus: true, debugLabel: 'own', child: Text('new')),
                  ),
                ),
              ),
            ),
          ),
        ),
        around: _wide,
        alignment: null,
      );
      await tester.click(find.text('open'));
      await tester.pumpAndSettle();
      expect(focused(tester), 'own');
    });
  });

  testWidgets('app-shell/detail: a phone shows no tab bar, and a press on the current destination goes back', (
    tester,
  ) async {
    final again = <int>[];
    Widget app() => _App(detail: true, onReselected: again.add);
    await tester.pumpMono(app(), alignment: null);
    expect(find.byType(MonoTabBar), findsNothing);
    for (final around in [_middle, _wide]) {
      await tester.pumpMono(app(), around: around, alignment: null);
      await tester.tap(destination('Overview'));
    }
    expect(again, [0, 0]);
  });

  group('app-shell/detail: the detail pages of a destination:', () {
    Widget order({bool asks = false}) => PopScope(
      canPop: !asks,
      child: Column(
        children: [
          const MonoAppBar.detail(title: 'Order 1047'),
          _control('Edit'),
        ],
      ),
    );
    Widget shop({bool asks = false, ValueChanged<int>? onReselected, ValueChanged<String?>? onResult}) => _App(
      onReselected: onReselected,
      content: (context, index) => MonoPageBody(
        child: Column(
          children: [
            _control(
              'Open $index',
              onPressed: () =>
                  MonoAppShell.openDetail<String>(context, (_) => order(asks: asks)).then(onResult ?? (_) {}),
            ),
            for (var row = 0; row < 40; row++) _control('row $index $row'),
          ],
        ),
      ),
    );
    final page = find.text('Order 1047');
    Finder first(int index) => find.text('Open $index').hitTestable();

    testWidgets('a page covers the shell on a phone, and it opens next to the navigation in a wider window', (
      tester,
    ) async {
      String? result;
      for (final (around, bar) in [
        (_phone, find.byType(MonoTabBar)),
        (_middle, find.byType(MonoNavigationRail)),
        (_wide, find.byType(MonoSidebar)),
      ]) {
        await tester.pumpMono(shop(onResult: (value) => result = value), around: around, alignment: null);
        final before = tester.getRect(bar);
        await tester.tap(first(0));
        await tester.pumpAndSettle();
        expect(page.hitTestable(), findsOneWidget);
        expect(bar.hitTestable(), around == _phone ? findsNothing : findsOneWidget);
        if (around != _phone) expect(tester.getRect(bar), before);
        final pageBar = tester.getRect(find.ancestor(of: page, matching: find.byType(MonoAppBar)));
        expect(pageBar.left, around == _phone ? 0 : before.right);
        Navigator.of(tester.element(page)).pop('done');
        await tester.pumpAndSettle();
        expect(result, 'done');
        expect(first(0), findsOneWidget);
        result = null;
      }
    });

    testWidgets('a control of the app bar opens its page in the current destination', (tester) async {
      await tester.pumpMono(
        _App(
          header: MonoAppBar.header(
            child: Builder(
              builder: (context) =>
                  _control('help', onPressed: () => MonoAppShell.openDetail<void>(context, (_) => order()).ignore()),
            ),
          ),
        ),
        around: _wide,
        alignment: null,
      );
      await tester.tap(destination('Orders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('help'));
      await tester.pumpAndSettle();
      expect(tester.getRect(page).left, greaterThan(tester.getRect(find.byType(MonoSidebar)).right));
      // Each destination keeps its pages.
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      await tester.tap(destination('Orders'));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
    });

    testWidgets('sidebar/reselect tab-bar/reselect: a press on the current destination shows its first level', (
      tester,
    ) async {
      final again = <int>[];
      await tester.pumpMono(shop(onReselected: again.add), around: _wide, alignment: null);
      scroll(tester).jumpTo(20);
      await tester.pump();
      for (var pages = 0; pages < 2; pages++) {
        MonoAppShell.openDetail<void>(tester.element(pages == 0 ? find.text('Open 0') : page), (_) => order()).ignore();
        await tester.pumpAndSettle();
      }
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(scroll(tester).pixels, 20);
      // With no page above it, the first level goes to its top.
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(scroll(tester).pixels, 0);
      expect(again, [0, 0]);
      await tester.pumpMono(shop(), alignment: null);
      scroll(tester).jumpTo(200);
      await tester.pump();
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(scroll(tester).pixels, 0);
    });

    testWidgets('a page with a question stays after a press on the current destination', (tester) async {
      await tester.pumpMono(shop(asks: true), around: _wide, alignment: null);
      await tester.tap(first(0));
      await tester.pumpAndSettle();
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
    });

    testWidgets('Back of the system closes the page of the current destination only', (tester) async {
      await tester.pumpMono(shop(), around: _wide, alignment: null);
      await tester.tap(first(0));
      await tester.pumpAndSettle();
      await tester.tap(destination('Orders'));
      await tester.pumpAndSettle();
      // The page of a hidden destination takes no Back. The first level leaves it to the app.
      final scope = tester.element(find.byType(MonoAppShell));
      expect(ModalRoute.of(scope)!.popDisposition, isNot(RoutePopDisposition.doNotPop));
      await tester.tap(destination('Overview'));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(scope)!.popDisposition, RoutePopDisposition.doNotPop);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(first(0), findsOneWidget);
    });

    testWidgets('app-shell/keep: a page stays when the window becomes narrow, and it has the full window', (
      tester,
    ) async {
      await tester.pumpMono(shop(), around: _wide, alignment: null);
      await tester.tap(first(0));
      await tester.pumpAndSettle();
      await tester.pumpMono(shop(), alignment: null);
      expect(page.hitTestable(), findsOneWidget);
      expect(find.byType(MonoTabBar), findsNothing);
      expect(find.byType(MonoAppBar).hitTestable(), findsOneWidget);
      expect(tester.getRect(find.byType(MonoAppBar).hitTestable()).top, 0);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MonoTabBar).hitTestable(), findsOneWidget);
      expect(first(0), findsOneWidget);
      expect(find.text('Overview').hitTestable(), findsWidgets);
    });

    testWidgets('the control that opened a page gets the focus back, and a new destination does not take it', (
      tester,
    ) async {
      await tester.pumpMono(shop(), around: _wide, alignment: null);
      await tester.tab();
      expect(focus()!.context!.findAncestorWidgetOfExactType<SkipLink>(), isNotNull);
      await tester.click(destination('Orders'));
      await tester.pumpAndSettle();
      expect(focused(tester), 'Orders');
      await tester.click(first(1));
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focus()!.context!.findAncestorWidgetOfExactType<MonoAppBar>(), isNotNull);
      Navigator.of(tester.element(page)).pop();
      await tester.pumpAndSettle();
      await tester.tab();
      await tester.tab(back: true);
      expect(focused(tester), '[Open 1]');
    });

    testWidgets('a change of the app comes to the first level', (tester) async {
      for (final text in ['one', 'two']) {
        await tester.pumpMono(_App(content: (context, index) => Text(text)), alignment: null);
        expect(find.text(text), findsOneWidget);
      }
    });
  });

  testWidgets('app-shell/collapse: the toggle changes the sidebar to the rail, and it keeps the focus', (tester) async {
    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    final toggle = find.byType(MonoAppShellToggle);
    expect(tester.semanticsOf(toggle).label, 'Sidebar');
    expect(tester.semanticsOf(toggle).value, 'Open');
    expect(tester.semanticsOf(toggle).flagsCollection.isExpanded, Tristate.isTrue);
    await tester.tab(times: 2);
    final node = focus();
    await key(tester, LogicalKeyboardKey.enter);
    expect(find.byType(MonoNavigationRail), findsOneWidget);
    expect(find.byType(MonoSidebar), findsNothing);
    expect(focus(), node);
    expect(tester.semanticsOf(toggle).value, 'Closed');
    expect(tester.semanticsOf(toggle).flagsCollection.isExpanded, Tristate.isFalse);
    // The state stays while a smaller window shows no toggle.
    await tester.pumpMono(const _App(), around: _middle, alignment: null);
    expect(toggle, findsNothing);
    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    expect(find.byType(MonoNavigationRail), findsOneWidget);
    await tester.click(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(MonoSidebar), findsOneWidget);
  });

  testWidgets('app-shell/collapse: the app can keep the state', (tester) async {
    final changes = <bool>[];
    Widget shell(bool collapsed) => MonoAppShell(
      label: 'Main',
      groups: _groups,
      currentIndex: 0,
      onSelected: (_) {},
      header: const MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop')),
      collapsed: collapsed,
      onCollapsedChanged: changes.add,
      builder: _list,
    );
    await tester.pumpMono(shell(false), around: _wide, alignment: null);
    await tester.tap(find.byType(MonoAppShellToggle));
    await tester.pumpAndSettle();
    expect(changes, [true]);
    expect(find.byType(MonoSidebar), findsOneWidget);
    await tester.pumpMono(shell(true), around: _wide, alignment: null);
    expect(find.byType(MonoNavigationRail), findsOneWidget);
  });

  testWidgets('app-shell/skip: the first Tab stop goes to the content, and it shows only with the focus', (
    tester,
  ) async {
    double opacity() => tester
        .widget<Opacity>(find.descendant(of: find.byType(SkipLink), matching: find.byType(Opacity)).first)
        .opacity;
    for (final around in [_phone, _wide]) {
      await tester.pumpMono(_App(key: UniqueKey()), around: around, alignment: null);
      expect(opacity(), 0);
      expect(tester.spoken().where((text) => text.contains('Skip')), isEmpty);
      await tester.tab();
      expect(opacity(), 1);
      expect(find.text('Skip to content').hitTestable(), findsOneWidget);
      await key(tester, LogicalKeyboardKey.enter);
      expect(opacity(), 0);
      expect(focused(tester), 'app shell content');
      await tester.tab();
      expect(focused(tester), '[Export 0]');
      // A press on an empty place of the content does not move the next Tab stop to the start.
      await tester.click(find.text('row 0 3'));
      await tester.tapAt(tester.getTopLeft(find.byType(MonoPageBody).hitTestable()) + const Offset(3, 200));
      await tester.tab();
      expect(focused(tester), '[row 0 4]');
      await tester.pumpMono(const SizedBox());
    }
  });

  testWidgets('app-shell/skip: the link is the first Tab stop, also with the navigator of a router', (tester) async {
    await tester.pumpMono(
      _App(
        router: Navigator(onGenerateRoute: (_) => MonoPageRoute(builder: (context) => _list(context, 0))),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.tab();
    expect(focus()!.context!.findAncestorWidgetOfExactType<SkipLink>(), isNotNull);
  });

  testWidgets('the sequence of Tab: the app bar, the navigation, the content, and the tab bar', (tester) async {
    await tester.pumpMono(
      _App(
        content: (context, index) => Align(alignment: Alignment.topLeft, child: _control('inside')),
      ),
      around: _wide,
      alignment: null,
    );
    await tester.tab(times: 3);
    expect(focused(tester), '[search]');
    for (final label in [..._names, '[inside]']) {
      await tester.tab();
      expect(focused(tester), label);
    }
    await tester.pumpMono(
      _App(
        content: (context, index) => Align(alignment: Alignment.topLeft, child: _control('inside')),
      ),
      alignment: null,
    );
    expect(focused(tester), '[inside]');
    await tester.tab();
    expect(focused(tester), 'Overview');
  });

  testWidgets('app-shell/sticky: the bars stay while the content scrolls', (tester) async {
    for (final around in [_phone, _middle, _wide]) {
      await tester.pumpMono(const _App(), around: around, alignment: null);
      final bars = [MonoAppBar, MonoTabBar, MonoNavigationRail, MonoSidebar];
      Map<Type, Rect> places() => {
        for (final bar in bars)
          if (find.byType(bar).evaluate().isNotEmpty) bar: tester.getRect(find.byType(bar)),
      };
      final before = places();
      expect(before[MonoAppBar]!.top, 0);
      final size = around.size;
      if (around == _phone) {
        expect(before[MonoTabBar]!.bottom, size.height);
      } else {
        final side = before[MonoSidebar] ?? before[MonoNavigationRail]!;
        expect((side.top, side.bottom, side.left), (before[MonoAppBar]!.bottom, size.height, 0));
      }
      await tester.drag(find.byType(MonoPageBody).hitTestable(), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(scroll(tester).pixels, greaterThan(200));
      expect(places(), before);
      scroll(tester).jumpTo(0);
      await tester.pump();
    }
  });

  testWidgets('app-shell/focus-hidden: no bar covers the control with the focus', (tester) async {
    await tester.pumpMono(const _App(), alignment: null);
    await tester.click(find.text('row 0 0'));
    final top = tester.getRect(find.byType(MonoAppBar)).bottom;
    final bottom = tester.getRect(find.byType(MonoTabBar)).top;
    for (final back in [false, true]) {
      for (var step = 0; step < 30; step++) {
        await tester.tab(back: back);
        await tester.pumpAndSettle();
        final box = tester.getRect(find.byElementPredicate((element) => element == focus()!.context));
        if (focused(tester)?.startsWith('[row') ?? false) {
          expect(box.top, greaterThanOrEqualTo(top), reason: focused(tester));
          expect(box.bottom, lessThanOrEqualTo(bottom), reason: focused(tester));
        }
      }
    }
  });

  testWidgets('app-shell/scroll-stays: the focus in a bar does not scroll the page', (tester) async {
    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    scroll(tester).jumpTo(500);
    await tester.pump();
    await tester.tab(times: 6);
    expect(focused(tester), 'Payouts');
    expect(scroll(tester).pixels, 500);
  });

  testWidgets('a wheel on a bar with nothing to scroll moves the page, and a long bar scrolls alone', (tester) async {
    Future<void> wheel(Finder finder) async {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: tester.getCenter(finder), scrollDelta: const Offset(0, 120)),
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    await wheel(find.byType(MonoSidebar));
    expect(scroll(tester).pixels, 120);
    await wheel(find.byType(MonoPageBody).hitTestable());
    expect(scroll(tester).pixels, 240);
    // A trackpad.
    final trackpad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    final at = tester.getCenter(find.byType(MonoSidebar));
    await trackpad.panZoomStart(at);
    for (var step = 1; step <= 10; step++) {
      await trackpad.panZoomUpdate(at, pan: Offset(0, -10.0 * step));
    }
    await trackpad.panZoomEnd();
    await tester.pumpAndSettle();
    expect(scroll(tester).pixels, greaterThan(300));
    // The window is too low for the sidebar.
    await tester.pumpMono(
      const _App(),
      around: const Around(size: Size(1200, 200), density: MonoDensity.pointer),
      alignment: null,
    );
    final before = scroll(tester).pixels;
    for (var turn = 0; turn < 4; turn++) {
      await wheel(find.byType(MonoSidebar));
    }
    expect(scroll(tester).pixels, before);
  });

  testWidgets('app-shell/content: the width, the margins, and the space above and below', (tester) async {
    const inner = Key('inner');
    Widget app({bool phoneHeader = true}) => _App(
      phoneHeader: phoneHeader,
      content: (context, index) => const MonoPageBody(child: SizedBox(key: inner, height: 2000)),
    );
    for (final (width, margin, above) in [
      (390.0, 16.0, 16.0),
      (767.0, 16.0, 16.0),
      (768.0, 24.0, 28.0),
      (1024.0, 40.0, 28.0),
      (1300.0, 40.0, 28.0),
    ]) {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          app(),
          around: Around(size: Size(width, 800), density: density),
          alignment: null,
        );
        final space = tester.getRect(find.byType(MonoPageBody));
        final box = tester.getRect(find.byKey(inner));
        expect(box.left - space.left, margin, reason: '$width');
        expect(space.right - box.right, margin, reason: '$width');
        expect(box.top - space.top, above, reason: '$width');
      }
    }
    scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
    await tester.pump();
    expect(tester.getRect(find.byType(MonoPageBody)).bottom - tester.getRect(find.byKey(inner)).bottom, 48);
    await tester.pumpMono(app(), around: const Around(size: Size(2000, 800)), alignment: null);
    final space = tester.getRect(find.byType(MonoPageBody));
    final box = tester.getRect(find.byKey(inner));
    expect(box.width, 1200 - 2 * 40);
    expect(box.center.dx, space.center.dx);
    await tester.pumpMono(app(phoneHeader: false), alignment: null);
    final bar = tester.getRect(find.byType(MonoAppBar)).bottom;
    expect(tester.getRect(find.byKey(inner)).top + scroll(tester).pixels - bar, 28, reason: 'No app bar of a phone');
  });

  testWidgets('app-shell/content: slivers, and a screen with the full space', (tester) async {
    await tester.pumpMono(
      _App(
        content: (context, index) => MonoPageBody.slivers(
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 50, child: Text('head'))),
            SliverList.builder(
              itemCount: 1000,
              itemBuilder: (context, row) => SizedBox(height: 40, child: Text('n $row')),
            ),
          ],
        ),
      ),
      alignment: null,
    );
    expect(tester.getTopLeft(find.text('head')).dx, 16);
    expect(find.text('n 0'), findsOneWidget);
    expect(find.text('n 900', skipOffstage: false), findsNothing);
    await tester.pumpMono(
      _App(content: (context, index) => const SizedBox.expand(key: Key('all'))),
      around: _middle,
      alignment: null,
    );
    expect(tester.getSize(find.byKey(const Key('all'))).width, 834 - 72);
  });

  testWidgets('app-shell/side-sheet: the shell is next to an open side sheet', (tester) async {
    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    final space = SideSpace.of(tester.element(find.byType(_App)));
    final holder = Object();
    addTearDown(() => space.release(holder));
    space.hold(holder, 400);
    await tester.pumpAndSettle();
    expect(find.byType(MonoSidebar), findsOneWidget, reason: 'The layout comes from the window');
    for (final part in [find.byType(MonoAppBar), find.byType(MonoPageBody).hitTestable()]) {
      expect(tester.getRect(part).right, 800);
    }
    space.release(holder);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(MonoAppBar)).right, 1200);
  });

  testWidgets('app-shell/page-head app-shell/page-title: the head of a page', (tester) async {
    await tester.pumpMono(const _App(), around: _wide, alignment: null);
    final mono = tester.monoAt(find.byType(MonoPageHead));
    final title = find.text('Overview page');
    expect(tester.semanticsOf(title).headingLevel, 1);
    expect(tester.getRect(find.text('One line of text.')).top - tester.getRect(title).bottom, 8);
    final head = tester.getRect(find.byType(MonoPageHead));
    expect(tester.getRect(find.text('Export 0')).right, head.right);
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: find.byType(MonoPageHead), matching: find.byType(DecoratedBox)).first,
    );
    expect((box.decoration as BoxDecoration).border, Border(bottom: BorderSide(color: mono.color.lineSubtle)));
    // On a phone, the app bar has the main heading.
    await tester.pumpMono(const _App(), alignment: null);
    expect(title, findsNothing);
    expect(find.text('One line of text.'), findsOneWidget);
    expect(find.text('Export 0'), findsOneWidget);
    await tester.pumpMono(const _App(phoneHeader: false), alignment: null);
    expect(title, findsOneWidget, reason: 'The header has no heading');
  });

  testWidgets('app-shell/page-title: a head with only a title goes away with it', (tester) async {
    Widget app({List<Widget> actions = const [], bool? inBar}) => _App(
      content: (context, index) => MonoPageBody(
        child: Column(
          children: [MonoPageHead(title: 'Page', actions: actions, titleInBar: inBar)],
        ),
      ),
    );
    await tester.pumpMono(app(), alignment: null);
    // A page with only this head has no height, thus the framework counts it as not on the screen.
    expect(tester.getSize(find.byType(MonoPageHead, skipOffstage: false)).height, 0);
    await tester.pumpMono(app(inBar: false), alignment: null);
    expect(find.text('Page'), findsOneWidget);
    await tester.pumpMono(app(actions: [_control('do')]), alignment: null);
    expect(tester.getTopLeft(find.text('do')).dy, tester.getTopLeft(find.byType(MonoPageHead)).dy, reason: 'No gap');
  });

  testWidgets('app-shell/page-actions: the actions go below when the title gets too little width', (tester) async {
    Widget head(String title, double width) => SizedBox(
      width: 700,
      child: MonoPageHead(
        title: title,
        text: 'Text',
        actions: [SizedBox(width: width, height: 40, child: const Text('act'))],
      ),
    );
    bool isBelow() => tester.getRect(find.text('act')).top >= tester.getRect(find.text('Text')).bottom;
    const around = Around(size: Size(900, 800));
    for (final (title, width, below) in [
      ('Page', 200.0, false),
      ('Page', 440.0, false),
      ('Page', 455.0, true),
      ('Donaudampfschifffahrtsgesellschaft', 260.0, true),
    ]) {
      await tester.pumpMono(head(title, width), around: around);
      expect(isBelow(), below, reason: '$title $width');
    }
    await tester.pumpMono(head('Page', 300), around: const Around(size: Size(900, 800), textSize: 2));
    expect(isBelow(), isTrue, reason: '14 times the larger text');
    expect(tester.widget<FitRow>(find.byType(FitRow)).gap, 16);
    await tester.pumpMono(
      const MonoPageHead(title: 'Page', text: 'Text', actions: [Text('act')]),
      alignment: Alignment.topCenter,
    );
    expect(isBelow(), isTrue, reason: 'A phone');
  });

  testWidgets('app-shell/narrow: a window of 320 px does not scroll sideways', (tester) async {
    for (final size in [1.0, 2.0]) {
      await tester.pumpMono(
        const _App(),
        around: Around(size: Windows.narrow, textSize: size),
        alignment: null,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(MonoPageHead)).right, lessThanOrEqualTo(320));
    }
  });

  testWidgets('app-shell/safe-area: the bars and the content stay out of the safe areas', (tester) async {
    const inner = Key('inner');
    Widget app({bool detail = false}) => _App(
      detail: detail,
      content: (context, index) => const MonoPageBody(child: SizedBox(key: inner, height: 2000)),
    );
    const upright = EdgeInsets.only(top: 47, bottom: 34);
    await tester.pumpMono(app(), around: const Around(padding: upright), alignment: null);
    expect(tester.getRect(find.text('Overview').first).top, greaterThan(47));
    final bar = tester.getRect(find.byType(MonoAppBar)).bottom;
    expect(tester.getRect(find.byKey(inner)).top - bar, 16);
    expect(tester.getRect(destination('Orders')).bottom, 844 - 34);
    scroll(tester).jumpTo(99999);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(MonoTabBar)).top - tester.getRect(find.byKey(inner)).bottom, 48);
    await tester.pumpMono(app(detail: true), around: const Around(padding: upright), alignment: null);
    scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
    await tester.pumpAndSettle();
    expect(844 - tester.getRect(find.byKey(inner)).bottom, 48 + 34);
    // A phone in landscape has the rail next to the camera.
    const flat = EdgeInsets.only(left: 47, right: 47, bottom: 21);
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        app(),
        around: Around(size: Windows.phone.flipped, padding: flat, direction: direction),
        alignment: null,
      );
      final rail = tester.getRect(find.byType(MonoNavigationRail));
      expect(rail.width, 47 + 72);
      final icon = tester.getRect(destination('Overview'));
      final box = tester.getRect(find.byKey(inner));
      if (direction == TextDirection.ltr) {
        expect(icon.left, greaterThan(47));
        expect((box.left - rail.right, 844 - box.right), (24, 24 + 47));
      } else {
        expect(icon.right, lessThan(844 - 47));
        expect((rail.left - box.right, box.left), (24, 24 + 47));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the keyboard covers the tab bar, and the end of the page is above it', (tester) async {
    const inner = Key('inner');
    Widget app() => _App(
      content: (context, index) => const MonoPageBody(child: SizedBox(key: inner, height: 2000)),
    );
    const padding = EdgeInsets.only(top: 47, bottom: 34);
    await tester.pumpMono(app(), around: const Around(padding: padding, keyboard: 300), alignment: null);
    expect(tester.getRect(find.byType(MonoTabBar)).bottom, 844);
    expect(tester.getRect(find.byType(MonoPageBody)).bottom, 844);
    scroll(tester).jumpTo(scroll(tester).maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(inner)).bottom, 844 - 300 - 48);
  });

  testWidgets('app-shell/direction: the bar is at the right in a right-to-left layout', (tester) async {
    for (final around in [_middle, _wide]) {
      await tester.pumpMono(
        const _App(),
        around: Around(size: around.size, direction: TextDirection.rtl),
        alignment: null,
      );
      final bar = find.byType(around == _wide ? MonoSidebar : MonoNavigationRail);
      expect(tester.getRect(bar).right, around.size.width);
      expect(tester.getRect(find.byType(MonoPageBody).hitTestable()).left, 0);
      final title = tester.renderObject<RenderParagraph>(find.text('Overview page'));
      expect(title.textDirection, TextDirection.ltr);
      expect(tester.getRect(find.text('Overview page')).right, tester.getRect(find.byType(MonoPageHead)).right);
    }
  });

  group('the motion of a page:', () {
    late GlobalKey<NavigatorState> navigator;
    Widget app() {
      navigator = GlobalKey();
      return _App(
        router: Navigator(
          key: navigator,
          onGenerateRoute: (_) => MonoPageRoute(builder: (context) => const SizedBox.expand(child: Text('old'))),
        ),
      );
    }

    MonoPageRoute<void> next() => MonoPageRoute(
      builder: (context) => const SizedBox.expand(child: Text('new', key: Key('new'))),
    );
    PageCanvas look(WidgetTester tester, String text) => tester.widget<PageCanvas>(
      find
          .ancestor(of: find.text(text, skipOffstage: false), matching: find.byType(PageCanvas, skipOffstage: false))
          .first,
    );
    double opacity(WidgetTester tester, String text) => look(tester, text).opacity;

    /// The layer of the new page that covers the old page.
    double cover(WidgetTester tester) => look(tester, 'new').veil.a;

    testWidgets('app-shell/page-motion app-shell/page-motion-cover: the content fades between the bars', (
      tester,
    ) async {
      await tester.pumpMono(app(), around: _wide, alignment: null);
      final bars = [find.byType(MonoAppBar), find.byType(MonoSidebar)];
      final before = [for (final bar in bars) tester.getRect(bar)];
      final place = tester.getTopLeft(find.text('old'));
      navigator.currentState!.push(next()).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 45));
      expect(cover(tester), inExclusiveRange(0, 1));
      expect(opacity(tester, 'new'), 0);
      await tester.pump(const Duration(milliseconds: 50));
      expect(cover(tester), 1);
      await tester.pump(const Duration(milliseconds: 50));
      expect(opacity(tester, 'new'), inExclusiveRange(0, 1));
      expect(tester.getTopLeft(find.text('new')).dy - place.dy, inExclusiveRange(0, 8));
      expect([for (final bar in bars) tester.getRect(bar)], before);
      expect(find.ancestor(of: find.byType(Navigator).last, matching: find.byType(ClipRect)), findsWidgets);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('new')), place);
      expect(opacity(tester, 'new'), 1);
    });

    testWidgets('app-shell/page-motion-input: a press on a bar operates and ends the motion', (tester) async {
      await tester.pumpMono(app(), around: _wide, alignment: null);
      navigator.currentState!.push(next()).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(destination('Orders'));
      await tester.pump();
      expect(opacity(tester, 'new'), 1);
      expect(tester.widget<DestinationControl>(destination('Orders')).current, isTrue);
    });

    testWidgets('app-shell/page-motion-cover: a dialog that opens during the motion ends it', (tester) async {
      await tester.pumpMono(app(), around: _wide, alignment: null);
      navigator.currentState!.push(next()).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      showModalSurface<void>(
        context: tester.element(find.byType(MonoAppBar)),
        source: 'dialog',
        motion: const ModalMotion(
          enter: Duration(milliseconds: 200),
          exit: Duration(milliseconds: 200),
          enterCurve: Curves.linear,
          exitCurve: Curves.linear,
        ),
        builder: (context, animation) => const Text('dialog'),
      ).ignore();
      await tester.pump();
      await tester.pump();
      expect(opacity(tester, 'new'), 1);
      await tester.pumpAndSettle();
    });

    testWidgets('app-shell/page-motion-reduced: the content fades and does not move', (tester) async {
      await tester.pumpMono(
        app(),
        around: Around(size: _wide.size, density: MonoDensity.pointer, reducedMotion: true),
        alignment: null,
      );
      final place = tester.getTopLeft(find.text('old'));
      navigator.currentState!.push(next()).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 95));
      expect(cover(tester), 1);
      for (var time = 0; time < 140; time += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(tester.getTopLeft(find.text('new')), place);
      }
      await tester.pump(const Duration(milliseconds: 20));
      expect(opacity(tester, 'new'), 1);
    });

    testWidgets('app-shell/page-motion-own: a route of the app with no motion changes at once', (tester) async {
      await tester.pumpMono(app(), around: _wide, alignment: null);
      navigator.currentState!
          .push(
            PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              pageBuilder: (context, _, _) => const Text('own', key: Key('own')),
            ),
          )
          .ignore();
      await tester.pump();
      await tester.pump();
      expect(find.text('own').hitTestable(), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('app-shell/page-motion: a different destination has a cross-fade', (tester) async {
      await tester.pumpMono(const _App(), alignment: null);
      final bar = tester.getRect(find.byType(MonoTabBar));
      await tester.tap(destination('Orders'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      expect(find.text('Export 0'), findsOneWidget);
      expect(find.text('Export 1'), findsOneWidget);
      expect(tester.getRect(find.byType(MonoTabBar)), bar);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump();
      expect(find.text('Export 0'), findsNothing);
    });
  });

  testWidgets('app-shell/moment app-shell/no-direct-feedback: only a destination and the toggle emit a moment', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(const _App(), around: _wide, alignment: null);
    await tester.tap(destination('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(destination('Orders'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MonoAppShellToggle));
    await tester.pumpAndSettle();
    await tester.pumpMono(const _App(), around: _middle, alignment: null, moments: moments);
    expect(moments, [moment(MonoMoment.select, 'sidebar'), moment(MonoMoment.press, 'icon-button')]);
    expect(calls, isEmpty);
  });

  testWidgets('a toast keeps out of the tab bar, and a removal in the middle of a change gives no error', (
    tester,
  ) async {
    await tester.pumpMono(const _App(), alignment: null);
    await tester.tap(destination('Orders'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  Widget all(BuildContext context) => const SizedBox(height: 700, child: _App());
  Widget head(BuildContext context) => MonoPageHead(
    title: 'A long title of a page that goes to a second line',
    text: 'One line of text about this page that is also too long for a phone.',
    actions: [_control('Export the list'), _control('Make a new one')],
  );
  sizeTests('app shell', {'head': head});
  targetTests('app shell', {'shell': all});
  contrastTests('app shell', {'head': head});
}
