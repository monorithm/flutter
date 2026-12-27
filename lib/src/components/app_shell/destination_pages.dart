import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_page_route.dart';
import '../../app/shared_photo.dart';
import '../../app/status_bar_tap.dart';

/// The pages of one destination of an app shell: its first level, and the detail pages that open next to the navigation.
class DestinationPages extends StatefulWidget {
  /// Makes the pages above the first level [builder].
  const DestinationPages({super.key, required this.isCurrent, required this.onDetail, required this.builder});

  /// True for the destination that shows.
  final bool isCurrent;

  /// Called when the first detail page opens, and when the last one closes.
  final VoidCallback onDetail;

  /// Builds the first level.
  final WidgetBuilder builder;

  @override
  State<DestinationPages> createState() => DestinationPagesState();
}

/// The state of the [DestinationPages]. The app shell opens and closes the pages with it.
class DestinationPagesState extends State<DestinationPages> {
  final GlobalKey<NavigatorState> _navigator = GlobalKey();
  final GlobalKey _first = GlobalKey();
  late final _DetailPages _details = _DetailPages(_onDetail);

  /// The navigator of the destination.
  NavigatorState? get navigator => _navigator.currentState;

  /// True while a detail page is open.
  bool get hasDetail => _details.isNotEmpty;

  /// Closes the detail pages. When no page is open, the first level goes to its top.
  ///
  /// A page that asks a question before it closes, for example a form with changes, asks it and stays.
  void showFirstLevel() {
    final navigator = this.navigator;
    if (navigator == null) return;
    var top = _topOf(navigator);
    if (top.isFirst) {
      if (_first.currentContext case final page?) scrollPageToTop(page);
      return;
    }
    while (!top.isFirst) {
      if (top.popDisposition == RoutePopDisposition.doNotPop) {
        navigator.maybePop();
        return;
      }
      navigator.pop();
      top = _topOf(navigator);
    }
  }

  static Route<Object?> _topOf(NavigatorState navigator) {
    late Route<Object?> top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  void _onDetail() {
    // A page can go away while the tree builds.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDetail();
      });
    } else if (mounted) {
      widget.onDetail();
    }
  }

  @override
  Widget build(BuildContext context) => SharedPhotoScope(
    // Back on Android closes a detail page first. A destination that does not show has no effect on Back.
    child: NavigatorPopHandler(
      enabled: widget.isCurrent,
      onPopWithResult: (_) => navigator?.maybePop(),
      child: Navigator(
        key: _navigator,
        observers: [_details],
        onGenerateRoute: (_) => _FirstLevel(
          builder: (context) => KeyedSubtree(key: _first, child: widget.builder(context)),
        ),
      ),
    ),
  );
}

/// The first level of a destination. It does not take the focus from the navigation when the user goes to the destination.
class _FirstLevel extends MonoPageRoute<void> {
  _FirstLevel({required super.builder});

  bool _wasBelow = false;

  @override
  bool get requestFocus => _wasBelow && super.requestFocus;

  @override
  void didPopNext(Route<Object?> nextRoute) {
    // The control that opened the detail page gets the focus back.
    _wasBelow = true;
    super.didPopNext(nextRoute);
  }
}

/// Knows if a detail page is open. A sheet or a menu is not a page.
class _DetailPages extends NavigatorObserver {
  _DetailPages(this.onChanged);

  final VoidCallback onChanged;
  final Set<Route<Object?>> _pages = {};

  bool get isNotEmpty => _pages.isNotEmpty;

  void _update({Route<Object?>? added, Route<Object?>? removed}) {
    final before = isNotEmpty;
    _pages.remove(removed);
    if (added is PageRoute<Object?>) _pages.add(added);
    if (before != isNotEmpty) onChanged();
  }

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) {
    if (previousRoute != null) _update(added: route);
  }

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) => _update(removed: route);

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) => _update(removed: route);

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) =>
      _update(added: _pages.contains(oldRoute) ? newRoute : null, removed: oldRoute);
}
