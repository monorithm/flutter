import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// All that covers the bottom edge of the screen: the safe area, the on-screen keyboard, and the bars of the app. Each part
/// counts one time: the keyboard covers the safe area and the tab bar.
class BottomEdge extends InheritedWidget {
  /// Tells the height of the bars below [child].
  const BottomEdge({super.key, this.bars = 0, this.barsAboveKeyboard = 0, required super.child});

  /// The height of the bars that the keyboard covers, for example a tab bar, with the bottom safe area.
  final double bars;

  /// The height of the bars that stay above the keyboard, for example an action bar.
  final double barsAboveKeyboard;

  /// The height that is covered at the bottom edge of the window.
  static double of(BuildContext context) {
    final edge = context.dependOnInheritedWidgetOfExactType<BottomEdge>();
    return _sum(edge, MediaQuery.viewInsetsOf(context).bottom, MediaQuery.viewPaddingOf(context).bottom);
  }

  static double _sum(BottomEdge? edge, double keyboard, double safe) =>
      math.max(keyboard, math.max(edge?.bars ?? 0, safe)) + (edge?.barsAboveKeyboard ?? 0);

  /// The height at the bottom of [view] that the bars and the keyboard cover.
  static double coveredOf(BuildContext context, RenderBox view) {
    final edge = context.getInheritedWidgetOfExactType<BottomEdge>();
    final media = MediaQuery.of(context);
    final free = media.size.height - _sum(edge, media.viewInsets.bottom, media.viewPadding.bottom);
    final bottom = view.localToGlobal(Offset(0, view.size.height)).dy;
    return math.max(0, bottom - free);
  }

  @override
  bool updateShouldNotify(BottomEdge oldWidget) =>
      bars != oldWidget.bars || barsAboveKeyboard != oldWidget.barsAboveKeyboard;
}
