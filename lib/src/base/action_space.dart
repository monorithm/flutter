import 'package:flutter/widgets.dart';

/// Gives the buttons in a part of the screen a minimum height, for example the actions of a column.
///
/// The parent gives the full width with its constraints. It cannot give the height in this way, because a button keeps its look
/// in the center of a target that is higher.
class ActionSpace extends InheritedWidget {
  /// Sets the minimum height of the buttons in [child]. Null gives each button its own height again.
  const ActionSpace({super.key, required this.minHeight, required super.child});

  /// The minimum height, or null.
  final double? minHeight;

  /// The minimum height at [context]. It is 0 when no parent sets it.
  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ActionSpace>()?.minHeight ?? 0;

  @override
  bool updateShouldNotify(ActionSpace oldWidget) => minHeight != oldWidget.minHeight;
}
