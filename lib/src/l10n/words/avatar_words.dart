import 'common_words.dart';

/// The words of the avatar.
mixin AvatarWords on CommonWords {
  /// The name of the avatar button.
  /// English: `Account`.
  String get avatarAccount => 'Account';

  /// The persons that a group does not show. The default gives "3 more".
  String avatarMore(String count, int amount) => '$count more';

  /// The persons that a group does not show, with their noun. The default gives "3 more followers".
  String avatarMoreOf(String count, int amount, String noun) => '$count more $noun';
}
