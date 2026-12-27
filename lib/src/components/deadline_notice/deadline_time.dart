import 'package:flutter/foundation.dart';

import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';

/// The state of a time limit.
enum MonoDeadlineNoticeTone {
  /// More than 2 days remain.
  neutral,

  /// 2 days or less remain.
  warning,

  /// The time ended.
  danger,
}

/// The time zone of a limit, when it is not the time zone of the user.
@immutable
final class MonoDeadlineNoticeZone {
  /// Makes a time zone from its short name and its difference to UTC at the end of the time.
  const MonoDeadlineNoticeZone(this.name, {required this.offset});

  /// The short name that the notice shows after the time, for example "GMT+9".
  final String name;

  /// The difference to UTC at the end of the time: 9 hours for Tokyo. A time zone can have two values in one year.
  final Duration offset;

  @override
  bool operator ==(Object other) => other is MonoDeadlineNoticeZone && other.name == name && other.offset == offset;

  @override
  int get hashCode => Object.hash(name, offset);
}

/// The state from the true time to the end. With 2 days and 1 hour, the text tells 2 days, and the state is neutral.
MonoDeadlineNoticeTone toneOf(Duration left) {
  if (left <= Duration.zero) return MonoDeadlineNoticeTone.danger;
  return left > const Duration(days: 2) ? MonoDeadlineNoticeTone.neutral : MonoDeadlineNoticeTone.warning;
}

/// The time that remains, in days, then in hours, then in minutes. It rounds down, thus it is never more than the true time.
String remainingText(Duration left, MonoLocalizations words, MonoFormats formats) {
  if (left <= Duration.zero) return words.deadlineNoticeEnded;
  if (left.inMinutes == 0) return words.deadlineNoticeLessThanOneMinute;
  if (left.inHours == 0) return words.deadlineNoticeMinutesLeft(formats.number(left.inMinutes), left.inMinutes);
  if (left.inDays == 0) return words.deadlineNoticeHoursLeft(formats.number(left.inHours), left.inHours);
  return words.deadlineNoticeDaysLeft(formats.number(left.inDays), left.inDays);
}

/// The time to the next change of the text: 1 ms after the next full minute before the end. At the full minute, the text is
/// still true. The end has no such delay.
Duration untilNextMinute(Duration left) {
  const minute = Duration(minutes: 1);
  if (left < minute) return left;
  final rest = left.inMicroseconds % minute.inMicroseconds;
  return Duration(microseconds: rest + 1000); // ignore-rule: a time of the clock, not a motion
}

/// The end date for the user. The year shows when it is not the year of [now], and the name of [zone] shows when its time is
/// not the time of the user.
///
/// A date in this year has [MonoFormats.dayMonth] in the place of [MonoFormats.date]. Thus [MonoFormats.dateTime] must
/// contain the text of [MonoFormats.date].
String deadlineText(
  DateTime deadline, {
  required DateTime now,
  required MonoFormats formats,
  required bool showTime,
  MonoDeadlineNoticeZone? zone,
}) {
  DateTime there(DateTime time) => zone == null ? time.toLocal() : time.toUtc().add(zone.offset);
  final end = there(deadline);
  final year = formats.date(end);
  final short = formats.dayMonth(end);
  final date = showTime ? formats.dateTime(end) : year;
  final text = end.year == there(now).year ? date.replaceFirst(year, short) : date;
  return zone == null || zone.offset == deadline.toLocal().timeZoneOffset ? text : '$text ${zone.name}';
}
