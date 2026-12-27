import 'common_words.dart';

/// The words of the select. The state of its trigger is [commonOpen] or [commonClosed].
mixin SelectWords on CommonWords {
  /// The name of the close button of the sheet with the options.
  String get selectClose => commonClose;
}
