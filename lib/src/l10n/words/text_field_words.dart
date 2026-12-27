import 'common_words.dart';

/// The words of the text field and of the money field.
mixin TextFieldWords on CommonWords {
  /// The counter on the screen. The default gives "90 / 100".
  String textFieldCounter(String count, String limit) => '$count / $limit';

  /// The counter for a screen reader.
  /// The same as [commonCharacters].
  String textFieldCounterName(String count, String limit) => commonCharacters(count, limit);

  /// The error of a text that is not an amount. The sample is an amount in the format of the
  /// locale.
  /// English: `Type an amount, for example $sample.`
  String textFieldNotAmount(String sample) => 'Type an amount, for example $sample.';

  /// The button that shows the characters of a password.
  /// English: `Show the password`.
  String get textFieldShowPassword => 'Show the password';

  /// The button that hides the characters of a password.
  /// English: `Hide the password`.
  String get textFieldHidePassword => 'Hide the password';
}
