import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import 'notification.dart';

/// Tells the screen reader about the notifications that arrive, and emits the moment notify one time for them.
///
/// It works also while the list is closed. A page can have a bell and the full list: the first one tells an arrival.
class NotificationAnnouncer extends StatefulWidget {
  /// Watches [groups]. They are null while the app gets the first list.
  const NotificationAnnouncer({super.key, required this.groups, required this.child});

  /// The notifications with one for each id.
  final List<MonoNotificationGroup>? groups;

  /// The list or the bell.
  final Widget child;

  @override
  State<NotificationAnnouncer> createState() => _NotificationAnnouncerState();
}

class _NotificationAnnouncerState extends State<NotificationAnnouncer> {
  /// The ids that a list or a bell of the same app told.
  static final Expando<Set<String>> _toldIn = Expando();

  KnownNotifications? _known;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(NotificationAnnouncer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _read();
  }

  void _read() {
    final groups = widget.groups;
    if (groups == null) return;
    final found = findArrivals(groups, _known);
    _known = found.known;
    if (found.arrivals.isEmpty) return;
    // An app can change its state at a moment. Thus the moment comes after the build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tell(found.arrivals);
    });
  }

  void _tell(List<MonoNotification> arrivals) {
    final told = _toldIn[View.of(context)] ??= {};
    final fresh = [
      for (final item in arrivals)
        if (told.add(item.id)) item,
    ];
    if (fresh.isEmpty) return;
    emitMoment(context, MonoMoment.notify, source: 'notification-list');
    final words = MonoLocalizations.of(context);
    announce(
      context,
      fresh.length == 1
          ? words.notificationListArrived(fresh.single.title)
          : words.notificationListArrivedMany(MonoFormats.of(context).number(fresh.length), fresh.length),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
