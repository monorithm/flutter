import 'package:flutter/foundation.dart';

import '../../base/clock.dart';

/// A date with no time and no time zone, in the Gregorian calendar: the value of the date picker.
///
/// A `DateTime` is a moment. The same moment can be a different day in a different time zone, thus it cannot store a date of birth or
/// the day of a delivery.
///
/// ```dart
/// const start = MonoDate(2026, 10, 27);
/// print(start); // 2026-10-27
/// print(start.addDays(7)); // 2026-11-03
/// ```
@immutable
final class MonoDate implements Comparable<MonoDate> {
  /// Makes the date of a year, a month from 1 to 12, and a day of that month.
  const MonoDate(this.year, this.month, this.day)
    : assert(year >= 0 && year <= 9999, 'The year is from 0 to 9999'),
      assert(month >= 1 && month <= 12, 'The month is from 1 to 12'),
      assert(
        day >= 1 &&
            day <=
                (month == 2
                    ? (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28)
                    : month == 4 || month == 6 || month == 9 || month == 11
                    ? 30
                    : 31),
        'The month has no such day',
      );

  /// The day of [time] on its own clock. The hours, the minutes, and the time zone go away.
  MonoDate.of(DateTime time) : this(time.year, time.month, time.day);

  /// The current day on the clock of the device.
  factory MonoDate.today() => MonoDate.of(deviceNow());

  factory MonoDate._ofDays(int days) => MonoDate.of(DateTime.utc(1970, 1, 1 + days));

  /// The date of a text in ISO 8601, for example 2026-10-27. Null: the text is not a date, for example 2026-02-30. If the text
  /// also has a time, only its day counts.
  static MonoDate? tryParse(String text) {
    final match = _iso.firstMatch(text.trim());
    return match == null ? null : tryMake(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
  }

  /// The date of a year, a month, and a day. Null: there is no such date.
  static MonoDate? tryMake(int year, int month, int day) {
    if (year < 0 || year > 9999 || month < 1 || month > 12 || day < 1 || day > 31) return null;
    final time = DateTime.utc(year, month, day);
    return time.month == month ? MonoDate.of(time) : null;
  }

  static final RegExp _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?=$|[T ])');

  /// The first date that has a year of four digits.
  static const MonoDate first = MonoDate(0, 1, 1);

  /// The last date that has a year of four digits.
  static const MonoDate last = MonoDate(9999, 12, 31);

  /// The year.
  final int year;

  /// The month, from 1 to 12.
  final int month;

  /// The day of the month, from 1.
  final int day;

  /// The day of the week, from [DateTime.monday] to [DateTime.sunday].
  int get weekday => toDateTime().weekday;

  /// The start of this day in UTC, for a function that needs a `DateTime`.
  DateTime toDateTime() => DateTime.utc(year, month, day);

  int get _days => toDateTime().difference(_start).inDays;
  static final DateTime _start = DateTime.utc(1970);

  /// The date after a number of days, or before it for a negative number. The result stays between [first] and [last].
  MonoDate addDays(int days) => MonoDate._ofDays((_days + days).clamp(first._days, last._days));

  /// The number of days from this date to [other].
  int daysTo(MonoDate other) => other._days - _days;

  @override
  int compareTo(MonoDate other) =>
      year != other.year ? year - other.year : (month != other.month ? month - other.month : day - other.day);

  /// True when this date is before [other].
  bool operator <(MonoDate other) => compareTo(other) < 0;

  /// True when this date is before [other] or the same date.
  bool operator <=(MonoDate other) => compareTo(other) <= 0;

  /// True when this date is after [other].
  bool operator >(MonoDate other) => compareTo(other) > 0;

  /// True when this date is after [other] or the same date.
  bool operator >=(MonoDate other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) => other is MonoDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// The date in ISO 8601, for JSON.
  String toJson() => toString();

  /// The date in ISO 8601: 2026-10-27.
  @override
  String toString() => '${'$year'.padLeft(4, '0')}-${'$month'.padLeft(2, '0')}-${'$day'.padLeft(2, '0')}';
}

/// The days that the user can select.
@immutable
class DateLimits {
  /// Permits the days from [min] to [max] for which [isAvailable] is true.
  const DateLimits({this.min, this.max, this.isAvailable});

  /// The first permitted day.
  final MonoDate? min;

  /// The last permitted day.
  final MonoDate? max;

  /// Tells if a day between the limits is available.
  final bool Function(MonoDate date)? isAvailable;

  /// True for a day that the user can select.
  bool permits(MonoDate date) =>
      (min == null || date >= min!) && (max == null || date <= max!) && (isAvailable?.call(date) ?? true);

  /// Tells the developer that no day is permitted, because the first day is after the last day. [label] is the name of the field.
  void examine(String label) {
    assert(
      min == null || max == null || min! <= max!,
      'The field "$label" permits no day: its min, $min, is after its max, $max.',
    );
  }

  /// The nearest day between the first and the last permitted day.
  MonoDate clamp(MonoDate date) => switch ((min, max)) {
    (final min?, _) when date < min => min,
    (_, final max?) when date > max => max,
    _ => date,
  };
}

/// Remembers which limits permitted a date of the app. Thus the field knows that a limit moved past the date.
///
/// The app can have no limit for some time: while the user types the first day of a stay, its text gives no date.
class LimitMemory {
  MonoDate? _date;
  bool _hadMin = false;
  bool _hadMax = false;

  /// True when the first or the last permitted day moved past [date]. Call it for each change of the limits, from [old] to [now].
  ///
  /// The first limit of the app did not move, for example when the app gets its limits after its date.
  bool follow(MonoDate date, DateLimits old, DateLimits now) {
    if (date != _date) forget();
    _date = date;
    for (final DateLimits(:min, :max) in [old, now]) {
      _hadMin = _hadMin || (min != null && date >= min);
      _hadMax = _hadMax || (max != null && date <= max);
    }
    final DateLimits(:min, :max) = now;
    return (_hadMin && min != null && date < min) || (_hadMax && max != null && date > max);
  }

  /// Starts again, for a new date of the app.
  void forget() {
    _date = null;
    _hadMin = false;
    _hadMax = false;
  }
}
