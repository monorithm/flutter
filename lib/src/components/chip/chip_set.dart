import 'package:flutter/widgets.dart';

/// Tells the chips that they are in a set, and how many times the user cleared the set.
class ChipSet extends InheritedWidget {
  /// Gives [clears] to the chips in [child].
  const ChipSet({super.key, required this.clears, required super.child});

  /// The number of presses on the action that clears the set.
  final int clears;

  /// The nearest set, or null.
  static ChipSet? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ChipSet>();

  /// The place of the nearest set, to compare the sets of two chips.
  static Element? placeOf(BuildContext context) => context.getElementForInheritedWidgetOfExactType<ChipSet>();

  @override
  bool updateShouldNotify(ChipSet oldWidget) => clears != oldWidget.clears;
}
