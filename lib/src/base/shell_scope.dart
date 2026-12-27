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
  const PageBarScope({super.key, required this.hasPhoneBar, required this.hasTitle, required super.child});

  /// True when the app bar of a phone is above the page.
  final bool hasPhoneBar;

  /// True when this bar has the main heading of the screen.
  final bool hasTitle;

  /// The nearest scope, or null.
  static PageBarScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PageBarScope>();

  @override
  bool updateShouldNotify(PageBarScope oldWidget) =>
      hasPhoneBar != oldWidget.hasPhoneBar || hasTitle != oldWidget.hasTitle;
}

/// A part at the start of an app bar that shows only in some windows. Without it, the bar also shows no line after it.
abstract interface class WindowPart implements Widget {
  /// True when the part shows in the window of [context].
  bool showsIn(BuildContext context);
}
