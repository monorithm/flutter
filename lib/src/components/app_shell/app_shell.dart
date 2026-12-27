import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/destination_stack.dart';
import '../../app/mono_page_route.dart';
import '../../app/mono_window.dart';
import '../../app/page_shown.dart';
import '../../app/shared_photo.dart';
import '../../app/toast_layer.dart';
import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/kept_focus.dart';
import '../../base/shell_scope.dart';
import '../../base/spoken.dart';
import '../../base/tab_order.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../app_bar/app_bar.dart';
import '../bottom_sheet/side_space.dart';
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
  /// The content of a different destination comes with a cross-fade of 150 ms.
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
    required IndexedWidgetBuilder this.builder,
  }) : phoneHeader = null,
       detail = false,
       child = null;

  /// Makes a shell for a router that gives the content, for example a `Navigator` or the child of a shell route.
  ///
  /// The router opens the detail pages, and it tells the shell with [detail]. Give [onReselected] to show the first level.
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
       phoneHeaderBuilder = null;

  /// The name of the navigation for a screen reader, for example Main.
  final String label;

  /// The destinations in groups. Each destination has a different label. The tab bar shows the destinations with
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
  /// Give the [MonoAppBar] itself, not a widget that builds it. Else the shell does not know that the bar has the title of the
  /// page, and you must set [MonoPageHead.titleInBar].
  final Widget? header;

  /// Builds the app bar of a destination below 768 px. The default is [header]. Give the [MonoAppBar] itself, as for [header].
  final IndexedWidgetBuilder? phoneHeaderBuilder;

  /// The app bar of the current screen below 768 px, with a router. The default is [header]. Give the [MonoAppBar] itself, as for
  /// [header]. Back closes the page on top in the navigator of the
  /// content. With no such navigator, give `onBack`.
  final Widget? phoneHeader;

  /// True for a detail screen of a router: below 768 px, no tab bar shows. Give a [phoneHeader] with Back.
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

  /// Builds the content of a destination, for the first time when the user goes to it. Use a [MonoPageBody] in it, or the full
  /// space.
  final IndexedWidgetBuilder? builder;

  /// The content of the router.
  final Widget? child;

  /// Opens a detail page, for example one order of a list.
  ///
  /// Below 768 px, the page covers the full shell, also the tab bar. In a wider window, it opens in the destination of
  /// [context], and the sidebar or the rail stays. Give the page a [MonoAppBar.detail] with Back.
  ///
  /// [context] is a context in the shell, or in a page that [openDetail] opened. The future gives the result of the page.
  static Future<T?> openDetail<T extends Object?>(BuildContext context, WidgetBuilder builder) =>
      _navigatorOf(context).push(MonoPageRoute<T>(builder: builder));

  static NavigatorState _navigatorOf(BuildContext context) {
    final nearest = Navigator.of(context);
    final shell = context.findAncestorStateOfType<_MonoAppShellState>();
    if (shell == null) return nearest;
    final around = Navigator.of(shell.context);
    if (shell._layout == MonoLayout.phone) return around;
    // A control of a bar has no destination around it.
    return nearest == around ? shell._current?.navigator ?? around : nearest;
  }

  @override
  State<MonoAppShell> createState() => _MonoAppShellState();
}

class _MonoAppShellState extends State<MonoAppShell> {
  final GlobalKey _content = GlobalKey();
  final GlobalKey _tabBar = GlobalKey();
  final Map<String, GlobalKey<DestinationPagesState>> _pages = {};
  final PageTabOrder _tabOrder = PageTabOrder();
  late final OrderedTraversalPolicy _partOrder = OrderedTraversalPolicy(
    secondary: _tabOrder,
    requestFocusCallback: showFocused,
  );
  late final ShellFocus _focus = ShellFocus(layout: () => _layout, current: () => _labelAt(widget.currentIndex));
  late bool _own = widget.initialCollapsed;
  MonoLayout _layout = MonoLayout.phone;
  double? _tabBarHeight;

  bool get _isCollapsed => widget.collapsed ?? _own;

  List<MonoDestination> get _destinations => [for (final group in widget.groups) ...group.destinations];

  /// The pages of the current destination, or null with a router.
  DestinationPagesState? get _current => _pages[_labelAt(widget.currentIndex)]?.currentState;

  String? _labelAt(int index) => index < 0 ? null : _destinations.elementAtOrNull(index)?.label;

  @override
  void initState() {
    super.initState();
    _focus;
  }

