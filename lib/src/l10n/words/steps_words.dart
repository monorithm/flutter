import 'common_words.dart';

/// The words of the steps.
mixin StepsWords on CommonWords {
  /// The state of a step before the current step.
  /// English: `Completed`.
  String get stepsCompleted => 'Completed';

  /// The state of the current step.
  /// English: `Current step`.
  String get stepsCurrent => 'Current step';

  /// The state of a step after the current step.
  /// English: `Not completed`.
  String get stepsUpcoming => 'Not completed';
}
