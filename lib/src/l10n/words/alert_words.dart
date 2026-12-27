import 'common_words.dart';

/// The words of the alert.
mixin AlertWords on CommonWords {
  /// The name of the close button of a banner.
  /// The same as [commonClose].
  String get alertDismiss => commonClose;

  /// The name of the area with the banners.
  /// English: `Messages`.
  String get alertStack => 'Messages';

  /// The action that shows the closed banners again.
  /// English: `Show all messages again`.
  String get alertShowAgain => 'Show all messages again';
}
