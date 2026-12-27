import 'common_words.dart';

/// The words of the badge.
mixin BadgeWords on CommonWords {
  /// The name of a count of new items. The default gives "12 new".
  String badgeNew(String count, int amount) => commonNew(count, amount);
}
