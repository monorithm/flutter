import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'field_value.dart';

/// Gets Back while a surface that is not a route is open, for example a popover. Back then closes only the surface, and not
/// the page.
///
/// It puts a route with no look and no focus above the page. A `LocalHistoryEntry` is not sufficient: a `PopScope` of the
/// page gets Back before it, and a surface in a second navigator does not get Back.
final class BackGuard {
  /// Calls [onBack] for Back while the guard holds.
  BackGuard(this.onBack);

  /// Closes the surface.
  final VoidCallback onBack;

  _BackRoute? _route;

  /// True when nothing opened above the surface, for example a dialog.
  bool get isTop => _route == null || !_route!.isActive || _route!.isCurrent;

  static PointerDownEvent? _press;

  /// True during the callbacks of a pointer down. [PressWatch] knows the press only after them.
  static bool _isAtPress = false;

  /// True when a press outside of the surface closes it. One press closes only the top surface: a second press closes the
  /// next one.
  bool takesPress(PointerDownEvent event) {
    if (!isTop || identical(_press, event)) return false;
    _press = event;
    _isAtPress = true;
    scheduleMicrotask(() => _isAtPress = false);
    return true;
  }

  /// Starts at the open of the surface.
  void hold(BuildContext context) {
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    if (navigator == null || _route != null) return;
    final route = _route = _BackRoute(this);
    PressWatch.hold();
    _whenFree(() {
      if (_route == route && navigator.mounted) unawaited(navigator.push(route));
    });
  }

  /// Ends at the close of the surface, and before an action that opens a different page.
  void release() {
    final route = _route;
    if (route == null) return;
    _route = null;
    _whenFree(() {
      if (route.isActive) route.navigator?.removeRoute(route);
      PressWatch.release();
    });
  }
}

/// A navigator does not change during a build. It also cancels each press at a change: a press outside of a popover would
/// then close the popover, and the pressed control would do nothing. Thus the change waits for the end of the press.
void _whenFree(VoidCallback work) =>
    BackGuard._isAtPress ? scheduleMicrotask(() => afterPress(work)) : _outsideBuild(() => afterPress(work));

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

class _BackRoute extends OverlayRoute<void> {
  _BackRoute(this.guard) : super(requestFocus: false);

  final BackGuard guard;

  @override
  Iterable<OverlayEntry> createOverlayEntries() => [OverlayEntry(builder: (context) => const SizedBox.shrink())];

  /// A new page covers the surface: it closes.
  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute is! PageRoute) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (guard._route == this) guard.onBack();
    });
  }

  @override
  bool didPop(void result) {
    final pops = super.didPop(result);
    if (guard._route == this) {
      guard._route = null;
      PressWatch.release();
      guard.onBack();
    }
    return pops;
  }
}
