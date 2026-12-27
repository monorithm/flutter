import 'common_words.dart';

/// The words of the timeline.
mixin TimelineWords on CommonWords {
  /// The state of a step before the current step.
  /// English: `Completed`.
  String get timelineCompleted => 'Completed';

  /// The state of the current step.
  /// English: `Current step`.
  String get timelineCurrent => 'Current step';

  /// The state of a step after the current step.
  /// English: `Not completed`.
  String get timelineUpcoming => 'Not completed';
}
