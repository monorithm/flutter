import 'common_words.dart';

/// The words of the form.
mixin FormWords on CommonWords {
  /// The action that sends the form.
  /// English: `Save`.
  String get formSubmit => 'Save';

  /// The activity while the form goes out.
  /// English: `Saving`.
  String get formSubmitting => 'Saving';

  /// The title of the summary: the number of the fields to correct.
  /// English: `Correct $count field to continue` or `Correct $count fields to continue`.
  String formSummary(String count, int amount) =>
      amount == 1 ? 'Correct $count field to continue' : 'Correct $count fields to continue';

  /// The title of the summary when the send failed.
  /// English: `The form was not sent`.
  String get formNotSent => 'The form was not sent';

  /// The next step when the send failed.
  /// English: `Your data is still in the form. Try again.`
  String get formFailed => 'Your data is still in the form. Try again.';
}
