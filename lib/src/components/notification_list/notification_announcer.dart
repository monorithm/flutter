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
  /// The lists and the bells that show now.
  static final Set<_NotificationAnnouncerState> _all = {};

  /// The ids that one of them told while this one was there. They go away with this one, because a different user can get a
  /// notification with the same id.
  final Set<String> _told = {};

  KnownNotifications? _known;

  @override
  void initState() {
    super.initState();
    _all.add(this);
    _read();
  }

  @override
  void didUpdateWidget(NotificationAnnouncer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _read();
  }

  @override
  void dispose() {
    _all.remove(this);
    super.dispose();
  }

  void _read() {
    final groups = widget.groups;
    if (groups == null) {
      // The next list is a first list again, for example the one of a different user.
      _known = null;
      _told.clear();
      return;
    }
    final found = findArrivals(groups, _known);
    _known = found.known;
    if (found.arrivals.isEmpty) return;
    // An app can change its state at a moment. Thus the moment comes after the build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tell(found.arrivals);
    });
  }

  void _tell(List<MonoNotification> arrivals) {
    final view = View.of(context);
    final inWindow = [
      for (final one in _all)
        if (View.of(one.context) == view) one,
    ];
    final fresh = [
      for (final item in arrivals)
        if (!inWindow.any((one) => one._told.contains(item.id))) item,
    ];
    if (fresh.isEmpty) return;
    for (final one in inWindow) {
      one._told.addAll(fresh.map((item) => item.id));
    }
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
