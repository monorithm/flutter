import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../base/written_text.dart';

/// The keys that scroll a page: Page Up, Page Down, the arrow keys, Home, and End.
///
/// Flutter scrolls the nearest scroll view around the focus, or the primary one of the route. These keys also go past a list
/// that shows all its content, and they find the page in an app shell when the focus is not in the page. Home and End are the
/// keys that Flutter does not have.
class PageKeys extends StatefulWidget {
  /// Adds the keys to the pages in [child].
  const PageKeys({super.key, required this.child});

  /// The pages.
  final Widget child;

  @override
  State<PageKeys> createState() => PageKeysState();
}

/// A part with pages of its own, for example an app shell.
abstract interface class PageHost {
  /// The place of the part.
  BuildContext get context;

  /// A place in the page that shows now.
  BuildContext? get shownPage;
}

/// The state of [PageKeys], which knows the hosts of the pages.
class PageKeysState extends State<PageKeys> {
  static const Map<ShortcutActivator, Intent> _keys = {
    SingleActivator(LogicalKeyboardKey.home): _EdgeIntent(isEnd: false),
    SingleActivator(LogicalKeyboardKey.end): _EdgeIntent(isEnd: true),
  };

  late final Map<Type, Action<Intent>> _actions = {_EdgeIntent: _EdgeAction(this), ScrollIntent: _StepAction(this)};
  final List<PageHost> _hosts = [];

  /// Adds a [host] while it is in the tree.
  void add(PageHost host) => _hosts.add(host);

  /// Removes the [host].
  void remove(PageHost host) => _hosts.remove(host);

  /// The scroll view that the keys move for a focus at [context]: the nearest one that can scroll, the primary one of the page,
  /// or the one of the page in a host.
  ScrollPosition? _positionOf(BuildContext context) {
    for (
      var view = Scrollable.maybeOf(context, axis: Axis.vertical);
      view != null;
      view = Scrollable.maybeOf(view.context, axis: Axis.vertical)
    ) {
      if (_scrolls(view.position)) return view.position;
    }
    final page = _hosts.reversed.where((host) => _operates(host, context)).firstOrNull?.shownPage;
    return _primaryOf(context) ?? (page == null ? null : _primaryOf(page));
  }

  /// True when the focus is in the [host]. With the focus on nothing, true for a host that is the page, and not a part of a page.
  static bool _operates(PageHost host, BuildContext focus) {
    if (!host.context.mounted) return false;
    final scope = FocusManager.instance.primaryFocus;
    if (scope is FocusScopeNode && FocusScope.of(host.context, createDependency: false) == scope) {
      return Scrollable.maybeOf(host.context) == null;
    }
    var isIn = false;
    focus.visitAncestorElements((element) => !(isIn = element == host.context));
    return isIn;
  }

  static ScrollPosition? _primaryOf(BuildContext context) {
    final positions = PrimaryScrollController.maybeOf(context)?.positions ?? const [];
    return positions.length == 1 && _scrolls(positions.single) ? positions.single : null;
  }

  static bool _scrolls(ScrollPosition position) =>
      position.hasContentDimensions &&
      position.maxScrollExtent > position.minScrollExtent &&
      position.physics.shouldAcceptUserOffset(position);

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: _keys,
    child: Actions(actions: _actions, child: widget.child),
  );
}

class _EdgeIntent extends Intent {
  const _EdgeIntent({required this.isEnd});

  final bool isEnd;
}

class _EdgeAction extends ContextAction<_EdgeIntent> {
  _EdgeAction(this._pages);

  final PageKeysState _pages;

  /// In a text, the keys move the cursor. With no page that scrolls, a different part of the app can use them.
  @override
  bool isEnabled(_EdgeIntent intent, [BuildContext? context]) =>
      context != null && WrittenText.focused == null && _pages._positionOf(context) != null;

  @override
  void invoke(_EdgeIntent intent, [BuildContext? context]) {
    final position = context == null ? null : _pages._positionOf(context);
    position?.jumpTo(intent.isEnd ? position.maxScrollExtent : position.minScrollExtent);
  }
}

/// The action of Flutter, with the scroll view of [PageKeysState].
class _StepAction extends ContextAction<ScrollIntent> {
  _StepAction(this._pages);

  final PageKeysState _pages;
  final ScrollAction _scroll = ScrollAction();

  BuildContext? _placeFor(ScrollIntent intent, BuildContext? context) =>
      context == null || axisDirectionToAxis(intent.direction) == Axis.horizontal
      ? context
      : _pages._positionOf(context)?.context.notificationContext ?? context;

  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) => _scroll.isEnabled(intent, _placeFor(intent, context));

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) => _scroll.invoke(intent, _placeFor(intent, context));
}
