import 'common_words.dart';

/// The words of the notification list and of its recent times.
mixin NotificationListWords on CommonWords {
  /// The name of the list.
  String get notificationListTitle => 'Notifications';

  /// The name of the bell with unread notifications. The default gives "Notifications, 12 unread".
  String notificationListBell(String title, String count, int amount) => '$title, $count unread';

  /// The action that marks each notification as read.
  String get notificationListMarkAllRead => 'Mark all as read';

  /// The action that marks one notification as read.
  String get notificationListMarkRead => 'Mark as read';

  /// The name of the filter.
  String get notificationListFilter => 'Show';

  /// The filter with each notification.
  String get notificationListAll => commonAll;

  /// The filter with the unread notifications, and the state of an unread notification.
  String get notificationListUnread => 'Unread';

  /// The filter with the number of the unread notifications. The default gives "Unread 3".
  String notificationListUnreadCount(String count) => 'Unread $count';

  /// The title when there is no notification.
  String get notificationListNoneTitle => 'No notifications';

  /// The text when there is no notification.
  String get notificationListNoneText => 'New notifications show here.';

  /// The title when the user read each notification. It is also the cause of the disabled action.
  String get notificationListReadTitle => 'You read all your notifications';

  /// The text when the user read each notification.
  String get notificationListReadText => 'New notifications show here.';

  /// The title when the unread notifications are not in the list.
  String get notificationListPartTitle => 'The unread notifications are not in this list';

  /// The text when the unread notifications are not in the list.
  String get notificationListPartText => 'This list shows only a part of your notifications.';

  /// The activity while the list loads.
  String get notificationListLoading => 'Loading notifications';

  /// The action that opens the full page.
  String get notificationListSeeAll => 'See all';

  /// The name of the close button of the full screen.
  String get notificationListClose => commonClose;

  /// What a screen reader tells when one notification arrives.
  String notificationListArrived(String title) => 'New notification: $title';

  /// What a screen reader tells when more than one notification arrives.
  String notificationListArrivedMany(String count, int amount) => '$count new notifications';

  /// A time less than one minute ago.
  String get notificationListNow => 'Now';

  /// A time less than one hour ago.
  String notificationListMinutesAgo(String count, int amount) =>
      amount == 1 ? '$count minute ago' : '$count minutes ago';

  /// A time on the same day.
  String notificationListHoursAgo(String count, int amount) => amount == 1 ? '$count hour ago' : '$count hours ago';

  /// A day with no time that is the current day.
  String get notificationListToday => 'Today';

  /// A time on the day before.
  String get notificationListYesterday => 'Yesterday';

  /// A time 2 to 6 days ago.
  String notificationListDaysAgo(String count, int amount) => amount == 1 ? '$count day ago' : '$count days ago';
}
