import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/destination_stack.dart';
import '../../app/mono_window.dart';
import '../../app/shared_photo.dart';
import '../../app/status_bar_tap.dart';
import '../../app/toast_layer.dart';
import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/kept_focus.dart';
import '../../base/shell_scope.dart';
import '../../base/spoken.dart';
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
/// Use one shell for all the screens of the app.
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
///   phoneHeader: MonoAppBar.primary(title: titles[index]),
///   builder: (context, index) => pages[index],
/// )
/// ```
class MonoAppShell extends StatefulWidget {
  /// Makes a shell that keeps the content of each destination: its state, its scroll position, and its own `Navigator`.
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
    this.phoneHeader,
    this.detail = false,
    this.collapsed,
    this.initialCollapsed = false,
    this.onCollapsedChanged,
    this.sidebarFooter,
    this.skipLabel,
    this.contentLabel,
    required IndexedWidgetBuilder this.builder,
  }) : child = null;

  /// Makes a shell for a router that gives the content, for example a `Navigator` or the child of a shell route.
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
  }) : builder = null;

  /// The name of the navigation for a screen reader, for example Main.
  final String label;

  /// The destinations in groups. Each destination has a different label. The tab bar shows the destinations with
  /// [MonoDestination.inTabBar], three to five. Give each other destination a link on one of these screens.
  final List<MonoDestinationGroup> groups;

  /// The index of the current destination, through all the groups.
  final int currentIndex;

  /// Called with the index of the destination that the user selects.
  final ValueChanged<int> onSelected;

  /// Called for a press on the current destination: show its first level again. With no [onReselected], the shell calls
  /// [onSelected].
  final ValueChanged<int>? onReselected;

  /// The largest count that shows in each bar. A larger count shows the maximum and a plus sign.
  final int maxCount;

  /// The app bar. Put a [MonoAppShellToggle] at its start.
  final Widget? header;

  /// The app bar below 768 px. The default is [header].
  final Widget? phoneHeader;

  /// True for a detail screen: below 768 px, no tab bar shows. Give a [phoneHeader] with Back.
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

  @override
  State<MonoAppShell> createState() => _MonoAppShellState();
}

class _MonoAppShellState extends State<MonoAppShell> {
  final GlobalKey _content = GlobalKey();
  final GlobalKey _tabBar = GlobalKey();
  late final ShellFocus _focus = ShellFocus(layout: () => _layout, current: () => _labelAt(widget.currentIndex));
  late bool _own = widget.initialCollapsed;
  MonoLayout _layout = MonoLayout.phone;
  double? _tabBarHeight;

  bool get _isCollapsed => widget.collapsed ?? _own;

  List<MonoDestination> get _destinations => [for (final group in widget.groups) ...group.destinations];

  String? _labelAt(int index) => index < 0 ? null : _destinations.elementAtOrNull(index)?.label;

  @override
  void initState() {
    super.initState();
    _focus;
  }

  @override
  void didUpdateWidget(MonoAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _focus.keepOnly({for (final destination in _destinations) destination.label});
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

  /// The toasts keep out of the tab bar, also when a label goes to a second line.
  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final height = _tabBar.currentContext?.size?.height;
    if (!mounted || height == null) return;
    final free = height - MediaQuery.viewPaddingOf(context).bottom;
    if (free != _tabBarHeight) setState(() => _tabBarHeight = free);
  });

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppShellGeometry(mono);
    final data = MediaQuery.of(context);
    final safe = data.viewPadding;
    final direction = Directionality.of(context);
    final isLtr = direction == TextDirection.ltr;
    _layout = MonoWindow.of(context).layout;
    final isPhone = _layout == MonoLayout.phone;
    final bar = isPhone ? widget.phoneHeader ?? widget.header : widget.header;
    final hasTabBar = isPhone && !widget.detail;
    final isTyping = data.viewInsets.bottom > 0;
    final inner = data.removeViewPadding(
      removeTop: bar != null,
      removeLeft: !isPhone && isLtr,
      removeRight: !isPhone && !isLtr,
      removeBottom: hasTabBar && !isTyping,
    );
    return MonoSideSheetSpace(
      child: ShellScope(
        layout: _layout,
        isCollapsed: _isCollapsed,
        onCollapsedChanged: _setCollapsed,
        hasPhoneBar: isPhone && widget.phoneHeader != null,
        hasTitleInBar: isPhone && bar is MonoAppBar && bar.hasMainHeading,
        child: DestinationNodes(
          nodeOf: _focus.nodeOf,
          child: ColoredBox(
            color: mono.color.bg,
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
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
                  _part(ShellPart.skip, SkipLink(label: widget.skipLabel, onPressed: _focus.content.requestFocus)),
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
        child: FocusTraversalGroup(child: child),
      ),
    ),
  );

  Widget _side(BuildContext context) => _layout == MonoLayout.desktop && !_isCollapsed
      ? MonoSidebar(
          label: widget.label,
          groups: widget.groups,
          currentIndex: widget.currentIndex,
          onSelected: widget.onSelected,
          onReselected: widget.onReselected,
          maxCount: widget.maxCount,
          footer: widget.sidebarFooter,
        )
      : MonoNavigationRail(
          label: widget.label,
          destinations: _destinations,
          currentIndex: widget.currentIndex,
          onSelected: widget.onSelected,
          onReselected: widget.onReselected,
          maxCount: widget.maxCount,
        );

  Widget _tabs(BuildContext context) {
    if (_tabBarHeight == null) _measure();
    return MonoTabBar(
      label: widget.label,
      destinations: _destinations,
      currentIndex: widget.currentIndex,
      onSelected: widget.onSelected,
      onReselected: widget.onReselected,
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
          ? SharedPhotoScope(child: widget.child!)
          : DestinationStack(
              index: widget.currentIndex,
              count: _destinations.length,
              builder: (context, index) => _Screen(child: Builder(builder: (context) => builder(context, index))),
            ),
    );
  }
}

/// The content of one destination. It has its own scroll position, also for a press on the status bar of an iPhone.
class _Screen extends StatefulWidget {
  const _Screen({required this.child});

  final Widget child;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _scroll,
    child: StatusBarTap(child: SharedPhotoScope(child: widget.child)),
  );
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
