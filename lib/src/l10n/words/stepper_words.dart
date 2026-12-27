import 'common_words.dart';

/// The words of the stepper.
mixin StepperWords on CommonWords {
  /// The name of the button that makes the number smaller. The default gives "Decrease Quantity".
  String stepperDecrease(String label) => 'Decrease $label';

  /// The name of the button that makes the number larger. The default gives "Increase Quantity".
  String stepperIncrease(String label) => 'Increase $label';
}
