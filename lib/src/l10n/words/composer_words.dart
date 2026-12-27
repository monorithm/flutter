import 'common_words.dart';

/// The words of the composer.
mixin ComposerWords on CommonWords {
  /// The name of the button. Tell what goes out, for example "Send the comment".
  String get composerSend => 'Send';

  /// The cause of the button that is not active, while the field has no text.
  /// English: `Write a text first`.
  String get composerEmpty => 'Write a text first';

  /// The activity while the text goes out.
  /// English: `Sending`.
  String get composerSending => 'Sending';

  /// What a screen reader tells after the text is out.
  /// English: `Sent`.
  String get composerSent => 'Sent';

  /// What happened and the next step, when the text does not go out.
  /// English: `Not sent. Try again.`
  String get composerFailed => 'Not sent. Try again.';

  /// The counter for a screen reader.
  /// The same as [commonCharacters].
  String composerCounter(String count, String limit) => commonCharacters(count, limit);

  /// What a screen reader tells when the text becomes longer than the limit.
  /// The same as [commonOverLimit].
  String composerOverLimit(String over, int amount) => commonOverLimit(over, amount);
}
