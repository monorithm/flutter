import 'common_words.dart';

/// The words of the menu. The state of its trigger is [commonOpen] or [commonClosed].
mixin MenuWords on CommonWords {
  /// The name of the close button of the action sheet.
  String get menuClose => commonClose;
}
