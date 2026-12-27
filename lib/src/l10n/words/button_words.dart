import 'common_words.dart';

/// The words of the button.
mixin ButtonWords on CommonWords {
  /// The activity of a loading button that has no text of its own for it.
  /// The same as [commonLoading].
  String get buttonLoading => commonLoading;
}
