import 'common_words.dart';

/// The words of the prose. A screen reader has no role for a quote or for code, thus these words
/// tell them.
mixin ProseWords on CommonWords {
  /// The name of a code block.
  String get proseCode => 'Code';

  /// The name of a quote.
  String get proseQuote => 'Quote';
}
