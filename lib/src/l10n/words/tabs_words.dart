import 'common_words.dart';

/// The words of the tabs. The position of a tab is [commonPosition].
mixin TabsWords on CommonWords {
  /// The name of a tab with a count. The label comes first, because a user of a voice says it. The
  /// default gives "Products 24".
  String tabsCount(String label, String count) => '$label $count';
}
