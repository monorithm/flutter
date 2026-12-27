import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../app/destination_stack.dart';
import '../../app/mono_page_route.dart';
import '../../app/mono_window.dart';
import '../../app/page_keys.dart';
import '../../app/page_shown.dart';
import '../../app/router_page.dart';
import '../../app/shared_photo.dart';
import '../../app/toast_layer.dart';
import '../../base/bar_facts.dart';
import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/follow_opener.dart';
import '../../base/kept_focus.dart';
import '../../base/scroll_relay.dart';
import '../../base/shell_scope.dart';
import '../../base/spoken.dart';
import '../../base/tab_order.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../app_bar/app_bar.dart';
import '../bottom_sheet/sheet_focus.dart';
import '../bottom_sheet/side_space.dart';
import '../breadcrumb/path_end.dart';
import '../icon_button/icon_button.dart';
import '../navigation_rail/navigation_rail.dart';
import '../sidebar/sidebar.dart';
import '../tab_bar/tab_bar.dart';
import 'destination_pages.dart';
import 'shell_focus.dart';
import 'shell_layout.dart';
import 'skip_link.dart';

export 'page_body.dart';
export 'page_head.dart';

/// The frame of an app: the app bar, the main navigation, and the content.
///
/// One list of destinations feeds the three bars, and the width of the window selects one of them: a tab bar below 768 px, a
/// navigation rail from 768 px, and a sidebar from 1024 px. When the width changes, the content keeps its state, its scroll
/// position, and the focus.
///
/// Use one shell for all the screens of the app. Each destination has its own pages: open a detail page with [openDetail]. A
/// press on the current destination closes its detail pages, or it scrolls the first level to its top.
///
/// ```dart
/// MonoAppShell(
///   label: 'Main',
///   currentIndex: index,
///   onSelected: (index) => setState(() => this.index = index),
///   groups: const [
///     MonoDestinationGroup(
///       label: 'Sell',
///       destinations: [
///         MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
///         MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
///         MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.tag)),
///       ],
///     ),
///   ],
///   header: MonoAppBar.header(start: const MonoAppShellToggle(), child: const Text('Sample shop')),
///   phoneHeaderBuilder: (context, index) => MonoAppBar.primary(title: titles[index]),
///   builder: (context, index) => pages[index],
/// )
/// ```
class MonoAppShell extends StatefulWidget {
  /// Makes a shell that keeps the content of each destination: its state, its scroll position, and its detail pages. The shell
  /// makes a [Navigator] for each destination.
  ///
  /// With the tab bar, the content of a different destination comes with a cross-fade of 150 ms. Next to a rail or a sidebar, the
  /// old content goes out, and then the new content comes in.
  const MonoAppShell({
    super.key,
    required this.label,
    required this.groups,
    required this.currentIndex,
    required this.onSelected,
    this.onReselected,
    this.maxCount = 99,
    this.header,
    this.phoneHeaderBuilder,
    this.collapsed,
    this.initialCollapsed = false,
    this.onCollapsedChanged,
    this.sidebarFooter,
    this.skipLabel,
    this.contentLabel,
    this.observersBuilder,
    required IndexedWidgetBuilder this.builder,
  }) : phoneHeader = null,
       detail = false,
       child = null;

  /// Makes a shell for a router that gives the content, for example a `Navigator` or the child of a shell route.
  ///
  /// The router opens the detail pages, and it tells the shell with [detail]. Give each detail page a [MonoAppBar.detail] of its
  /// own, for example in [MonoPageBody.appBar]: the bar then moves with its page. Give [onReselected] to show the first level.
  ///
  /// The same detail page operates in each window: on a phone, the shell shows no bar for it, and in a wider window the page is
  /// next to the navigation, with its own Back.
  ///
  /// ```dart
  /// MonoAppShell.router(
  ///   label: 'Main',
  ///   groups: groups,
  ///   currentIndex: index,
  ///   onSelected: (index) => go(index),
  ///   detail: order != null,
  ///   header: const MonoAppBar.header(start: MonoAppShellToggle(), child: Text('Sample shop')),
  ///   phoneHeader: order == null ? MonoAppBar.primary(title: names[index]) : null,
  ///   child: Navigator(
  ///     pages: [
  ///       MonoPage(key: ValueKey(index), motion: MonoPageMotion.destination, child: OrderList()),
  ///       if (order != null)
  ///         MonoPage(
  ///           key: ValueKey(order),
  ///           child: MonoPageBody(
  ///             appBar: MonoAppBar.detail(title: order, backTo: 'Orders'),
  ///             child: OrderView(order),
  ///           ),
  ///         ),
  ///     ],
  ///     onDidRemovePage: (page) => closeOrder(page.key),
  ///   ),
  /// )
  /// ```
  const MonoAppShell.router({
    super.key,
    required this.label,
    required this.groups,
    required this.currentIndex,
    required this.onSelected,
    this.onReselected,
    this.maxCount = 99,
    this.header,
    this.phoneHeader,
    this.detail = false,
    this.collapsed,
    this.initialCollapsed = false,
    this.onCollapsedChanged,
    this.sidebarFooter,
    this.skipLabel,
    this.contentLabel,
    required Widget this.child,
  }) : builder = null,
       observersBuilder = null,
       phoneHeaderBuilder = null;

