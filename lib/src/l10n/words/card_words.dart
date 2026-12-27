import 'common_words.dart';

/// The words of the card.
mixin CardWords on CommonWords {
  /// The status of a card that loads.
  String get cardLoading => commonLoading;
}
