import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A render object that moves its content up or down to a place that it knows, for example a sheet that goes to Full. The
/// on-screen keyboard never covers its content: the surface goes up or becomes smaller.
abstract interface class SurfaceOnItsWay {
  /// The distance that the surface goes up until it is at rest. It is negative when the surface goes down.
  double get wayUp;
}

/// All that covers the bottom edge of the screen: the safe area, the on-screen keyboard, and the bars of the app. Each part
/// counts one time: the keyboard covers the safe area and the tab bar. A bar directly above the keyboard is a part of the
/// keyboard, see `KeyboardSpace`.
///
/// One can be in a different one: the tab bar of the app, and the action bar of a page.
class BottomEdge extends StatelessWidget {
  /// Tells the height of the bars below [child].
  const BottomEdge({super.key, this.bars = 0, this.barsAboveKeyboard = 0, this.leaving = 0, required this.child});

  /// The height of the bars that the keyboard covers, for example a tab bar, with the bottom safe area.
  final double bars;

  /// The height of the bars of a page that stay above the keyboard, for example an action bar, with no safe area.
  final double barsAboveKeyboard;

  /// The part of the keyboard that goes away now, in a motion. A scroll at the same time does not count it.
  final double leaving;

  /// The content above the bars.
  final Widget child;

  /// The height that is covered at the bottom edge of the window.
  static double of(BuildContext context) => _sum(
    context.dependOnInheritedWidgetOfExactType<_BottomEdgeScope>(),
    MediaQuery.viewInsetsOf(context).bottom,
    MediaQuery.viewPaddingOf(context),
    MediaQuery.paddingOf(context),
  );

  /// The height that is covered now and free in a moment, see [leaving].
  static double leavingOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_BottomEdgeScope>()?.leaving ?? 0;

  // A bar of a different package can give its height only as padding, for example with `extendBody` of a `Scaffold`.
  static double _sum(_BottomEdgeScope? edge, double keyboard, EdgeInsets safe, EdgeInsets padding) =>
      math.max(keyboard, math.max(edge?.bars ?? 0, math.max(safe.bottom, padding.bottom))) +
      (edge?.barsAboveKeyboard ?? 0);

  /// The height at the bottom of [view] that the bars and the keyboard cover. It is not more than the height of [view].
  ///
  /// While a surface around [view] moves, for example a sheet, this is the height after the movement. Thus a scroll at the
  /// same time goes to its last place.
  static double coveredOf(BuildContext context, RenderBox view) {
    final edge = context.getInheritedWidgetOfExactType<_BottomEdgeScope>();
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom - (edge?.leaving ?? 0);
    final free = media.size.height - _sum(edge, keyboard, media.viewPadding, media.padding);
    final bottom = bottomOf(view);
    // A page of a swipe that stays alive out of view has no place.
    return bottom.isNaN ? 0 : (bottom - free).clamp(0, view.size.height);
  }

  /// The bottom edge of [view] in the window. While a surface around [view] moves, this is the place after the movement.
  static double bottomOf(RenderBox view) {
    var bottom = view.localToGlobal(Offset(0, view.size.height)).dy;
    for (RenderObject? part = view; part != null; part = part.parent) {
      if (part case final SurfaceOnItsWay surface) bottom -= surface.wayUp;
    }
    return bottom;
  }

  /// True in the content of a surface that ends above the keyboard, for example a sheet.
  static bool isInSurface(RenderBox view) {
    for (RenderObject? part = view; part != null; part = part.parent) {
      if (part is SurfaceOnItsWay) return true;
    }
    return false;
  }

  /// The same as [isInSurface] for a widget that has no render object yet: its build can ask for it.
  static bool isBuiltInSurface(BuildContext context) {
    var isIn = false;
    context.visitAncestorElements(
      (element) => !(isIn = element is RenderObjectElement && element.renderObject is SurfaceOnItsWay),
    );
    return isIn;
  }

  @override
  Widget build(BuildContext context) {
    final around = context.dependOnInheritedWidgetOfExactType<_BottomEdgeScope>();
    return _BottomEdgeScope(
      bars: math.max(bars, around?.bars ?? 0),
      barsAboveKeyboard: barsAboveKeyboard + (around?.barsAboveKeyboard ?? 0),
      leaving: math.max(leaving, around?.leaving ?? 0),
      child: child,
    );
  }
}

class _BottomEdgeScope extends InheritedWidget {
  const _BottomEdgeScope({
    required this.bars,
    required this.barsAboveKeyboard,
    required this.leaving,
    required super.child,
  });

  final double bars;
  final double barsAboveKeyboard;
  final double leaving;

  @override
  bool updateShouldNotify(_BottomEdgeScope oldWidget) =>
      bars != oldWidget.bars || barsAboveKeyboard != oldWidget.barsAboveKeyboard || leaving != oldWidget.leaving;
}
