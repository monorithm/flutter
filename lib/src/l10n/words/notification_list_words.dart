import 'common_words.dart';

/// The words of the notification list and of its recent times.
mixin NotificationListWords on CommonWords {
  /// The name of the list.
  /// English: `Notifications`.
  String get notificationListTitle => 'Notifications';

  /// The name of the bell with unread notifications. The default gives "Notifications, 12 unread".
  String notificationListBell(String title, String count, int amount) => '$title, $count unread';

  /// The action that marks each notification as read.
  /// English: `Mark all as read`.
  String get notificationListMarkAllRead => 'Mark all as read';

  /// The action that marks one notification as read.
  /// English: `Mark as read`.
  String get notificationListMarkRead => 'Mark as read';

  /// The name of the filter.
  /// English: `Show`.
  String get notificationListFilter => 'Show';

  /// The filter with each notification.
  /// The same as [commonAll].
  String get notificationListAll => commonAll;

  /// The filter with the unread notifications, and the state of an unread notification.
  /// English: `Unread`.
  String get notificationListUnread => 'Unread';

  /// The filter with the number of the unread notifications. The default gives "Unread 3".
  String notificationListUnreadCount(String count) => 'Unread $count';

  /// The title when there is no notification.
  /// English: `No notifications`.
  String get notificationListNoneTitle => 'No notifications';

  /// The text when there is no notification.
  /// English: `New notifications show here.`
  String get notificationListNoneText => 'New notifications show here.';

  /// The title when the user read each notification. It is also the cause of the disabled action.
  /// English: `You read all your notifications`.
  String get notificationListReadTitle => 'You read all your notifications';

  /// The text when the user read each notification.
  /// English: `New notifications show here.`
  String get notificationListReadText => 'New notifications show here.';

  /// The title when the unread notifications are not in the list.
  /// English: `The unread notifications are not in this list`.
  String get notificationListPartTitle => 'The unread notifications are not in this list';

  /// The text when the unread notifications are not in the list.
  /// English: `This list shows only a part of your notifications.`
  String get notificationListPartText => 'This list shows only a part of your notifications.';

  /// The activity while the list loads.
  /// English: `Loading notifications`.
  String get notificationListLoading => 'Loading notifications';

  /// The action that opens the full page.
  /// English: `See all`.
  String get notificationListSeeAll => 'See all';

  /// The name of the close button of the full screen.
  /// The same as [commonClose].
  String get notificationListClose => commonClose;

  /// What a screen reader tells when one notification arrives.
  /// English: `New notification: $title`.
  String notificationListArrived(String title) => 'New notification: $title';

  /// What a screen reader tells when more than one notification arrives.
  /// English: `$count new notifications`.
  String notificationListArrivedMany(String count, int amount) => '$count new notifications';

  /// A time less than one minute ago.
  /// English: `Now`.
  String get notificationListNow => 'Now';

  /// A time less than one hour ago.
  /// English: `$count minute ago` or `$count minutes ago`.
  String notificationListMinutesAgo(String count, int amount) =>
      amount == 1 ? '$count minute ago' : '$count minutes ago';

  /// A time on the same day.
  /// English: `$count hour ago` or `$count hours ago`.
  String notificationListHoursAgo(String count, int amount) => amount == 1 ? '$count hour ago' : '$count hours ago';

  /// A day with no time that is the current day.
  /// English: `Today`.
  String get notificationListToday => 'Today';

  /// A time on the day before.
  /// English: `Yesterday`.
  String get notificationListYesterday => 'Yesterday';

  /// A time 2 to 6 days ago.
  /// English: `$count day ago` or `$count days ago`.
  String notificationListDaysAgo(String count, int amount) => amount == 1 ? '$count day ago' : '$count days ago';
}
