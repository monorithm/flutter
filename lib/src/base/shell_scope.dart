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
    required this.hasPhoneBar,
    required this.hasTitleInBar,
    required super.child,
  });

  /// The layout of the window.
  final MonoLayout layout;

  /// True when the rail takes the place of the sidebar, also in a wide window.
  final bool isCollapsed;

  /// Changes [isCollapsed].
  final ValueChanged<bool> onCollapsedChanged;

  /// True when the app bar of a phone is above the content.
  final bool hasPhoneBar;

  /// True when the app bar of a phone has the main heading of the screen.
  final bool hasTitleInBar;

  /// The nearest shell, or null.
  static ShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope oldWidget) =>
      layout != oldWidget.layout ||
      isCollapsed != oldWidget.isCollapsed ||
      hasPhoneBar != oldWidget.hasPhoneBar ||
      hasTitleInBar != oldWidget.hasTitleInBar;
}

/// A part at the start of an app bar that shows only in some windows. Without it, the bar also shows no line after it.
abstract interface class WindowPart implements Widget {
  /// True when the part shows in the window of [context].
  bool showsIn(BuildContext context);
}
