import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import 'anchored_surface.dart';
import 'follow_opener.dart';
import 'modal_surface.dart';

/// Opens a surface over the full screen for [child], for example the search of a field on a phone. It fades in and out, and
/// it has the density for touch.
class ControlledScreen extends StatefulWidget {
  /// Opens the screen for [child].
  const ControlledScreen({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.builder,
    this.initialFocusNode,
    required this.child,
  });

  /// Opens and closes the screen. Back and Escape also close the controller.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name.
  final String label;

  /// Builds the content, with its fill and its safe areas. It builds again with this widget.
  final WidgetBuilder builder;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// The field.
  final Widget child;

  @override
  State<ControlledScreen> createState() => _ControlledScreenState();
}

class _ControlledScreenState extends State<ControlledScreen> {
  final _Content _content = _Content();
  Route<void>? _route;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ControlledScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    if (_route != null) _outsideBuild(_content.build);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    final route = _route;
    _route = null;
    if (route != null) {
      _outsideBuild(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (widget.controller.isOpen && _route == null) {
      unawaited(_open());
    } else if (!widget.controller.isOpen) {
      final route = _route;
      _route = null;
      if (route == null || !route.isActive) return;
      route.isCurrent ? route.navigator?.pop() : route.navigator?.removeRoute(route);
    }
  }

  Future<void> _open() async {
    final mono = context.mono;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _route = ModalSurfaceRoute<void>(
      opener: context,
      link: OpenerLink.of(context, to: navigator.context),
      source: widget.source,
      // The screen only fades, thus reduced motion changes nothing.
      motion: ModalMotion(
        enter: mono.duration.fast,
        exit: mono.duration.press,
        enterCurve: mono.easing.easeOut,
        exitCurve: mono.easing.easeIn,
      ),
      dismissible: true,
      label: MonoLocalizations.of(context).commonClose,
      initialFocusNode: widget.initialFocusNode,
      surfaceBuilder: (context, animation) => FadeTransition(
        opacity: animation,
        child: ColoredBox(
          color: context.mono.color.bg,
          child: SafeArea(
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: widget.label,
              child: ListenableBuilder(
                listenable: _content,
                // After the end of this widget, the content stays as it was until the route goes away.
                builder: (context, _) => mounted ? widget.builder(context) : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await navigator.push(route);
    if (!mounted) return;
    if (_route == route) {
      _route = null;
      widget.controller.close();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Content extends ChangeNotifier {
  void build() => notifyListeners();
}

/// A navigator and a route do not change during a build.
void _outsideBuild(VoidCallback work) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    scheduler.addPostFrameCallback((_) => work());
  } else {
    work();
  }
}
