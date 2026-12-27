import 'common_words.dart';

/// The words of the code entry.
mixin CodeEntryWords on CommonWords {
  /// The name of the group.
  /// English: `One-time code`.
  String get codeEntryLabel => 'One-time code';

  /// The name of a box. The default gives "Digit 2 of 6".
  String codeEntryDigit(String position, String count) => 'Digit $position of $count';
}
