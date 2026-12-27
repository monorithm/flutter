import 'common_words.dart';

/// The words of the composer.
mixin ComposerWords on CommonWords {
  /// The name of the button. Tell what goes out, for example "Send the comment".
  String get composerSend => 'Send';

  /// The cause of the button that is not active, while the field has no text.
  String get composerEmpty => 'Write a text first';

  /// The activity while the text goes out.
  String get composerSending => 'Sending';

  /// What a screen reader tells after the text is out.
  String get composerSent => 'Sent';

  /// What happened and the next step, when the text does not go out.
  String get composerFailed => 'Not sent. Try again.';

  /// The counter for a screen reader.
  String composerCounter(String count, String limit) => commonCharacters(count, limit);

  /// What a screen reader tells when the text becomes longer than the limit.
  String composerOverLimit(String over, int amount) => commonOverLimit(over, amount);
}