  /// The name of the navigation for a screen reader, for example Main.
  final String label;

  /// The destinations in groups. Each destination has a different [MonoDestination.id], which keeps its pages, its scroll
  /// position, and its focus. With no id, the label is the id. The tab bar shows the destinations with
  /// [MonoDestination.inTabBar], three to five. Give each other destination a link on one of these screens.
  final List<MonoDestinationGroup> groups;

  /// The index of the current destination, through all the groups.
  final int currentIndex;

  /// Called with the index of the destination that the user selects.
  final ValueChanged<int> onSelected;

  /// Called for a press on the current destination. The shell shows the first level itself. With a router, show it here: with no
  /// [onReselected], the shell calls [onSelected].
  final ValueChanged<int>? onReselected;

  /// The largest count that shows in each bar. A larger count shows the maximum and a plus sign.
  final int maxCount;

  /// The app bar. Put a [MonoAppShellToggle] at its start.
  ///
  /// With a `MonoBreadcrumb` as the child of the [MonoAppBar], the breadcrumb can be the way back from a detail page. Give it a
  /// last level with the same text as the title of the [MonoPageBody.head]. From 768 px, the [MonoPageBody] then does not show its
  /// own [MonoPageBody.appBar]. With a different last level, the bar with Back shows.
  ///
  /// This is only for a detail page of [MonoAppShell.router]. A page of [openDetail] keeps its bar, because the header does not
  /// know the page. Thus give it no head with the same title and actions.
  final Widget? header;

  /// Builds the app bar of a destination below 768 px. The default is [header].
  final IndexedWidgetBuilder? phoneHeaderBuilder;

  /// The app bar of the first level below 768 px, with a router. The default is [header].
  ///
  /// With [detail], it is the bar of the detail page, but it does not move with the page. Thus give null while a detail page is
  /// open, and give the page its own bar in [MonoPageBody.appBar]. With the two bars, one shows above the other.
  final Widget? phoneHeader;

  /// True for a detail page of a router: below 768 px, the page has the full window, with no tab bar and no [header].
  final bool detail;

  /// True: the rail takes the place of the sidebar, also from 1024 px. Null: the shell keeps the state.
  final bool? collapsed;

  /// The state at the start, when the shell keeps it.
  final bool initialCollapsed;

  /// Called when the user presses the toggle, for example to keep the choice.
  final ValueChanged<bool>? onCollapsedChanged;

  /// A part at the bottom of the sidebar, for example a link to the help.
  final Widget? sidebarFooter;

  /// The text of the link that goes to the content, for a user of a keyboard. The default is "Skip to content".
  final String? skipLabel;

  /// The name of the content for a screen reader. Give it only when two shells show at the same time.
  final String? contentLabel;

  /// Makes the observers for the pages of a destination, for example for the statistics of the app. The shell calls it one time
  /// for each destination, because an observer can have only one navigator. The observers of the [MonoApp] do not see these pages.
  final List<NavigatorObserver> Function(MonoDestination destination)? observersBuilder;

  /// Builds the content of a destination, for the first time when the user goes to it. Use a [MonoPageBody] in it, or the full
  /// space.
  final IndexedWidgetBuilder? builder;

  /// The content of the router.
  final Widget? child;

