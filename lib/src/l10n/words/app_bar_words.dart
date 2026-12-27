import 'common_words.dart';

/// The words of the app bar.
mixin AppBarWords on CommonWords {
  /// The name of Back, when the place is not known.
  String get appBarBack => commonBack;

  /// The name of Back: it tells where Back goes. The default gives "Back to Orders".
  String appBarBackTo(String place) => 'Back to $place';

  /// The name of the button that opens the list of the accounts.
  String appBarSwitch(String name) => 'Switch account, current account $name';
}
