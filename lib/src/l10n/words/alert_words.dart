import 'common_words.dart';

/// The words of the alert.
mixin AlertWords on CommonWords {
  /// The name of the close button of a banner.
  String get alertDismiss => commonClose;

  /// The name of the area with the banners.
  String get alertStack => 'Messages';

  /// The action that shows the closed banners again.
  String get alertShowAgain => 'Show all messages again';
}
