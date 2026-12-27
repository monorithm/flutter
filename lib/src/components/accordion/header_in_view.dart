import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../base/bottom_edge.dart';

/// Keeps one header in the window while sections open and close.
///
/// The page scrolls in the same frame as the height changes, and only as much as is necessary: a header that moves up stops
/// at the top edge of the scroll view.
class HeaderInView {
  BuildContext? _header;

  /// The change of the height above the header since the last layout.
  double _shift = 0;

  /// The scroll views around the header, from the inner one. The values are from the last layout.
  List<_View>? _views;

  /// Starts to keep [header] in the window. Null stops it.
  void follow(BuildContext? header) {
    _header = header;
    _shift = 0;
    _views = null;
  }

  /// Call it before each layout of a motion, with the change of the height above the header.
  void move(double change) {
    if (_header == null) return;
    _shift += change;
    _scroll();
  }

  /// Brings the header into the window after this frame, for example when it gets the focus.
  void show(BuildContext header) {
    follow(header);
    _later();
  }

  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) {
    // The layout is new. Different content can also change its height in this frame, thus look one more time.
    _shift = 0;
    _views = null;
    _scroll();
    _views = null;
  });

  void _scroll() {
    final header = _header;
    if (header == null || !header.mounted) return _header = null;
    if (_views == null && SchedulerBinding.instance.schedulerPhase != SchedulerPhase.postFrameCallbacks) _later();
    // What the outer views see: the shift, less the scroll of the inner ones.
    var shift = _shift;
    for (final view in _views ??= _viewsAround(header)) {
      final position = view.position;
      final top = view.top + shift - (position.pixels - view.start);
      final low = top + view.height - view.free;
      final by = top < 0 ? top : math.max(0.0, math.min(low, top));
      final to = (position.pixels + by).clamp(position.minScrollExtent, position.maxScrollExtent);
      if ((to - position.pixels).abs() > 0.01) {
        // During a build, or while the user scrolls, the page moves with no sign to its listeners.
        final isBuild = SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks;
        isBuild || position.isScrollingNotifier.value ? position.correctBy(to - position.pixels) : position.jumpTo(to);
      }
      shift -= position.pixels - view.start;
    }
  }

  static List<_View> _viewsAround(BuildContext header) {
    final target = header.findRenderObject();
    final views = <_View>[];
    if (target is! RenderBox || !target.hasSize) return views;
    RenderObject inner = target;
    for (var view = Scrollable.maybeOf(header); view != null; view = Scrollable.maybeOf(view.context)) {
      final box = view.context.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(inner);
      if (box is! RenderBox || !box.hasSize || viewport == null) break;
      inner = box;
      if (view.axisDirection == AxisDirection.up) break;
      if (view.axisDirection != AxisDirection.down || !view.position.hasContentDimensions) continue;
      final position = view.position;
      final top = target.localToGlobal(Offset.zero, ancestor: box).dy;
      // A part that stays at the top of the scroll view, for example a bar, covers the header.
      final covered = math.max(0.0, top + position.pixels - viewport.getOffsetToReveal(target, 0).offset);
      views.add((
        position: position,
        start: position.pixels,
        top: top - covered,
        height: target.size.height,
        free: box.size.height - covered - BottomEdge.coveredOf(view.context, box),
      ));
    }
    return views;
  }
}

typedef _View = ({ScrollPosition position, double start, double top, double height, double free});

/// True when the user sees a part of the widget: in the window, and in each scroll view around it.
bool isSeen(BuildContext context) {
  final target = context.findRenderObject();
  if (target is! RenderBox || !target.hasSize) return false;
  Rect edges(RenderBox box) => MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  var seen = edges(target).intersect(Offset.zero & View.of(context).physicalSize / View.of(context).devicePixelRatio);
  for (var view = Scrollable.maybeOf(context); view != null; view = Scrollable.maybeOf(view.context)) {
    final box = view.context.findRenderObject();
    if (box is RenderBox && box.hasSize) seen = seen.intersect(edges(box));
  }
  return seen.width > 0 && seen.height > 0;
}
