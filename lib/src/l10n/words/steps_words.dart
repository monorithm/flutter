import 'common_words.dart';

/// The words of the steps.
mixin StepsWords on CommonWords {
  /// The state of a step before the current step.
  String get stepsCompleted => 'Completed';

  /// The state of the current step.
  String get stepsCurrent => 'Current step';

  /// The state of a step after the current step.
  String get stepsUpcoming => 'Not completed';
}
