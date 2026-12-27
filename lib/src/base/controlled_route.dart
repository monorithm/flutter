import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../feedback/moments.dart';
import 'anchored_surface.dart';
import 'modal_surface.dart';

/// Makes the route of a surface. The content of the surface must listen to [changes]: the widget of the page changed.
typedef ControlledRouteMaker = ModalSurfaceRoute<void> Function(
  BuildContext context,
  NavigatorState navigator,
  Listenable changes,
);

/// Opens a modal surface while a controller is open.
///
/// The surface is a route above all pages. It closes with the controller and with this widget, and each other close, for
/// example Back, also closes the controller.
class ControlledRoute extends StatefulWidget {
  /// Opens [route] for [child].
  const ControlledRoute({super.key, required this.controller, required this.route, required this.child});

  /// Opens and closes the surface.
  final MonoOverlayController controller;

  /// Makes the route at each open.
  final ControlledRouteMaker route;

  /// The control or the page around it.
  final Widget child;

  @override
  State<ControlledRoute> createState() => _ControlledRouteState();
}

class _ControlledRouteState extends State<ControlledRoute> with AutomaticKeepAliveClientMixin {
  ModalSurfaceRoute<void>? _route;
  MonoMomentHandler? _moments;
  final ValueNotifier<int> _changes = ValueNotifier(0);

  /// The surface closes when its control goes away. A turn of the phone makes the page lower, and a lazy list then removes the
  /// rows at its end.
  @override
  bool get wantKeepAlive => _route != null;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    if (widget.controller.isOpen) _afterBuild(_changed);
  }

  @override
  void didUpdateWidget(ControlledRoute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _afterBuild(_changed);
    }
    if (_route != null) _afterBuild(() => _changes.value++);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    final route = _route;
    _route = null;
    _afterBuild(() {
      _remove(route);
      _changes.dispose();
    }, always: true);
    super.dispose();
  }

  /// Takes [route] away with no motion. The route gives the moment close only when it goes back.
  void _remove(ModalSurfaceRoute<void>? route) {
    if (route == null || !route.isActive) return;
    _moments?.call(MonoMomentEvent(MonoMoment.close, source: route.source));
    route.navigator?.removeRoute(route);
  }

  void _afterBuild(VoidCallback action, {bool always = false}) => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (mounted || always) action();
  });

  void _changed() {
    if (!mounted) return;
    // The app can open the controller during a build, and a navigator does not change then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) return _afterBuild(_changed);
    if (widget.controller.isOpen) {
      if (_route == null) unawaited(_open());
      return;
    }
    final route = _route;
    _route = null;
    // A dialog of the app can be above the surface.
    route != null && route.isCurrent ? route.navigator?.pop() : _remove(route);
  }

  Future<void> _open() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    _moments = momentsAt(context);
    final route = _route = widget.route(context, navigator, _changes);
    updateKeepAlive();
    // The focus is back at the control then.
    unawaited(route.completed.whenComplete(() => mounted ? updateKeepAlive() : null));
    await navigator.push(route);
    if (_route != route) return;
    _route = null;
    if (mounted) widget.controller.close();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
