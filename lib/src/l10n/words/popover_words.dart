import 'common_words.dart';

/// The words of the popover. Its trigger tells [commonOpensDialog], and its state is [commonOpen] or [commonClosed].
mixin PopoverWords on CommonWords {
  /// The name of the close button of the sheet.
  /// The same as [commonClose].
  String get popoverClose => commonClose;
}
