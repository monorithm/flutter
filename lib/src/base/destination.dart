import 'package:flutter/widgets.dart';

/// One place of the main navigation: a tab bar, a navigation rail, and a sidebar have the same destinations.
@immutable
class MonoDestination {
  /// Makes a destination.
  const MonoDestination({
    String? id,
    required this.label,
    required this.icon,
    this.count,
    this.hasDot = false,
    this.badgeLabel,
    this.isPrimary = false,
    this.inTabBar = true,
    this.enabled = true,
    this.disabledReason,
  }) : id = id ?? label;

  /// The identity, by default the [label]: a destination that gets a different label keeps its focus and its content when its
  /// [id] stays the same.
  final String id;

  /// The name.
  final String label;

  /// The icon, for example `MonoIcon(MonoIcons.home)`.
  final Widget icon;

  /// The number of new items. Null or 0 shows no count.
  final int? count;

  /// True shows a dot in the place of a count.
  final bool hasDot;

  /// The text of the count or of the dot for a screen reader, for example "3 new messages". The default gives "3 new" for a
  /// count, and "New items" for a dot.
  final String? badgeLabel;

  /// True for the one main action in the bar, for example Create.
  final bool isPrimary;

  /// False: the tab bar does not show the destination, because it has space for five at most. The navigation rail and the
  /// sidebar show it.
  final bool inTabBar;

  /// False disables the destination. It stays in the focus order.
  final bool enabled;

  /// The cause of the disabled state, for a screen reader. Also show it on the screen near the navigation.
  final String? disabledReason;
}

/// A group of destinations in a sidebar.
@immutable
class MonoDestinationGroup {
  /// Makes a group.
  const MonoDestinationGroup({this.label, required this.destinations});

  /// The name of the group, in one word, for example "Sell". Only the sidebar shows it.
  final String? label;

  /// The destinations, from the top.
  final List<MonoDestination> destinations;
}
