import 'common_words.dart';

/// The words of the menu. Its trigger tells [commonOpensMenu], and its state is [commonOpen] or [commonClosed].
mixin MenuWords on CommonWords {
  /// The name of the close button of the action sheet.
  /// The same as [commonClose].
  String get menuClose => commonClose;
}
