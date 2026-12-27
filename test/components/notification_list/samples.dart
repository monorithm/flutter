import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The time of the tests.
final DateTime now = DateTime(2026, 11, 15, 10, 30);

/// A notification with the number [n]. A larger number is a later one.
MonoNotification item(int n, {bool unread = false, String? title, String? text, MonoNotificationTone? tone}) =>
    MonoNotification(
      id: 'n$n',
      title: title ?? 'Notification $n',
      text: text,
      time: now.subtract(Duration(minutes: 100 - n)),
      unread: unread,
      tone: tone ?? MonoNotificationTone.neutral,
    );

/// The notifications of one group, or of two.
List<MonoNotificationGroup> groups(List<MonoNotification> today, [List<MonoNotification> earlier = const []]) => [
  MonoNotificationGroup(label: 'Today', items: today),
  MonoNotificationGroup(label: 'Earlier', items: earlier),
];

/// Three notifications with the three tones.
final List<MonoNotificationGroup> three = groups(
  [
    MonoNotification(
      id: 'pay',
      title: 'The payment did not go through',
      text: 'The bank refused the card.',
      time: DateTime(2026, 11, 15, 10, 24),
      unread: true,
      tone: MonoNotificationTone.danger,
      icon: const MonoIcon(MonoIcons.wallet),
    ),
    MonoNotification(
      id: 'share',
      title: 'A person shared a list with you',
      text: 'You can edit the list',
      time: DateTime(2026, 11, 15, 9, 50),
      unread: true,
    ),
  ],
  [
    MonoNotification(
      id: 'report',
      title: 'The report is ready',
      time: DateTime(2026, 11, 14, 16, 5),
      tone: MonoNotificationTone.warning,
    ),
  ],
);

/// An app that keeps the notifications. It marks one as read when the user opens it.
class Sample extends StatefulWidget {
  /// Shows a list on a page, or a bell.
  const Sample({
    super.key,
    required this.start,
    this.bell = false,
    this.height,
    this.swipe = true,
    this.markAll = true,
    this.unreadCount,
    this.onOpen,
    this.onSeeAll,
    this.onFilter,
    this.onOpenChanged,
    this.controller,
    this.title,
  });

  final List<MonoNotificationGroup>? start;
  final bool bell;
  final double? height;
  final bool swipe;
  final bool markAll;
  final int? unreadCount;
  final ValueChanged<MonoNotification>? onOpen;
  final VoidCallback? onSeeAll;
  final ValueChanged<MonoNotificationFilter>? onFilter;
  final ValueChanged<bool>? onOpenChanged;
  final MonoOverlayController? controller;
  final String? title;

  @override
  State<Sample> createState() => SampleState();
}

/// The state of the app.
class SampleState extends State<Sample> {
  /// The notifications.
  late List<MonoNotificationGroup>? list = widget.start;

  /// Shows other notifications.
  void set(List<MonoNotificationGroup>? next) => setState(() => list = next);

  /// Marks the notifications that [selects] accepts as read.
  void read(bool Function(MonoNotification item) selects) => set([
    for (final group in list!)
      MonoNotificationGroup(
        label: group.label,
        items: [
          for (final item in group.items)
            selects(item)
                ? MonoNotification(id: item.id, title: item.title, text: item.text, time: item.time, tone: item.tone)
                : item,
        ],
      ),
  ]);

  void _open(MonoNotification opened) {
    read((item) => item.id == opened.id);
    widget.onOpen?.call(opened);
  }

  @override
  Widget build(BuildContext context) {
    final mark = widget.swipe ? (MonoNotification marked) => read((item) => item.id == marked.id) : null;
    final markAll = widget.markAll ? () => read((_) => true) : null;
    if (widget.bell) {
      return MonoNotificationBell(
        groups: list,
        clock: () => now,
        onOpen: _open,
        onMarkRead: mark,
        onMarkAllRead: markAll,
        onSeeAll: widget.onSeeAll,
        onFilterChanged: widget.onFilter,
        onOpenChanged: widget.onOpenChanged,
        unreadCount: widget.unreadCount,
        controller: widget.controller,
        title: widget.title,
      );
    }
    return SizedBox(
      height: widget.height,
      child: MonoNotificationList(
        groups: list,
        clock: () => now,
        onOpen: _open,
        onMarkRead: mark,
        onMarkAllRead: markAll,
        onFilterChanged: widget.onFilter,
        unreadCount: widget.unreadCount,
        title: widget.title,
      ),
    );
  }
}
