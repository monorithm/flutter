import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

/// The page has a fixed time, thus the pictures are always the same.
final DateTime _now = DateTime(2026, 11, 15, 10, 30);

final List<MonoNotificationGroup> _start = [
  MonoNotificationGroup(
    label: 'Today',
    items: [
      MonoNotification(
        id: 'n9',
        title: 'The payment did not go through',
        text: 'The bank refused the card. Use a different card.',
        time: DateTime(2026, 11, 15, 10, 24),
        unread: true,
        tone: MonoNotificationTone.danger,
        icon: const MonoIcon(MonoIcons.wallet),
      ),
      MonoNotification(
        id: 'n8',
        title: 'A person shared a list with you',
        text: 'You can edit the list.',
        time: DateTime(2026, 11, 15, 9, 50),
        unread: true,
        icon: const MonoIcon(MonoIcons.share),
      ),
      MonoNotification(
        id: 'n7',
        title: 'The storage is almost full',
        text: 'You use 14 GB of 15 GB.',
        time: DateTime(2026, 11, 15, 8, 12),
        unread: true,
        tone: MonoNotificationTone.warning,
        icon: const MonoIcon(MonoIcons.warning),
      ),
    ],
  ),
  MonoNotificationGroup(
    label: 'Earlier',
    items: [
      MonoNotification(
        id: 'n6',
        title: 'The report is ready',
        text: 'The file has 12 pages.',
        time: DateTime(2026, 11, 14, 16, 5),
        icon: const MonoIcon(MonoIcons.document),
      ),
      MonoNotification(
        id: 'n5',
        title:
            'New comment on the plan for the next quarter, on the page about the budget and the schedule of the '
            'team',
        text:
            'The first table shows the old numbers. Can you change them before the meeting on Monday, and send the '
            'new version to each person in the group?',
        time: DateTime(2026, 11, 12, 11, 30),
        icon: const MonoIcon(MonoIcons.comment),
      ),
      MonoNotification(
        id: 'n4',
        title: 'You signed in on a new device',
        time: DateTime(2026, 11, 2, 7, 45),
        icon: const MonoIcon(MonoIcons.lock),
      ),
      MonoNotification(
        id: 'n3',
        title: 'The list of the year is ready',
        time: DateTime(2025, 12, 28, 9),
        icon: const MonoIcon(MonoIcons.document),
      ),
    ],
  ),
];

/// The notification list.
final page = GalleryPage(title: 'Notification list', group: GalleryGroup.overlays, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  List<MonoNotificationGroup> _groups = _start;
  int _number = 10;

  MonoNotification _read(MonoNotification item) => MonoNotification(
    id: item.id,
    title: item.title,
    text: item.text,
    time: item.time,
    tone: item.tone,
    icon: item.icon,
  );

  void _change(MonoNotification Function(MonoNotification item) edit) => setState(
    () => _groups = [
      for (final group in _groups) MonoNotificationGroup(label: group.label, items: [...group.items.map(edit)]),
    ],
  );

  void _markRead(MonoNotification read) => _change((item) => item.id == read.id ? _read(item) : item);

  void _add(int number) => setState(() {
    final item = MonoNotification(
      id: 'n$number',
      title: 'New file: photo-$number.jpg',
      text: 'A person added it to a folder that you share.',
      time: _now.add(Duration(seconds: number)),
      unread: true,
      icon: const MonoIcon(MonoIcons.document),
    );
    _groups = [
      MonoNotificationGroup(label: 'Today', items: [item, ..._groups.first.items]),
      ..._groups.skip(1),
    ];
  });

  void _remove() => setState(() {
    final first = _groups.indexWhere((group) => group.items.isNotEmpty);
    _groups = [
      for (final (index, group) in _groups.indexed)
        index == first ? MonoNotificationGroup(label: group.label, items: [...group.items.skip(1)]) : group,
    ];
  });

  Widget _bell([int? count]) => MonoNotificationBell(
    groups: _groups,
    unreadCount: count,
    clock: () => _now,
    onOpen: _markRead,
    onMarkRead: _markRead,
    onMarkAllRead: () => _change(_read),
    onSeeAll: () {},
  );

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'A change of the list',
          children: [
            MonoButton(
              variant: MonoButtonVariant.outline,
              onPressed: () => _add(_number++),
              child: const Text('New notification'),
            ),
            MonoButton(
              variant: MonoButtonVariant.outline,
              onPressed: _remove,
              child: const Text('Remove notification'),
            ),
            MonoButton(
              variant: MonoButtonVariant.outline,
              onPressed: () => _add(_number - 1),
              child: const Text('Same event'),
            ),
            _bell(),
          ],
        ),
        GallerySection(
          title: 'On a page, 420 px high',
          children: [
            Container(
              height: 420,
              clipBehavior: Clip.antiAlias,
              foregroundDecoration: BoxDecoration(
                border: Border.all(color: mono.color.lineSubtle),
                borderRadius: BorderRadius.circular(mono.radius.lg),
              ),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(mono.radius.lg)),
              child: MonoNotificationList(
                groups: _groups,
                clock: () => _now,
                headingLevel: 3,
                onOpen: _markRead,
                onMarkRead: _markRead,
                onMarkAllRead: () => _change(_read),
              ),
            ),
          ],
        ),
        GallerySection(
          title: 'The counts',
          children: [
            Wrap(
              spacing: 12,
              children: [
                for (final count in [0, 1, 9, 12]) _bell(count),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'No notification, and the first list loads',
          children: [
            MonoNotificationList(
              title: 'Notifications of the team',
              groups: const [],
              headingLevel: 3,
              onOpen: (_) {},
              onMarkAllRead: () {},
            ),
            MonoNotificationList(
              title: 'Notifications of the project',
              groups: null,
              headingLevel: 3,
              onOpen: (_) {},
              onMarkAllRead: () {},
            ),
          ],
        ),
      ],
    );
  }
}
