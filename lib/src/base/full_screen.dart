import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'anchored_surface.dart';
import 'modal_surface.dart';

/// Opens a surface that fills the window, for a control on a phone, for example a list or a search.
///
/// - The surface fades in for 150 ms and out for 100 ms. It has no other motion.
/// - Back, Escape, and the controller close it. The surface has its own close button, because a phone can have no Back.
/// - The content is in the safe area on each side. The fill goes to the edges of the window.
/// - The focus goes into the surface, and back to the control that had it.
class ControlledScreen extends StatefulWidget {
  /// Opens a surface for [child].
  const ControlledScreen({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.builder,
    this.initialFocusNode,
    required this.child,
  });

  /// Opens and closes the surface. The surface also closes the controller.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name of the surface for a screen reader.
  final String label;

  /// Builds the content. It follows a change of the widget while the surface is open.
  final WidgetBuilder builder;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// The control.
  final Widget child;

  @override
  State<ControlledScreen> createState() => _ControlledScreenState();
}

class _ControlledScreenState extends State<ControlledScreen> {
  ModalSurfaceRoute<void>? _route;
  final ValueNotifier<int> _version = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    if (widget.controller.isOpen) _afterBuild(_changed);
  }

  @override
  void didUpdateWidget(ControlledScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _afterBuild(_changed);
    }
    if (_route != null) _afterBuild(() => _version.value++);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    final route = _route;
    _route = null;
    _afterBuild(() {
      if (route != null && route.isActive) route.navigator?.removeRoute(route);
      _version.dispose();
    }, always: true);
    super.dispose();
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
    if (route == null || !route.isActive) return;
    route.isCurrent ? route.navigator?.pop() : route.navigator?.removeRoute(route);
  }

  Future<void> _open() async {
    final mono = context.mono;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _route = modalSurfaceRoute<void>(
      context: context,
      navigator: navigator,
      source: widget.source,
      hasScrim: false,
      initialFocusNode: widget.initialFocusNode,
      motion: ModalMotion(
        enter: mono.duration.fast,
        exit: mono.duration.press,
        enterCurve: mono.easing.easeOut,
        exitCurve: mono.easing.easeIn,
      ),
      builder: (context, animation) => FadeTransition(
        opacity: animation,
        child: Builder(
          builder: (context) => ColoredBox(
            color: context.mono.color.bg,
            child: SafeArea(
              child: ValueListenableBuilder(
                valueListenable: _version,
                builder: (context, _, _) => Semantics(
                  container: true,
                  explicitChildNodes: true,
                  scopesRoute: true,
                  namesRoute: true,
                  role: SemanticsRole.dialog,
                  label: widget.label,
                  child: Builder(builder: widget.builder),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await navigator.push(route);
    if (_route != route) return;
    _route = null;
    if (mounted) widget.controller.close();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
