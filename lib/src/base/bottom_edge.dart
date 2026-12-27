import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// All that covers the bottom edge of the screen: the safe area, the on-screen keyboard, and the bars of the app. Each part
/// counts one time: the keyboard covers the safe area and the tab bar.
///
/// One can be in a different one: the tab bar of the app, and the action bar of a page.
class BottomEdge extends StatelessWidget {
  /// Tells the height of the bars below [child].
  const BottomEdge({super.key, this.bars = 0, this.barsAboveKeyboard = 0, required this.child});

  /// The height of the bars that the keyboard covers, for example a tab bar, with the bottom safe area.
  final double bars;

  /// The height of the bars that stay above the keyboard, for example an action bar, with no safe area.
  final double barsAboveKeyboard;

  /// The content above the bars.
  final Widget child;

  /// The height that is covered at the bottom edge of the window.
  static double of(BuildContext context) => _sum(
    context.dependOnInheritedWidgetOfExactType<_BottomEdgeScope>(),
    MediaQuery.viewInsetsOf(context).bottom,
    MediaQuery.viewPaddingOf(context).bottom,
  );

  static double _sum(_BottomEdgeScope? edge, double keyboard, double safe) =>
      math.max(keyboard, math.max(edge?.bars ?? 0, safe)) + (edge?.barsAboveKeyboard ?? 0);

  /// The height at the bottom of [view] that the bars and the keyboard cover. It is not more than the height of [view].
  static double coveredOf(BuildContext context, RenderBox view) {
    final edge = context.getInheritedWidgetOfExactType<_BottomEdgeScope>();
    final media = MediaQuery.of(context);
    final free = media.size.height - _sum(edge, media.viewInsets.bottom, media.viewPadding.bottom);
    final bottom = view.localToGlobal(Offset(0, view.size.height)).dy;
    return (bottom - free).clamp(0, view.size.height);
  }

  @override
  Widget build(BuildContext context) {
    final around = context.dependOnInheritedWidgetOfExactType<_BottomEdgeScope>();
    return _BottomEdgeScope(
      bars: math.max(bars, around?.bars ?? 0),
      barsAboveKeyboard: barsAboveKeyboard + (around?.barsAboveKeyboard ?? 0),
      child: child,
    );
  }
}

class _BottomEdgeScope extends InheritedWidget {
  const _BottomEdgeScope({required this.bars, required this.barsAboveKeyboard, required super.child});

  final double bars;
  final double barsAboveKeyboard;

  @override
  bool updateShouldNotify(_BottomEdgeScope oldWidget) =>
      bars != oldWidget.bars || barsAboveKeyboard != oldWidget.barsAboveKeyboard;
}
