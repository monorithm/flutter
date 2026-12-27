import 'package:flutter/widgets.dart';

import '../../l10n/localizations.dart';
import 'notification.dart';
import 'notification_announcer.dart';
import 'notification_content.dart';

export 'notification.dart' show MonoNotification, MonoNotificationFilter, MonoNotificationGroup, MonoNotificationTone;
export 'notification_bell.dart';
export 'recent_time.dart';

/// The full page of the notifications: what changed, for example a new message or a shared file.
///
/// - The list grows with its content. In a container with a height, the notifications scroll below the header and the filter.
///   When two notifications do not have space there, for example with large text, all parts scroll together.
/// - The app gives the groups, the newest notification first. A new one opens its room, and the ones that the user reads
///   keep their place when it comes above the visible part.
/// - A screen reader tells a notification that arrives, one time. The first list tells nothing.
/// - A press opens a notification, and the app marks it as read. With [onMarkRead], a swipe to the start side also does it,
///   and a screen reader has the same action.
/// - Give a notification only if the user has authorization for the page that it opens. On a lock screen, the push service of
///   the app shows no personal data.
///
/// The same list opens from a bell with `MonoNotificationBell`. A page can have the two.
///
/// ```dart
/// MonoNotificationList(
///   groups: [
///     MonoNotificationGroup(label: 'Today', items: today),
///     MonoNotificationGroup(label: 'Earlier', items: earlier),
///   ],
///   onOpen: (notification) => _open(notification.id),
///   onMarkRead: (notification) => _markRead(notification.id),
///   onMarkAllRead: _markAllRead,
/// )
/// ```
class MonoNotificationList extends StatelessWidget {
  /// Makes the list.
  const MonoNotificationList({
    super.key,
    required this.groups,
    required this.onOpen,
    this.onMarkRead,
    this.onMarkAllRead,
    this.unreadCount,
    this.onFilterChanged,
    this.title,
    this.headingLevel = 2,
    this.clock,
  }) : assert(headingLevel >= 1 && headingLevel <= 6, 'A heading has a level from 1 to 6.');

  /// The notifications in groups, the newest first. Give null while the app gets the first list, also after a different user
  /// signs in: the list then shows that it loads, and a screen reader tells nothing about the first list.
  final List<MonoNotificationGroup>? groups;

  /// Called at the press on a notification. The moment press comes first. Mark it as read, and open the related page.
  final ValueChanged<MonoNotification> onOpen;

  /// Marks one notification as read, for a swipe. Null: there is no swipe.
  final ValueChanged<MonoNotification>? onMarkRead;

  /// Marks each notification as read. Null: the action does not show.
  final VoidCallback? onMarkAllRead;

  /// The number of all unread notifications, if [groups] has only a part of them. The default is the number in [groups].
  final int? unreadCount;

  /// Called when the user changes the filter, for example to get more unread notifications from the server.
  final ValueChanged<MonoNotificationFilter>? onFilterChanged;

  /// The name of the list. The default is "Notifications" in the language of the app.
  final String? title;

  /// The level of the title in the page, from 1 to 6. The names of the groups have the next level, or also the level 6.
  final int headingLevel;

  /// Gives the current time, for example the time of your server. The list reads it at each full minute. Null reads the clock of
  /// the device. A test gives a time that does not change: `() => DateTime(2026, 10, 24, 12)`.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final unique = groups == null ? null : uniqueGroups(groups!);
    return NotificationAnnouncer(
      groups: unique,
      child: NotificationContent(
        title: title ?? MonoLocalizations.of(context).notificationListTitle,
        groups: unique,
        unread: unreadCount ?? unreadIn(unique),
        onOpen: onOpen,
        onMarkRead: onMarkRead,
        onMarkAllRead: onMarkAllRead,
        onFilterChanged: onFilterChanged,
        clock: clock,
        headingLevel: headingLevel,
      ),
    );
  }
}
