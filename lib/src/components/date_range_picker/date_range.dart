import 'package:flutter/foundation.dart';

import '../date_picker/mono_date.dart';

/// A first day and a last day. The two days are part of the range.
@immutable
final class MonoDateRange {
  /// Makes the range between two days. The earlier one is the first day.
  factory MonoDateRange(MonoDate one, MonoDate other) =>
      one <= other ? MonoDateRange._(one, other) : MonoDateRange._(other, one);

  const MonoDateRange._(this.start, this.end);

  /// The first day.
  final MonoDate start;

  /// The last day.
  final MonoDate end;

  /// The number of days. A range of one day gives 1.
  int get days => start.daysTo(end) + 1;

  /// True for a day of the range.
  bool contains(MonoDate date) => date >= start && date <= end;

  @override
  bool operator ==(Object other) => other is MonoDateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  /// The range in ISO 8601, for JSON.
  String toJson() => toString();

  /// The range in ISO 8601: 2026-10-01/2026-10-27.
  @override
  String toString() => '$start/$end';
}

/// A range that the user selects with one press.
@immutable
final class MonoDateRangePreset {
  /// Makes a preset.
  const MonoDateRangePreset({required this.id, required this.label, required this.range});

  /// A unique name, for example "last-7-days".
  final String id;

  /// The text of the preset.
  final String label;

  /// The range for the current day.
  final MonoDateRange Function(MonoDate today) range;
}

/// The days that the user selects in the calendar. The end is null until the second press.
@immutable
final class RangeDraft {
  /// Makes the draft.
  const RangeDraft([this.start, this.end]);

  /// The draft of a range.
  RangeDraft.of(MonoDateRange? range) : this(range?.start, range?.end);

  /// The first day.
  final MonoDate? start;

  /// The last day.
  final MonoDate? end;

  /// The days after a press on a day. The first press gives the first day, and the second press gives the last day. A second day
  /// before the first day changes places with it. The next press starts again.
  RangeDraft pick(MonoDate day) => switch (this) {
    RangeDraft(:final start?, end: null) => RangeDraft.of(MonoDateRange(start, day)),
    _ => RangeDraft(day),
  };

  /// The range. Only a first day gives a range of one day.
  MonoDateRange? get range => start == null ? null : MonoDateRange(start!, end ?? start!);
}

/// The permitted part of [range], or null when it has no permitted day.
MonoDateRange? limitRange(MonoDateRange range, DateLimits limits) {
  final DateLimits(:min, :max) = limits;
  if ((min != null && range.end < min) || (max != null && range.start > max)) return null;
  return MonoDateRange(limits.clamp(range.start), limits.clamp(range.end));
}
