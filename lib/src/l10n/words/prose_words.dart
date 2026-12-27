import 'common_words.dart';

/// The words of the prose. A screen reader has no role for a quote or for code, and on an iPhone and
/// a Mac it has no role for a list. Thus these words tell them.
mixin ProseWords on CommonWords {
  /// The word before an item with a bullet, where a screen reader has no role for a list.
  /// English: `Bullet`.
  String get proseBullet => 'Bullet';

  /// The name of a code block.
  /// English: `Code`.
  String get proseCode => 'Code';

  /// The name of a quote.
  /// English: `Quote`.
  String get proseQuote => 'Quote';
}
