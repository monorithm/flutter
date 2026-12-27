import 'common_words.dart';

/// The words of the deadline notice.
mixin DeadlineNoticeWords on CommonWords {
  /// The remaining time after the end.
  String get deadlineNoticeEnded => 'Ended';

  /// The title after the end. The default gives "The time ended on 26 Oct".
  String deadlineNoticeEndedTitle(String date) => 'The time ended on $date';

  /// The remaining time in days.
  String deadlineNoticeDaysLeft(String count, int amount) => amount == 1 ? '$count day left' : '$count days left';

  /// The remaining time in hours.
  String deadlineNoticeHoursLeft(String count, int amount) => amount == 1 ? '$count hour left' : '$count hours left';

  /// The remaining time in minutes.
  String deadlineNoticeMinutesLeft(String count, int amount) =>
      amount == 1 ? '$count minute left' : '$count minutes left';

  /// The remaining time of the last minute.
  String get deadlineNoticeLessThanOneMinute => 'Less than 1 minute left';
}
