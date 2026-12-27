import 'package:flutter/widgets.dart';

/// Tells the control that opens a menu or a popover if the surface is open.
///
/// The `Pressable` in it keeps its hover look while the surface is open, tells its state to a screen reader, and emits no
/// moment `press`: the surface emits `open`.
class TriggerScope extends InheritedWidget {
  /// Goes around the control.
  const TriggerScope({super.key, required this.isOpen, this.onKey, required super.child});

  /// True while the surface is open.
  final bool isOpen;

  /// Gets each key of the control before the control. `press` does what a press does.
  final KeyEventResult Function(KeyEvent event, VoidCallback press)? onKey;

  /// The scope of the control at [context], or null.
  static TriggerScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TriggerScope>();

  @override
  bool updateShouldNotify(TriggerScope oldWidget) => isOpen != oldWidget.isOpen || onKey != oldWidget.onKey;
}
