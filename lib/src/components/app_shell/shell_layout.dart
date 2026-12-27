import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'shell_focus.dart';

/// Puts the bars of an app shell at the edges of the window, and the content between them.
class ShellLayout extends MultiChildLayoutDelegate {
  /// Makes the layout.
  ShellLayout({
    required this.direction,
    required this.isTyping,
    this.fills = false,
    this.space = EdgeInsets.zero,
    this.skip = Offset.zero,
  });

  /// The direction of the layout.
  final TextDirection direction;

  /// True while the keyboard of the device is open. It covers the tab bar, and the content goes to the bottom edge of the
  /// window. Thus each part of the content knows how much of it the keyboard covers.
  final bool isTyping;

  /// True: the content has the full window, also behind the bars, and it gets the height of the bars as a [BarSpace].
  final bool fills;

  /// The space for the bars that are not in this layout.
  final EdgeInsets space;

  /// The place of the link that goes to the content, from the start edge.
  final Offset skip;

  @override
  void performLayout(Size size) {
    final isLtr = direction == TextDirection.ltr;
    final across = BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: size.height);
    var top = space.top, bottom = space.bottom, side = 0.0;
    if (hasChild(ShellPart.header)) {
      top = layoutChild(ShellPart.header, across).height;
      positionChild(ShellPart.header, Offset.zero);
    }
    if (hasChild(ShellPart.tabBar)) {
      final height = layoutChild(ShellPart.tabBar, across).height;
      positionChild(ShellPart.tabBar, Offset(0, size.height - height));
      if (!isTyping) bottom = height;
    }
    if (hasChild(ShellPart.navigation)) {
      final height = math.max(0.0, size.height - top);
      side = layoutChild(
        ShellPart.navigation,
        BoxConstraints(maxWidth: size.width, minHeight: height, maxHeight: height),
      ).width;
      positionChild(ShellPart.navigation, Offset(isLtr ? 0 : size.width - side, top));
    }
    layoutChild(
      ShellPart.content,
      fills
          ? _BarConstraints(size, EdgeInsets.only(top: top, bottom: bottom))
          : BoxConstraints.tight(Size(math.max(0, size.width - side), math.max(0, size.height - top - bottom))),
    );
    positionChild(ShellPart.content, fills ? Offset.zero : Offset(isLtr ? side : 0, top));
    if (!hasChild(ShellPart.skip)) return;
    final link = layoutChild(
      ShellPart.skip,
      BoxConstraints.loose(Size(math.max(0, size.width - 2 * skip.dx), size.height)),
    );
    positionChild(ShellPart.skip, Offset(isLtr ? skip.dx : size.width - skip.dx - link.width, skip.dy));
  }

  @override
  bool shouldRelayout(ShellLayout oldDelegate) =>
      direction != oldDelegate.direction ||
      isTyping != oldDelegate.isTyping ||
      fills != oldDelegate.fills ||
      space != oldDelegate.space ||
      skip != oldDelegate.skip;
}

/// Brings the height of the bars from the layout to the content.
class _BarConstraints extends BoxConstraints {
  _BarConstraints(super.size, this.space) : super.tight();

  final EdgeInsets space;

  @override
  bool operator ==(Object other) => super == other && other is _BarConstraints && other.space == space;

  @override
  int get hashCode => Object.hash(super.hashCode, space);
}

/// The space that the bars of a phone take from the content behind them.
class BarSpace extends InheritedWidget {
  const BarSpace._({required this.space, required super.child});

  /// Reads the space from a [ShellLayout] directly around it, and gives it to [child].
  static Widget from({required Widget child}) => LayoutBuilder(
    builder: (context, constraints) =>
        BarSpace._(space: constraints is _BarConstraints ? constraints.space : EdgeInsets.zero, child: child),
  );

  /// The height of the bars at the top and at the bottom.
  final EdgeInsets space;

  /// The space of the nearest shell.
  static EdgeInsets of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BarSpace>()?.space ?? EdgeInsets.zero;

  @override
  bool updateShouldNotify(BarSpace oldWidget) => space != oldWidget.space;
}
