import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/destination.dart';
import '../../base/roving.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'tab_bar_item.dart';

/// The main navigation of a phone, at the bottom edge of the screen: three to five destinations.
///
/// Show it only on the primary screens, in a window less than 768 px wide. It adds the bottom safe area to its height. For
/// the views of one page, use `MonoTabs`.
///
/// ```dart
/// MonoTabBar(
///   label: 'Main',
///   currentIndex: index,
///   onSelected: (index) => setState(() => this.index = index),
///   destinations: const [
///     MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
///     MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
///     MonoDestination(label: 'Me', icon: MonoIcon(MonoIcons.user)),
///   ],
/// )
/// ```
class MonoTabBar extends StatelessWidget {
  /// Makes the bar.
  const MonoTabBar({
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

  /// The destinations. The bar shows those with [MonoDestination.inTabBar], three to five.
  final List<MonoDestination> destinations;

  /// The index of the current destination in [destinations].
  final int currentIndex;

  /// Called with the index of the destination that the user selects. The moment select comes first.
  final ValueChanged<int> onSelected;

  /// Called for a press on the current destination: show its first level again, at the top of its content. With no
  /// [onReselected], the bar calls [onSelected], thus the user can always go back from a detail screen.
  final ValueChanged<int>? onReselected;

  /// The largest count that shows. A larger count shows the maximum and a plus sign.
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final safe = MediaQuery.viewPaddingOf(context);
    final shown = [
      for (final (index, destination) in destinations.indexed)
        if (destination.inTabBar) index,
    ];
    assert(shown.length >= 3 && shown.length <= 5, 'A tab bar has three to five destinations, not ${shown.length}');
    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        // The line is in the height of the bar.
        decoration: BoxDecoration(
          color: mono.color.bg,
          border: Border(
            top: BorderSide(color: mono.color.lineSubtle, width: TabBarGeometry(mono).barLine),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(safe.left, 0, safe.right, safe.bottom), // ignore-rule: sides of the device
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: mono.size.tabBar),
            // Each destination has the full height of the bar, also when a label goes to a second line.
            child: IntrinsicHeight(
              child: RovingGroup(
                movesByKey: false,
                returnsToSelected: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (place, index) in shown.indexed)
                      Expanded(
                        key: ValueKey(destinations[index].label),
                        child: TabBarItem(
                          destination: destinations[index],
                          current: index == currentIndex,
                          position: place + 1,
                          count: shown.length,
                          maxCount: maxCount,
                          onPressed: () =>
                              index == currentIndex ? (onReselected ?? onSelected)(index) : onSelected(index),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
