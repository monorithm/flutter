import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'field_value.dart';

/// Gets Back while a surface that is not a route is open, for example a popover. Back then closes only the surface, and not
/// the page.
///
/// A route with [HoldsBack] keeps the guard in itself. The app can then close the route from the surface, with a result.
/// Above each other route, for example a `MaterialPageRoute`, the guard is a route with no look and no focus. It gives a pop with
/// a result to the page below it. A pop with no result closes only the surface, because it can also be a step of
/// `Navigator.popUntil`, and the user must not lose a page. A `LocalHistoryEntry` is not sufficient there: a `PopScope` of the
/// page gets Back before it, and a surface in a second navigator does not get Back.
final class BackGuard {
  /// Calls [onBack] for Back while the guard holds.
  BackGuard(this.onBack);

  /// Closes the surface.
  final VoidCallback onBack;

  _BackRoute? _route;
  HoldsBack<Object?>? _holder;

  /// True when nothing opened above the surface, for example a dialog.
  bool get isTop {
    if (_holder case final holder?) return holder.isCurrent && holder._guards.last == this;
    return _route == null || !_route!.isActive || _route!.isCurrent;
  }

  /// The route below [route], if [route] belongs to a guard. Such a route has no look: it covers no page. Else null.
  static Route<Object?>? routeBelow(Route<Object?> route) => route is _BackRoute ? route._below : null;

  /// Closes the surfaces that are open in [route] or above it, for example before the action of its close button. A press closes
  /// them at its start, and an action of a screen reader has no press. A different route above [route] keeps them open.
  static void closeAbove(HoldsBack<Object?> route) {
    final guards = [...route._guards];
    Route<Object?>? above;
    route.navigator?.popUntil((top) {
      above = top;
      return true;
    });
    for (; above != route; above = routeBelow(above!)) {
      if (above case _BackRoute(:final guard)) {
        guards.insert(route._guards.length, guard);
      } else {
        return;
      }
    }
    for (final guard in guards.reversed) {
      guard.onBack();
    }
  }

  static PointerDownEvent? _press;

  /// True during the callbacks of a pointer down. [PressWatch] knows the press only after them.
  static bool _isAtPress = false;

  /// True during the callbacks of a pointer up in a surface. [PressWatch] knows the end of the press only after them.
  static bool _isAtLift = false;

  /// True when a press outside of the surface closes it. One press closes only the top surface: a second press closes the
  /// next one.
  bool takesPress(PointerDownEvent event) {
    if (!isTop || identical(_press, event)) return false;
    _press = event;
    _isAtPress = true;
    scheduleMicrotask(() => _isAtPress = false);
    return true;
  }

  /// Tells the end of a press in a surface, before its control gets it. The control can close the surface and then its page:
  /// the guard must not be above the page at that time.
  static void lift() {
    _isAtLift = true;
    scheduleMicrotask(() => _isAtLift = false);
  }

  /// Starts at the open of the surface.
  void hold(BuildContext context) {
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    if (navigator == null || _route != null || _holder != null) return;
    if (_pageOf(context, navigator) case final HoldsBack<Object?> page when page.isCurrent) {
      _holder = page.._add(this);
      return;
    }
    final route = _route = _BackRoute(this);
    PressWatch.hold();
    _whenFree(() {
      if (_route == route && navigator.mounted) unawaited(navigator.push(route));
    });
  }

  /// The page or the dialog of [context] in [root]. A page in a second navigator is a part of a page in [root].
  static ModalRoute<Object?>? _pageOf(BuildContext context, NavigatorState root) {
    var page = ModalRoute.of(context);
    while (page != null && page.navigator != root) {
      final navigator = page.navigator;
      if (navigator == null) return null;
      page = ModalRoute.of(navigator.context);
    }
    return page;
  }

  /// Ends at the close of the surface, and before an action that opens a different page.
  void release() {
    _holder?._remove(this);
    _holder = null;
    final route = _route;
    if (route == null) return;
    _route = null;
    _whenFree(() {
      if (route.isActive) route.navigator?.removeRoute(route);
      PressWatch.release();
    });
  }
}

/// A route that gives Back to the surfaces that are open in it, for example a menu, before its own content gets it.
///
/// A pop of the app closes the route together with its surfaces.
mixin HoldsBack<T> on ModalRoute<T> {
  final List<BackGuard> _guards = [];

  /// True when no surface is open in the route and no route is above it.
  bool get isTop => isCurrent && _guards.isEmpty;

  void _add(BackGuard guard) {
    _guards.add(guard);
    if (_guards.length == 1) _tell();
  }

  void _remove(BackGuard guard) {
    _guards.remove(guard);
    if (_guards.isEmpty) _tell();
  }

  /// Tells the system if the app gets Back now. Android closes the app if not.
  void _tell() => SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      final context = subtreeContext;
      if (!isActive || !isCurrent || context == null || !context.mounted) return;
      NavigationNotification(canHandlePop: popDisposition == RoutePopDisposition.doNotPop).dispatch(context);
    })
    ..ensureVisualUpdate();

  @override
  RoutePopDisposition get popDisposition => _guards.isEmpty ? super.popDisposition : RoutePopDisposition.doNotPop;

  @override
  void onPopInvokedWithResult(bool didPop, T? result) {
    if (!didPop && _guards.isNotEmpty) return _guards.last.onBack();
    super.onPopInvokedWithResult(didPop, result);
  }

  /// A new page covers the surfaces: they close.
  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute is! PageRoute || _guards.isEmpty) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final guard in _guards.reversed.toList()) {
        guard.onBack();
      }
    });
  }
}

