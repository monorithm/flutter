import 'package:flutter/widgets.dart';

import '../app/mono_window.dart';

/// What an app shell tells the parts in it: the app bar, the toggle, and the page.
class ShellScope extends InheritedWidget {
  /// Gives the state of the shell to [child].
  const ShellScope({
    super.key,
    required this.layout,
    required this.isCollapsed,
    required this.onCollapsedChanged,
    required super.child,
  });

  /// The layout of the window.
  final MonoLayout layout;

  /// True when the rail takes the place of the sidebar, also in a wide window.
  final bool isCollapsed;

  /// Changes [isCollapsed].
  final ValueChanged<bool> onCollapsedChanged;

  /// The nearest shell, or null.
  static ShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope oldWidget) => layout != oldWidget.layout || isCollapsed != oldWidget.isCollapsed;
}

/// Tells a page about the app bar above it.
class PageBarScope extends InheritedWidget {
  /// Tells it to the page in [child].
  const PageBarScope({
    super.key,
    required this.hasPhoneBar,
    required this.hasTitle,
    this.pathEnd,
    this.hasDetailBar = false,
    required super.child,
  });

  /// True when the app bar of a phone is above the page.
  final bool hasPhoneBar;

  /// True when this bar has the main heading of the screen.
  final bool hasTitle;

  /// The last level of the breadcrumb in the bar of a wide window, or null. For the page with this title, the breadcrumb is the
  /// way back.
  final String? pathEnd;

  /// True when the shell of a phone shows a bar for a detail page.
  final bool hasDetailBar;

  /// The nearest scope, or null.
  static PageBarScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageBarScope>();

  @override
  bool updateShouldNotify(PageBarScope oldWidget) =>
      hasPhoneBar != oldWidget.hasPhoneBar ||
      hasTitle != oldWidget.hasTitle ||
      pathEnd != oldWidget.pathEnd ||
      hasDetailBar != oldWidget.hasDetailBar;
}

/// A part at the start of an app bar that shows only in some windows. Without it, the bar also shows no line after it.
abstract interface class WindowPart implements Widget {
  /// True when the part shows in the window of [context].
  bool showsIn(BuildContext context);
}

/// Tells the app bar of a page the margin of the content in a wide window, thus the title is in line with the content.
class BarMargin extends InheritedWidget {
  /// Gives [side] to the bar in [child].
  const BarMargin({super.key, required this.side, required super.child});

  /// The distance from the edge of the bar to the content, at each side. Null on a phone: the bar has its own margin.
  final double? side;

  /// The margin for the bar in [context], or null: the bar has its own.
  static double? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<BarMargin>()?.side;

  @override
  bool updateShouldNotify(BarMargin oldWidget) => side != oldWidget.side;
}

/// Tells the content of a page the margin next to it, thus a photo can go over the margin to the two edges of the page.
class PageMargin extends InheritedWidget {
  /// Gives the margin to the content in [child].
  const PageMargin({super.key, required this.side, required this.width, required super.child});

  /// The margin at each side, without the safe area of the device.
  final double side;

  /// The width of the content.
  final double width;

  /// The margin of the nearest page, or null.
  static PageMargin? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageMargin>();

  @override
  bool updateShouldNotify(PageMargin oldWidget) => side != oldWidget.side || width != oldWidget.width;
}
