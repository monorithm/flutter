import 'package:flutter/widgets.dart';

import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/navigation_bar.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'navigation_rail_item.dart';

/// The main navigation of a window of 768 to 1023 px: the icon of each destination above its label, at the start side of the
/// content.
///
/// It has the destinations of the tab bar in the same sequence, and it can have more. An app shell shows it at the correct
/// width.
///
/// ```dart
/// MonoNavigationRail(
///   label: 'Main',
///   currentIndex: index,
///   onSelected: (index) => setState(() => this.index = index),
///   destinations: const [
///     MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
///     MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.plus), isPrimary: true),
///     MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box), count: 12),
///   ],
/// )
/// ```
class MonoNavigationRail extends StatelessWidget {
  /// Makes the rail. Give it a height, for example the one of the window.
  const MonoNavigationRail({
    super.key,
    required this.label,
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
    this.onReselected,
    this.maxCount = 99,
  });

  /// The name of the navigation for a screen reader, for example Main.
  final String label;

  /// The destinations, from the top. Each destination has a different [MonoDestination.id].
  final List<MonoDestination> destinations;

  /// The index of the current destination in [destinations].
  final int currentIndex;

  /// Called with the index of the destination that the user selects. The moment select comes first.
  final ValueChanged<int> onSelected;

  /// Called for a press on the current destination: show its first level again. With no [onReselected], the rail calls
  /// [onSelected], thus the user can always go back from a detail screen.
  final ValueChanged<int>? onReselected;

  /// The largest count that shows. A larger count shows the maximum and a plus sign.
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    assert(hasDifferentIds('MonoNavigationRail', destinations));
    final mono = context.mono;
    final geometry = NavigationRailGeometry(mono);
    return NavigationSide(
      label: label,
      width: mono.size.rail,
      line: geometry.line,
      padding: EdgeInsets.symmetric(vertical: geometry.paddingBlock),
      showsScrollbar: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.gap,
        children: [
          for (final (index, destination) in destinations.indexed)
            NavigationRailItem(
              key: ValueKey(destination.id),
              destination: destination,
              current: index == currentIndex,
              maxCount: maxCount,
              onPressed: () => index == currentIndex ? (onReselected ?? onSelected)(index) : onSelected(index),
            ),
        ],
      ),
    );
  }
}
