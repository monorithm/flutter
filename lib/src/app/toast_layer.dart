import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The layer of the toasts: above each page and each modal surface, and below the tooltips. `MonoApp` has one.
///
/// The part that shows the toasts puts itself here with [ToastLayerState.host]. The bars and the sheets reserve their space with
/// a [ToastSpace], thus a toast does not cover them.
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
  final Map<Object, ReadSheetPlace> _sheets = {};
  final ValueNotifier<EdgeInsetsDirectional> _space = ValueNotifier(EdgeInsetsDirectional.zero);
  WidgetBuilder? _host;

  /// The space at the edges of the window that the bars and the side sheets of the current screen use. The safe area and the
  /// on-screen keyboard are not in it.
  ValueNotifier<EdgeInsetsDirectional> get space => _space;

  /// The places of the bottom sheets of the current screen, as of the last layout. Nothing tells a change: the part that shows
  /// the toasts reads them after each frame, and never during a build.
  List<SheetPlace> get sheets => [for (final read in _sheets.values) ?read()];

  /// The part that fills the window and shows the toasts. The place with no toast must let a press go to the page.
  WidgetBuilder? get host => _host;
  set host(WidgetBuilder? value) {
    if (_host != value) setState(() => _host = value);
  }

  /// Reserves the space of [owner], or releases it with null. [sheet] gives the place of a bottom sheet.
  void reserve(Object owner, EdgeInsetsDirectional? space, {ReadSheetPlace? sheet}) {
    if (space == null || sheet == null) {
      _sheets.remove(owner);
    } else {
      _sheets[owner] = sheet;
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

/// The place of a bottom sheet in the window at its snap point. A drag and a motion do not change it.
@immutable
final class SheetPlace {
  /// Makes the place.
  const SheetPlace({required this.sheet, required this.footerTop, required this.keyboard, required this.isWhole});

  /// The full sheet.
  final Rect sheet;

  /// The top edge of the footer. With no footer, it is the bottom edge of the sheet, or the top edge of the keyboard.
  final double footerTop;

  /// The height of the on-screen keyboard in the same layout. The sheet and the toasts go up together with the keyboard.
  final double keyboard;

  /// True when all the content shows, for example in a dialog and in a short menu: the toasts go above the full sheet. False
  /// when the content scrolls: they go only above the footer.
  final bool isWhole;
}

/// Reads the place of a bottom sheet. The result is null while the sheet goes out.
typedef ReadSheetPlace = SheetPlace? Function();

/// The space that a bar or a sheet uses at an edge of the window. The toasts keep out of it.
///
/// The space counts only while [child] shows: not below a full page, and not in a hidden destination.
class ToastSpace extends StatefulWidget {
  /// Reserves the space while [child] shows.
  const ToastSpace({super.key, this.bottom = 0, this.end = 0, this.sheet, required this.child});

  /// The height of a bar at the bottom edge, without the safe area.
  final double bottom;

  /// The width of a side sheet at the end side.
  final double end;

  /// Reads the place of a bottom sheet. The toasts move out of it with their usual motion.
  final ReadSheetPlace? sheet;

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
    sheet: widget.sheet,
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