  /// Opens a detail page, for example one order of a list. The page belongs to the destination of [context].
  ///
  /// Below 768 px, the page covers the full shell, also the tab bar. In a wider window, the sidebar or the rail stays. Give the
  /// page a [MonoAppBar.detail] with Back, in [MonoPageBody.appBar]:
  ///
  /// ```dart
  /// MonoAppShell.openDetail<void>(
  ///   context,
  ///   (context) => MonoPageBody(
  ///     appBar: const MonoAppBar.detail(title: 'Order 1047', backTo: 'Orders'),
  ///     child: OrderView(),
  ///   ),
  ///   settings: const RouteSettings(name: 'order'),
  /// );
  /// ```
  ///
  /// [context] is a context in the shell, the one of the shell itself, or one in a surface that a page of the shell opened. While
  /// a sheet or a dialog covers the page, the detail page opens above it, in the full window. To open it in the destination, close
  /// the surface first.
  ///
  /// The future gives the result of the page. After the system stopped the app, the first level comes back with its state, and the
  /// detail pages do not.
  static Future<T?> openDetail<T extends Object?>(
    BuildContext context,
    WidgetBuilder builder, {
    RouteSettings? settings,
  }) => _navigatorOf(context).push(MonoPageRoute<T>(settings: settings, builder: builder));

  static NavigatorState _navigatorOf(BuildContext context) {
    final surface = ModalRoute.of(context);
    if (surface is PopupRoute && surface.isActive) {
      final isBeside = surface is FocusSurface && (surface as FocusSurface).pageBeside != null;
      if (!isBeside) return Navigator.of(context);
    }
    for (BuildContext? place = context; place != null; place = OpenerLink.openerOf(place)) {
      final shell = place is StatefulElement && place.state is _MonoAppShellState
          ? place.state as _MonoAppShellState
          : place.findAncestorStateOfType<_MonoAppShellState>();
      if (shell != null) return shell._navigatorAt(place);
    }
    assert(false, 'No MonoAppShell is around the context of openDetail, or around the page that opened its surface.');
    return Navigator.of(context);
  }

  @override
  State<MonoAppShell> createState() => _MonoAppShellState();
}

class _MonoAppShellState extends State<MonoAppShell> implements PageHost, RouterPagesHost {
  final GlobalKey _content = GlobalKey();
  final GlobalKey _tabBar = GlobalKey();
  final Map<ShellPart, GlobalKey> _parts = {for (final part in ShellPart.values) part: GlobalKey()};
  final Map<String, GlobalKey<DestinationPagesState>> _pages = {};
  final PageTabOrder _tabOrder = PageTabOrder();
  late final OrderedTraversalPolicy _partOrder = OrderedTraversalPolicy(
    secondary: _tabOrder,
    requestFocusCallback: showFocused,
  );
  late final ShellFocus _focus = ShellFocus(layout: () => _layout, current: () => _idAt(widget.currentIndex));
  late bool _own = widget.initialCollapsed;
  MonoLayout _layout = MonoLayout.phone;
  double? _tabBarHeight;

  bool get _isCollapsed => widget.collapsed ?? _own;

  List<MonoDestination> get _destinations => [for (final group in widget.groups) ...group.destinations];

  /// The pages of the current destination, or null with a router.
  DestinationPagesState? get _current => _pages[_idAt(widget.currentIndex)]?.currentState;

  /// The navigator for a detail page that opens from [place].
  NavigatorState _navigatorAt(BuildContext place) {
    final pages = place.findAncestorStateOfType<DestinationPagesState>();
    if (_pages.values.any((key) => pages != null && key.currentState == pages)) return pages!.navigator!;
    // A control of a bar has no destination around it.
    return _current?.navigator ?? Navigator.of(place);
  }

  String? _idAt(int index) => index < 0 ? null : _destinations.elementAtOrNull(index)?.id;

  @override
  void initState() {
    super.initState();
    _focus;
  }

  PageKeysState? _keys;

