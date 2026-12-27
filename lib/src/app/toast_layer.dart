import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The layer of the toasts: above each page and each modal surface, and below the tooltips. `MonoApp` has one.
///
/// The part that shows the toasts puts itself here with [ToastLayerState.host]. The bars, the sheets, and the controls of the app
/// at the bottom edge reserve their space with a [ToastSpace], thus a toast does not cover them.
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
  final Map<Object, ReadBottomPart> _parts = {};
  final ValueNotifier<EdgeInsetsDirectional> _space = ValueNotifier(EdgeInsetsDirectional.zero);
  WidgetBuilder? _host;

  /// The space at the edges of the window that the bars and the side sheets of the current screen use. The safe area and the
  /// on-screen keyboard are not in it.
  ValueNotifier<EdgeInsetsDirectional> get space => _space;

  /// The sheets and the controls at the bottom edge of the current screen, as of the last layout. Nothing tells a change: the
  /// part that shows the toasts reads them after each frame, and never during a build.
  List<BottomPart> get parts => [for (final read in _parts.values) ?read()];

  /// The part that fills the window and shows the toasts. The place with no toast must let a press go to the page.
  WidgetBuilder? get host => _host;
  set host(WidgetBuilder? value) {
    if (_host != value) setState(() => _host = value);
  }

  /// Reserves the space of [owner], or releases it with null. [part] gives the place of a sheet or a control.
  void reserve(Object owner, EdgeInsetsDirectional? space, {ReadBottomPart? part}) {
    if (space == null || part == null) {
      _parts.remove(owner);
    } else {
      _parts[owner] = part;
    }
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

/// A sheet, or a control of the app, at the bottom edge of the window. The toasts go above it with their usual motion.
@immutable
final class BottomPart {
  /// Makes the part. With no [footerTop], no toast covers it.
  BottomPart(this.place, {double? footerTop}) : footerTop = footerTop ?? place.top;

  /// The place in the window. With too little space above it, the toasts are at the top of the window, in front of this place.
  final Rect place;

  /// The top edge of the part that no toast covers, for example the footer of a sheet.
  final double footerTop;
}

/// Reads the place of a part at the bottom edge. The result is null while the part goes out.
typedef ReadBottomPart = BottomPart? Function();

/// The space that a bar, a sheet, or a control uses at an edge of the window. The toasts keep out of it.
///
/// The space counts only while [child] shows: not below a full page, and not in a hidden destination.
class ToastSpace extends StatefulWidget {
  /// Reserves the space while [child] shows.
  const ToastSpace({super.key, this.bottom = 0, this.end = 0, this.part, required this.child});

  /// The height of a bar at the bottom edge, without the safe area.
  final double bottom;

  /// The width of a side sheet at the end side.
  final double end;

  /// Reads the place of a sheet or a control with a height that only the layout knows.
  final ReadBottomPart? part;

  /// The bar, the sheet, or the control.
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
    part: widget.part,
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
