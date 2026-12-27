import 'common_words.dart';

/// The words of the icon button. The state of an action with two states is [commonOn] or
/// [commonOff].
mixin IconButtonWords on CommonWords {
  /// The dot at the icon. It comes after the name of the button.
  String get iconButtonNewItems => commonNewItems;

  /// The activity of a loading icon button.
  String get iconButtonLoading => commonLoading;
}