  @override
  void didUpdateWidget(MonoAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final labels = {for (final destination in _destinations) destination.label};
    _focus.keepOnly(labels);
    _pages.removeWhere((label, _) => widget.builder == null || !labels.contains(label));
  }

  @override
  void dispose() {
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

  /// A window that becomes narrow can have a detail page in the content. The page then has the full window.
  void _onDetail() {
    if (_layout == MonoLayout.phone) setState(() {});
  }

  /// The toasts keep out of the tab bar, also when a label goes to a second line.
  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final height = _tabBar.currentContext?.size?.height;
    if (!mounted || height == null) return;
    final free = height - MediaQuery.viewPaddingOf(context).bottom;
    if (free != _tabBarHeight) setState(() => _tabBarHeight = free);
  });

  /// Finds a label that two destinations have.
  bool _hasDifferentLabels() {
    final labels = <String>{};
    for (final destination in _destinations) {
      if (!labels.add(destination.label)) {
        throw FlutterError(
          'Two destinations of a MonoAppShell have the label "${destination.label}". '
          'Give each destination a different label, also in different groups.',
        );
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_hasDifferentLabels());
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final data = MediaQuery.of(context);
    final safe = data.viewPadding;
    final direction = Directionality.of(context);
    final isLtr = direction == TextDirection.ltr;
    _layout = MonoWindow.of(context).layout;
    final isPhone = _layout == MonoLayout.phone;
    final hasOwnDetail = isPhone && (_current?.hasDetail ?? false);
    final phoneHeader = isPhone
        ? widget.phoneHeaderBuilder?.call(context, widget.currentIndex) ?? widget.phoneHeader
        : null;
    final bar = hasOwnDetail ? null : phoneHeader ?? widget.header;
    final hasTabBar = isPhone && !widget.detail && !hasOwnDetail;
    // A tab bar that comes back can have a different height.
    if (!hasTabBar) _tabBarHeight = null;
    // The keyboard covers the tab bar. While it comes in, and with the low bar of a hardware keyboard, the tab bar still shows.
    final isTyping = data.viewInsets.bottom > (_tabBarHeight ?? mono.size.tabBar) + safe.bottom;
    final isAboveTabBar = hasTabBar && !isTyping;
    final inner = data
        .removeViewInsets(removeBottom: isAboveTabBar)
        .removeViewPadding(
          removeTop: bar != null,
          removeLeft: !isPhone && isLtr,
          removeRight: !isPhone && !isLtr,
          removeBottom: isAboveTabBar,
        );
    return MonoSideSheetSpace(
      child: ShellScope(
        layout: _layout,
        isCollapsed: _isCollapsed,
        onCollapsedChanged: _setCollapsed,
        hasPhoneBar: phoneHeader != null,
        hasTitleInBar: isPhone && bar is MonoAppBar && bar.hasMainHeading,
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
                  skip: Offset((isLtr ? safe.left : safe.right) + geometry.skipOffset, safe.top + geometry.skipOffset),
                ),
                children: [
                  _part(
                    ShellPart.content,
                    MediaQuery(
                      data: inner,
                      child: ClipRect(
                        key: _content,
                        child: FocusHome(focusNode: _focus.content, child: _screen(context)),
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
                  if (hasTabBar)
                    _part(
                      ShellPart.tabBar,
                      ToastSpace(
                        bottom: _tabBarHeight ?? mono.size.tabBar,
                        child: NotificationListener<SizeChangedLayoutNotification>(
                          onNotification: (_) {
                            _measure();
                            return true;
                          },
                          child: SizeChangedLayoutNotifier(key: _tabBar, child: _tabs(context)),
                        ),
                      ),
                    ),
                  if (bar != null) _part(ShellPart.header, bar),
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

  Widget _screen(BuildContext context) {
    final builder = widget.builder;
    return Semantics(
      role: SemanticsRole.main,
      label: widget.contentLabel,
      container: true,
      explicitChildNodes: true,
      child: builder == null
          ? NavigatorPopHandler(
              onPopWithResult: (_) => _navigatorOfRouter()?.maybePop(),
              child: SharedPhotoScope(child: widget.child!),
            )
          : DestinationStack(
              index: widget.currentIndex,
              names: [for (final destination in _destinations) destination.label],
              builder: (context, index) => DestinationPages(
                key: _pages[_labelAt(index)!] ??= GlobalKey(),
                isCurrent: index == widget.currentIndex,
                onDetail: _onDetail,
                builder: (context) => builder(context, index),
              ),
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
