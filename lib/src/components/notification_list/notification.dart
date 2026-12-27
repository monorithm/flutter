import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The color of the circle of the icon.
enum MonoNotificationTone {
  /// No signal.
  neutral,

  /// Something needs the attention of the user.
  warning,

  /// An error, or something that stopped.
  danger,
}

/// The notifications that the list shows.
enum MonoNotificationFilter {
  /// Each notification.
  all,

  /// Only the unread ones.
  unread,
}

/// One change that the user did not start, for example a new message or a shared file.
@immutable
final class MonoNotification {
  /// Makes a notification.
  const MonoNotification({
    required this.id,
    required this.title,
    this.text,
    required this.time,
    this.dayOnly = false,
    this.timeText,
    this.unread = false,
    this.icon,
    this.tone = MonoNotificationTone.neutral,
  });

  /// The id of the event. Two events with the same id show as one notification.
  final String id;

  /// What happened, for example "The payment did not go through". Tell the problem here, not only with [tone].
  final String title;

  /// The details, in a short text.
  final String? text;

  /// The time of the event. The list shows it as a recent time: "5 minutes ago", "Yesterday", or the date.
  final DateTime time;

  /// True: [time] is a day with no time. The list then shows no minutes and no hours.
  final bool dayOnly;

  /// The text of the time, for example "10:24". It replaces the recent time.
  final String? timeText;

  /// True: the user did not read it. The app changes it.
  final bool unread;

  /// The type of the notification, for example a wallet for a payment. The default is a bell. A screen reader does not read
  /// it.
  final Widget? icon;

  /// The color of the circle of the icon.
  final MonoNotificationTone tone;

  @override
  bool operator ==(Object other) =>
      other is MonoNotification &&
      other.id == id &&
      other.title == title &&
      other.text == text &&
      other.time == time &&
      other.dayOnly == dayOnly &&
      other.timeText == timeText &&
      other.unread == unread &&
      other.icon == icon &&
      other.tone == tone;

  @override
  int get hashCode => Object.hash(id, title, text, time, dayOnly, timeText, unread, icon, tone);
}

/// A group of notifications, for example Today or Earlier.
@immutable
final class MonoNotificationGroup {
  /// Makes a group.
  const MonoNotificationGroup({required this.label, required this.items});

  /// The name of the group. It is different for each group.
  final String label;

  /// The notifications, the newest first. A group with no notification does not show.
  final List<MonoNotification> items;

  @override
  bool operator ==(Object other) =>
      other is MonoNotificationGroup && other.label == label && listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(label, Object.hashAll(items));
}

/// The groups with one notification for each id. The first one stays.
List<MonoNotificationGroup> uniqueGroups(List<MonoNotificationGroup> groups) {
  final ids = <String>{};
  return [
    for (final group in groups)
      MonoNotificationGroup(
        label: group.label,
        items: [
          for (final item in group.items)
            if (ids.add(item.id)) item,
        ],
      ),
  ];
}

/// The number of the unread notifications.
int unreadIn(List<MonoNotificationGroup>? groups) => {
  for (final group in groups ?? const <MonoNotificationGroup>[])
    for (final item in group.items)
      if (item.unread) item.id,
}.length;

/// What the list knows after a change: the ids, and the time of the newest notification.
typedef KnownNotifications = ({Set<String> ids, DateTime? newest});

/// The unread notifications of [groups] that are new, and what is known after it.
///
/// The first list has no new notification. The ones that the app adds at the end are older ones, when they are not later than
/// the newest one.
({List<MonoNotification> arrivals, KnownNotifications known}) findArrivals(
  List<MonoNotificationGroup> groups,
  KnownNotifications? known,
) {
  final items = [for (final group in groups) ...group.items];
  DateTime? newest = known?.newest;
  for (final item in items) {
    if (newest == null || item.time.isAfter(newest)) newest = item.time;
  }
  final next = (ids: {...?known?.ids, for (final item in items) item.id}, newest: newest);
  if (known == null) return (arrivals: const [], known: next);
  final last = items.lastIndexWhere((item) => known.ids.contains(item.id));
  bool isOlder(MonoNotification item, int index) =>
      index > last && known.newest != null && !item.time.isAfter(known.newest!);
  return (
    arrivals: [
      for (final (index, item) in items.indexed)
        if (item.unread && !known.ids.contains(item.id) && !isOlder(item, index)) item,
    ],
    known: next,
  );
}
