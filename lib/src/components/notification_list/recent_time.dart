import 'package:flutter/widgets.dart';

import '../../base/clock.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';

/// From this number of days, the text is the date.
const int _days = 7;

/// The time of an event as a short text that stands alone: "Now", "5 minutes ago", "3 hours ago" on the same day, "Yesterday",
/// "6 days ago", and from 7 days the date. The date has the year when it is not the current year.
///
/// - The day is the day of the user, in the time zone of the device.
/// - With [dayOnly], [time] is a day with no time. The text is then "Today", "Yesterday", "6 days ago", or the date.
/// - An event that is less than one hour later than [now] gives "Now", because two clocks can differ. A later event gives its
///   date.
/// - The words come from `MonoLocalizations`, and the digits and the date come from `MonoFormats`.
///
/// The text is correct at the time [now], which is the time of the device when it is null. `MonoNotificationList` makes its
/// texts again each minute.
String formatMonoRecentTime(
  BuildContext context,
  DateTime time, {
  bool dayOnly = false,
  DateTime? now,
  Locale? locale,
}) {
  final words = MonoLocalizations.of(context);
  final formats = MonoFormats.of(context, locale: locale);
  final current = (now ?? deviceNow()).toLocal();
  final event = dayOnly ? time : time.toLocal();
  final age = current.difference(event);
  const hour = Duration(hours: 1);
  if (!dayOnly && age > -hour) {
    if (age.inMinutes < 1) return words.notificationListNow;
    if (age < hour) return words.notificationListMinutesAgo(formats.number(age.inMinutes), age.inMinutes);
  }
  // A day of 23 or 25 hours is also one day.
  final days = _dayOf(current).difference(_dayOf(event)).inDays;
  if (dayOnly && days == 0) return words.notificationListToday;
  if (days == 0 && !age.isNegative) return words.notificationListHoursAgo(formats.number(age.inHours), age.inHours);
  if (days == 1) return words.notificationListYesterday;
  if (days > 1 && days < _days) return words.notificationListDaysAgo(formats.number(days), days);
  return event.year == current.year ? formats.dayMonth(event) : formats.date(event);
}

DateTime _dayOf(DateTime time) => DateTime.utc(time.year, time.month, time.day);
