import 'common_words.dart';

/// The words of the timeline.
mixin TimelineWords on CommonWords {
  /// The state of a step before the current step.
  String get timelineCompleted => 'Completed';

  /// The state of the current step.
  String get timelineCurrent => 'Current step';

  /// The state of a step after the current step.
  String get timelineUpcoming => 'Not completed';
}
