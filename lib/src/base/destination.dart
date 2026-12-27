import 'package:flutter/widgets.dart';

/// One place of the main navigation: a tab bar, a navigation rail, and a sidebar have the same destinations.
@immutable
class MonoDestination {
  /// Makes a destination.
  const MonoDestination({
    required this.label,
    required this.icon,
    this.count,
    this.hasDot = false,
    this.dotLabel,
    this.isPrimary = false,
    this.inTabBar = true,
    this.enabled = true,
    this.disabledReason,
  });

  /// The name.
  final String label;

  /// The icon, for example `MonoIcon(MonoIcons.home)`.
  final Widget icon;

  /// The number of new items. Null or 0 shows no count.
  final int? count;

  /// True shows a dot in the place of a count.
  final bool hasDot;

  /// The meaning of the dot or of the count for a screen reader, for example "new messages".
  final String? dotLabel;

  /// True for the one main action in the bar, for example Create.
  final bool isPrimary;

  /// False: the tab bar does not show the destination, because it has space for five at most. The navigation rail and the
  /// sidebar show it.
  final bool inTabBar;

  /// False disables the destination. It stays in the focus order.
  final bool enabled;

  /// The cause of the disabled state.
  final String? disabledReason;
}