/// A navigator does not change during a build. It also cancels each press at a change: a press outside of a popover would
/// then close the popover, and the pressed control would do nothing. Thus the change waits for the end of the press.
///
/// At the end of a press in a surface, there is no press to cancel.
void _whenFree(VoidCallback work) {
  if (BackGuard._isAtPress) return scheduleMicrotask(() => afterPress(work));
  _outsideBuild(BackGuard._isAtLift ? work : () => afterPress(work));
}

/// A navigator does not change during a build.
void _outsideBuild(VoidCallback work) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    scheduler.addPostFrameCallback((_) => work());
  } else {
    work();
  }
}

/// Tells a press out of [child] and of the other regions with the same [group].
///
/// A `TapRegion` tells nothing while a route is above its page, and a [BackGuard] is such a route.
class OutsidePress extends SingleChildRenderObjectWidget {
  /// Calls [onOutside] at the pointer down.
  const OutsidePress({super.key, required this.group, this.onOutside, this.consumes = false, super.child});

  /// The groups of the regions around [context], from the inner one to the outer one. A part in a different layer of the
  /// screen, for example a tooltip, uses them to be a part of these regions.
  static List<Object> groupsOf(BuildContext context) {
    final groups = <Object>[];
    context.visitAncestorElements((element) {
      if (element.widget case OutsidePress(:final group)) groups.add(group);
      return true;
    });
    return groups;
  }

  /// The regions with the same group are one region, for example a trigger and its surface.
  final Object group;

  /// Called for a press at a different place.
  final ValueChanged<PointerDownEvent>? onOutside;

  /// True: the press does nothing at its place.
  final bool consumes;

  @override
  RenderTapRegion createRenderObject(BuildContext context) => RenderTapRegion(
    registry: TapRegionRegistry.maybeOf(context),
    groupId: group,
    onTapOutside: _callback,
    consumeOutsideTaps: consumes,
  );

  @override
  void updateRenderObject(BuildContext context, RenderTapRegion renderObject) => renderObject
    ..registry = TapRegionRegistry.maybeOf(context)
    ..groupId = group
    ..onTapOutside = _callback
    ..consumeOutsideTaps = consumes;

  TapRegionCallback? get _callback => onOutside;
}

class _BackRoute extends OverlayRoute<Object?> {
  _BackRoute(this.guard) : super(requestFocus: false);

  final BackGuard guard;
  Route<Object?>? _below;

  /// The number of the fingers that are down.
  int _fingers = 0;

  @override
  Iterable<OverlayEntry> createOverlayEntries() => [
    OverlayEntry(
      // Above the page, thus it gets the end of a press before the control of the page.
      builder: (context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _fingers++,
        onPointerUp: (_) => _lift(),
        onPointerCancel: (_) => _fingers--,
        child: const SizedBox.expand(),
      ),
    ),
  ];

  /// A press on the page closed the surface at its start. The control of this press can now close its page, or put a different
  /// page in its place: this route must not be above the page at that time. The press of a different finger continues.
  void _lift() {
    if (--_fingers == 0 && isActive && guard._route != this) navigator?.removeRoute(this);
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _below = previousRoute;
  }

  /// A new page covers the surface: it closes.
  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute is! PageRoute) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (guard._route == this) guard.onBack();
    });
  }

  /// Back closes only the surface.
  @override
  RoutePopDisposition get popDisposition => RoutePopDisposition.doNotPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (!didPop && guard._route == this) guard.onBack();
    super.onPopInvokedWithResult(didPop, result);
  }

  bool _isInSearch = false;

  /// `Navigator.popUntilWithResult` reads this before it gives the result to a pop. This result is not for the page.
  @override
  bool get willHandlePopInternally {
    _isInSearch = true;
    scheduleMicrotask(() => _isInSearch = false);
    return super.willHandlePopInternally;
  }

  /// A pop with a result is for the page: the page gets the result, and the surface goes with it.
  @override
  bool didPop(Object? result) {
    final pops = super.didPop(result);
    if (guard._route == this) {
      guard._route = null;
      PressWatch.release();
      guard.onBack();
      final (navigator, below) = (this.navigator, _below);
      // A navigator does not permit a pop during a pop.
      if (result != null && !_isInSearch && below != null && !below.isFirst) {
        scheduleMicrotask(() {
          if (navigator!.mounted && below.isCurrent) navigator.pop(result);
        });
      }
    }
    return pops;
  }
}
