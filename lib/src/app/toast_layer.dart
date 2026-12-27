import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The layer of the toasts: above each page and each modal surface, and below the tooltips. `MonoApp` has one.
///
/// The part that shows the toasts puts itself here with [ToastLayerState.host]. The bars and the side sheets reserve their
/// space with a [ToastSpace], thus a toast does not cover them.
class ToastLayer extends StatefulWidget {
  /// Adds the layer above [child].
  const ToastLayer({super.key, required this.child});

  /// The app.
  final Widget child;

  /// The layer of [context], or null.
  static ToastLayerState? maybeOf(BuildContext context) => context.findAncestorStateOfType<ToastLayerState>();

  @override
  State<ToastLayer> createState() => ToastLayerState();
}

/// The state of a [ToastLayer].
class ToastLayerState extends State<ToastLayer> {
  final Map<Object, EdgeInsetsDirectional> _spaces = {};
  final ValueNotifier<EdgeInsetsDirectional> _space = ValueNotifier(EdgeInsetsDirectional.zero);
  WidgetBuilder? _host;

  /// The space at the edges of the window that the bars and the side sheets of the current screen use. The safe area and the
  /// on-screen keyboard are not in it.
  ValueNotifier<EdgeInsetsDirectional> get space => _space;

  /// The part that fills the window and shows the toasts. The place with no toast must let a press go to the page.
  WidgetBuilder? get host => _host;
  set host(WidgetBuilder? value) {
    if (_host != value) setState(() => _host = value);
  }

  /// Reserves the space of [owner], or releases it with null.
  void reserve(Object owner, EdgeInsetsDirectional? space) {
    if (_spaces[owner] == space) return;
    if (space == null) {
      _spaces.remove(owner);
    } else {
      _spaces[owner] = space;
    }
    _outsideBuild(() {
      if (!mounted) return;
      _space.value = _spaces.values.fold(
        EdgeInsetsDirectional.zero,
        (all, one) => EdgeInsetsDirectional.fromSTEB(
          math.max(all.start, one.start),
          math.max(all.top, one.top),
          math.max(all.end, one.end),
          math.max(all.bottom, one.bottom),
        ),
      );
    });
  }

  @override
  void dispose() {
    _space.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    textDirection: TextDirection.ltr,
    children: [
      widget.child,
      if (_host case final host?) Builder(builder: host),
    ],
  );
}

/// The space that a bar or a side sheet uses at an edge of the window. The toasts keep out of it.
///
/// The space counts only while [child] shows: not below a full page, and not in a hidden destination.
class ToastSpace extends StatefulWidget {
  /// Reserves the space while [child] shows.
  const ToastSpace({super.key, this.bottom = 0, this.end = 0, required this.child});

  /// The height of a bar at the bottom edge, without the safe area.
  final double bottom;

  /// The width of a side sheet at the end side.
  final double end;

  /// The bar or the sheet.
  final Widget child;

  @override
  State<ToastSpace> createState() => _ToastSpaceState();
}

class _ToastSpaceState extends State<ToastSpace> {
  ToastLayerState? _layer;

  void _update() => _layer?.reserve(
    this,
    TickerMode.valuesOf(context).enabled && Visibility.of(context)
        ? EdgeInsetsDirectional.only(bottom: widget.bottom, end: widget.end)
        : null,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _layer = ToastLayer.maybeOf(context);
    _update();
  }

  @override
  void didUpdateWidget(ToastSpace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  @override
  void dispose() {
    _layer?.reserve(this, null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

void _outsideBuild(VoidCallback work) {
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.idle) {
    work();
  } else {
    scheduler.addPostFrameCallback((_) => work());
  }
}