  @override
  BuildContext? get shownPage => _focus.shownPage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keys?.remove(this);
    _keys = context.findAncestorStateOfType<PageKeysState>()?..add(this);
  }

  @override
  void didUpdateWidget(MonoAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final destination in _destinations) destination.id};
    _focus.keepOnly(ids);
    _pages.removeWhere((id, _) => widget.builder == null || !ids.contains(id));
    _phoneBars.removeWhere((id, _) => !ids.contains(id));
    _findBelow(oldWidget);
  }

  @override
  void dispose() {
    _setBelow(null);
    _facts.dispose();
    _keys?.remove(this);
    _focus.dispose();
    super.dispose();
  }

  void _setCollapsed(bool collapsed) {
    if (widget.collapsed == null) setState(() => _own = collapsed);
    widget.onCollapsedChanged?.call(collapsed);
  }

  /// With a router, the app shows the first level.
  ValueChanged<int>? get _reselect => widget.builder == null ? widget.onReselected : _onReselected;

  /// The navigator of a router that shows in the content, or null.
  NavigatorState? _navigatorOfRouter() {
    NavigatorState? result;
    void visit(Element element) {
      if (result != null) return;
      if (element is StatefulElement && element.state is NavigatorState && isPageShown(element)) {
        result = element.state as NavigatorState;
      } else {
        element.visitChildElements(visit);
      }
    }

    _content.currentContext?.visitChildElements(visit);
    return result;
  }

  void _onReselected(int index) {
    _current?.showFirstLevel();
    widget.onReselected?.call(index);
  }

  /// The bars that each destination has on a phone. A destination that the user left keeps its own, thus its page does not move.
  final Map<String, _PhoneBars> _phoneBars = {};

  /// What the bar shows. The app can put it into a widget of its own.
  final BarFacts _facts = BarFacts();

  /// The pages of a router in the content.
  final Set<RouterPageState> _routerPages = {};

  /// The first level of a router with a detail page above it, until the motion of the detail page ends. On a phone, it has the
  /// bars, thus they move with it.
  RouterPageState? _below;

  /// The bar of the last first level. The app gives no bar while a detail page is open.
  ({Widget? bar, bool isPhoneBar}) _firstBar = (bar: null, isPhoneBar: false);

  /// Builds a page of the router: the one that has the bars, or a page as it is.
  late Widget Function(BuildContext context, {required bool isBelow, required Widget child}) _buildRouterPage;

  @override
  void addPage(RouterPageState page) => _routerPages.add(page);

  @override
  void removePage(RouterPageState page) {
    _routerPages.remove(page);
    if (page != _below) return;
    _setBelow(null);
    _rebuild();
  }

  @override
  Widget buildPage(BuildContext context, RouterPageState page, Widget child) =>
      _buildRouterPage(context, isBelow: page == _below, child: child);

  /// Finds the first level at the start of the motion of a detail page, and at the start of its return.
  void _findBelow(MonoAppShell oldWidget) {
    if (widget.builder != null || widget.currentIndex != oldWidget.currentIndex) return _setBelow(null);
    if (widget.detail && !oldWidget.detail) {
      _setBelow(_routerPages.where(_isFirstLevel).firstOrNull);
    } else if (!widget.detail && oldWidget.detail) {
      final below = _below ?? _routerPages.where(_isFirstLevel).firstOrNull;
      _setBelow(below == null || below.route.secondaryAnimation!.isDismissed ? null : below);
    }
  }

  /// True for the first page of the navigator that shows. A router can have a navigator for each destination, and a page can have
  /// one of its own.
  bool _isFirstLevel(RouterPageState page) {
    final navigator = page.route.navigator?.context;
    return navigator != null &&
        page.route.isFirst &&
        navigator.findAncestorStateOfType<NavigatorState>() == context.findAncestorStateOfType<NavigatorState>() &&
        isPageShown(navigator);
  }

  void _setBelow(RouterPageState? page) {
    if (page == _below) return;
    _below?.route.secondaryAnimation?.removeStatusListener(_onBelow);
    _below = page;
    page?.route.secondaryAnimation?.addStatusListener(_onBelow);
  }

  void _onBelow(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || widget.detail) return;
    _setBelow(null);
    _rebuild();
  }

  /// A page can go away while the tree builds.
  void _rebuild() {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else if (mounted) {
      setState(() {});
    }
  }

  /// The bars of a phone go into the first level while a detail page is above it.
  void _onDetail() {
    if (_layout == MonoLayout.phone) setState(() {});
  }

  /// The toasts keep out of the tab bar, also when a label goes to a second line.
  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final bar = _tabBar.currentContext;
    // Below a detail page, the bar has no layout.
    if (!mounted || bar == null || !isPageShown(bar)) return;
    final free = bar.size!.height - MediaQuery.viewPaddingOf(context).bottom;
    if (free != _tabBarHeight) setState(() => _tabBarHeight = free);
  });

  @override
  Widget build(BuildContext context) {
    assert(hasDifferentIds('MonoAppShell', _destinations));
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final data = MediaQuery.of(context);
    final safe = data.viewPadding;
    final direction = Directionality.of(context);
    final isLtr = direction == TextDirection.ltr;
    final layout = MonoWindow.of(context).layout;
    if (layout != _layout) _phoneBars.clear();
    _layout = layout;
    final isPhone = _layout == MonoLayout.phone;
    // On a phone, a detail page covers the bars, and the bars move with the first level below it.
    final hasRouter = widget.builder == null;
    final phoneHeader = isPhone
        ? widget.phoneHeaderBuilder?.call(context, widget.currentIndex) ?? widget.phoneHeader
        : null;
    // A detail page with the bar of the shell does not move over the bars.
    final isCovered =
        isPhone &&
        (hasRouter ? _below != null && !(widget.detail && phoneHeader != null) : _current?.hasDetail ?? false);
    final fills = isPhone && (!hasRouter || isCovered);
    if (!widget.detail) {
      // The detail page can open in a wide window that then becomes narrow, for example when the user turns the phone.
      final own = phoneHeader ?? widget.phoneHeader;
      _firstBar = (bar: own ?? widget.header, isPhoneBar: own != null);
    }
    final bar = widget.detail
        ? (isCovered ? _firstBar.bar : phoneHeader ?? (isPhone ? null : widget.header))
        : phoneHeader ?? widget.header;
    final hasTabBar = isPhone && (!widget.detail || isCovered);
    // A tab bar that comes back can have a different height.
    if (!hasTabBar) _tabBarHeight = null;
    // The keyboard covers the tab bar. While it comes in, and with the low bar of a hardware keyboard, the tab bar still shows.
    final isTyping = data.viewInsets.bottom > (_tabBarHeight ?? mono.size.tabBar) + safe.bottom;
    final isAboveTabBar = hasTabBar && !isTyping;
    MediaQueryData below({required bool hasBar}) => data
        .removeViewInsets(removeBottom: isAboveTabBar)
        .removeViewPadding(
          removeTop: hasBar,
          removeLeft: !isPhone && isLtr,
          removeRight: !isPhone && !isLtr,
          removeBottom: isAboveTabBar,
        );
    final inner = below(hasBar: bar != null);
    final bars = [
      if (hasTabBar)
        _part(
          ShellPart.tabBar,
          ToastSpace(
            bottom: isCovered ? 0 : _tabBarHeight ?? mono.size.tabBar,
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                _measure();
                return true;
              },
              child: SizeChangedLayoutNotifier(key: _tabBar, child: _tabs(context)),
            ),
          ),
        ),
      if (bar != null) _part(ShellPart.header, BarPlace(facts: _facts, child: bar)),
    ];
    // The bar is in the tree when these are read. A bar with no widget of the app around it is known before.
    bool hasTitle() => isPhone && bar != null && (bar is MonoAppBar ? bar.hasMainHeading : _facts.hasMainHeading);
    String? pathEnd() => isPhone || bar == null ? null : (bar is MonoAppBar ? pathEndOf(bar.child) : _facts.pathEnd);
    Widget scope({
      required bool hasPhoneBar,
      required bool Function() hasTitle,
      required String? Function() pathEnd,
      bool hasDetailBar = false,
      required Widget child,
    }) => ListenableBuilder(
      listenable: _facts,
      builder: (context, child) => PageBarScope(
        hasPhoneBar: hasPhoneBar,
        hasTitle: hasTitle(),
        pathEnd: pathEnd(),
        hasDetailBar: hasDetailBar,
        child: child!,
      ),
      child: child,
    );
    final phoneBars = (hasBar: bar != null, isPhoneBar: phoneHeader != null || widget.detail, hasTitle: hasTitle());
    if (_idAt(widget.currentIndex) case final id?) _phoneBars[id] = phoneBars;
    Widget firstLevel(int index, Widget child) {
      final isCurrent = index == widget.currentIndex;
      final own = _phoneBars[_idAt(index)] ?? phoneBars;
      return _FirstLevel(
        bars: isCovered && isCurrent ? bars : const [],
        isTyping: isTyping,
        isCurrent: isCurrent,
        around: data,
        child: MediaQuery(
          data: below(hasBar: own.hasBar),
          child: scope(
            hasPhoneBar: own.isPhoneBar,
            hasTitle: () {
              if (!isCurrent) return own.hasTitle;
              final result = hasTitle();
              if (_idAt(index) case final id?) {
                _phoneBars[id] = (hasBar: own.hasBar, isPhoneBar: own.isPhoneBar, hasTitle: result);
              }
              return result;
            },
            pathEnd: pathEnd,
            child: child,
          ),
        ),
      );
    }

    // The detail pages of a router have the full window of a phone. The shell gives the bars to the page below them.
    Widget router(Widget child) => _FirstLevel(
      bars: const [],
      isTyping: isTyping,
      around: data,
      child: MediaQuery(
        data: isCovered ? data : inner,
        child: scope(
          hasPhoneBar: phoneHeader != null || widget.detail || isCovered,
          hasTitle: () => !isCovered && hasTitle(),
          pathEnd: pathEnd,
          hasDetailBar: widget.detail && phoneHeader != null,
          child: RouterPages(host: this, child: child),
        ),
      ),
    );
    _buildRouterPage = (context, {required isBelow, required child}) {
      final hasBars = isBelow && isCovered;
      final around = MediaQuery.of(context);
      final page = PageBarScope.maybeOf(context)!;
      return _FirstLevel(
        bars: hasBars ? bars : const [],
        isTyping: isTyping,
        around: hasBars ? data : around,
        child: MediaQuery(
          data: hasBars ? inner : around,
          child: scope(
            hasPhoneBar: hasBars ? _firstBar.isPhoneBar : page.hasPhoneBar,
            hasTitle: () => hasBars ? hasTitle() : page.hasTitle,
            pathEnd: () => page.pathEnd,
            hasDetailBar: page.hasDetailBar,
            child: child,
          ),
        ),
      );
    };
    return MonoSideSheetSpace(
      child: ShellScope(
        layout: _layout,
        isCollapsed: _isCollapsed,
        onCollapsedChanged: _setCollapsed,
        child: DestinationNodes(
          nodeOf: _focus.nodeOf,
          child: ColoredBox(
            color: mono.color.bg,
            child: FocusTraversalGroup(
              policy: _partOrder,
              child: CustomMultiChildLayout(
                delegate: ShellLayout(
                  direction: direction,
                  isTyping: isTyping,
                  fills: fills,
                  skip: Offset((isLtr ? safe.left : safe.right) + geometry.skipOffset, safe.top + geometry.skipOffset),
                ),
                children: [
                  _part(
                    ShellPart.content,
                    BarSpace.from(
                      child: MediaQuery(
                        data: fills ? data : inner,
                        child: ClipRect(
                          key: _content,
                          child: FocusHome(focusNode: _focus.content, child: _screen(context, firstLevel, router)),
                        ),
                      ),
                    ),
                  ),
                  if (!isPhone)
                    _part(
                      ShellPart.navigation,
                      MediaQuery(
                        data: data.removeViewPadding(removeTop: bar != null),
                        child: ScrollRelay(content: _content, child: _side(context)),
                      ),
                    ),
                  if (!isCovered) ...bars,
                  _part(ShellPart.skip, SkipLink(label: widget.skipLabel, onPressed: _focus.focusContent)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A part has its own group in the sequence of Tab.
  Widget _part(ShellPart part, Widget child) => LayoutId(
    id: part,
    child: Focus(
      key: _parts[part],
      focusNode: _focus.areas[part],
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      child: FocusTraversalOrder(
        order: NumericFocusOrder(part.index.toDouble()),
        child: FocusTraversalGroup(policy: _tabOrder, child: child),
      ),
    ),
  );

  Widget _side(BuildContext context) => _layout == MonoLayout.desktop && !_isCollapsed
      ? MonoSidebar(
          label: widget.label,
          groups: widget.groups,
          currentIndex: widget.currentIndex,
          onSelected: widget.onSelected,
          onReselected: _reselect,
          maxCount: widget.maxCount,
          footer: widget.sidebarFooter,
        )
      : MonoNavigationRail(
          label: widget.label,
          destinations: _destinations,
          currentIndex: widget.currentIndex,
          onSelected: widget.onSelected,
          onReselected: _reselect,
          maxCount: widget.maxCount,
        );

  Widget _tabs(BuildContext context) {
    if (_tabBarHeight == null) _measure();
    return MonoTabBar(
      label: widget.label,
      destinations: _destinations,
      currentIndex: widget.currentIndex,
      onSelected: widget.onSelected,
      onReselected: _reselect,
      maxCount: widget.maxCount,
    );
  }

  Widget _screen(
    BuildContext context,
    Widget Function(int index, Widget child) firstLevel,
    Widget Function(Widget child) router,
  ) {
    final builder = widget.builder;
    return Semantics(
      role: SemanticsRole.main,
      label: widget.contentLabel,
      container: true,
      explicitChildNodes: true,
      child: builder == null
          ? NavigatorPopHandler(
              onPopWithResult: (_) => _navigatorOfRouter()?.maybePop(),
              child: SharedPhotoScope(child: router(widget.child!)),
            )
          : DestinationStack(
              index: widget.currentIndex,
              names: [for (final destination in _destinations) destination.id],
              builder: (context, index) => DestinationPages(
                key: _pages[_idAt(index)!] ??= GlobalKey(),
                isCurrent: index == widget.currentIndex,
                restorationScopeId: 'app-shell/${_idAt(index)}',
                observers: () => widget.observersBuilder?.call(_destinations[index]) ?? const [],
                onDetail: _onDetail,
                builder: (context) => firstLevel(index, Builder(builder: (context) => builder(context, index))),
              ),
            ),
    );
  }
}

/// The bars of a phone around the first level of a destination.
typedef _PhoneBars = ({bool hasBar, bool isPhoneBar, bool hasTitle});

/// The first level of a destination: its content, and the bars of a phone while a detail page is above it.
class _FirstLevel extends StatefulWidget {
  const _FirstLevel({
    required this.bars,
    required this.isTyping,
    this.isCurrent = true,
    required this.around,
    required this.child,
  });

  final List<Widget> bars;
  final bool isTyping;

  /// False for a destination that the user left. It keeps the space of its own bars.
  final bool isCurrent;

  /// The window around the bars.
  final MediaQueryData around;
  final Widget child;

  @override
  State<_FirstLevel> createState() => _FirstLevelState();
}

class _FirstLevelState extends State<_FirstLevel> {
  EdgeInsets _space = EdgeInsets.zero;
  Size? _window;

  @override
  Widget build(BuildContext context) {
    final space = BarSpace.of(context);
    final window = widget.around.size;
    if (widget.isCurrent || window != _window) _space = space;
    _window = window;
    return MediaQuery(
      data: widget.around,
      child: CustomMultiChildLayout(
        delegate: ShellLayout(
          direction: Directionality.of(context),
          isTyping: widget.isTyping,
          space: widget.bars.isEmpty ? _space : EdgeInsets.zero,
        ),
        children: [
          LayoutId(
            id: ShellPart.content,
            child: ClipRect(child: widget.child),
          ),
          ...widget.bars,
        ],
      ),
    );
  }
}

/// The button that changes the sidebar of a [MonoAppShell] to the rail, and back. Put it at the start of the app bar.
///
/// It shows only from 1024 px, where the sidebar can show.
class MonoAppShellToggle extends StatelessWidget implements WindowPart {
  /// Makes the button.
  const MonoAppShellToggle({super.key, this.label, this.focusNode});

  /// The name of the button. It does not change with the state. The default is "Sidebar".
  final String? label;

  /// The focus of the button.
  final FocusNode? focusNode;

  @override
  bool showsIn(BuildContext context) => ShellScope.maybeOf(context)?.layout == MonoLayout.desktop;

  @override
  Widget build(BuildContext context) {
    final shell = ShellScope.maybeOf(context);
    assert(shell != null, 'Put the MonoAppShellToggle in the header of a MonoAppShell.');
    if (shell == null || shell.layout != MonoLayout.desktop) return const SizedBox.shrink();
    final isOpen = !shell.isCollapsed;
    // One node for a screen reader: the button and its state.
    return MergeSemantics(
      child: Semantics(
        expanded: isOpen,
        value: spokenOpen(context, open: isOpen),
        child: MonoIconButton(
          label: label ?? MonoLocalizations.of(context).appShellSidebar,
          icon: const MonoIcon(MonoIcons.sidebar),
          focusNode: focusNode,
          onPressed: () => shell.onCollapsedChanged(isOpen),
        ),
      ),
    );
  }
}
