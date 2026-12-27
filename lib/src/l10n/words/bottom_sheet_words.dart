import 'common_words.dart';

/// The words of the bottom sheet.
mixin BottomSheetWords on CommonWords {
  /// The name of the close button.
  /// The same as [commonClose].
  String get bottomSheetClose => commonClose;

  /// The name of the handle.
  /// English: `Resize the sheet`.
  String get bottomSheetResize => 'Resize the sheet';

  /// The action that moves the sheet up one snap point.
  /// English: `Expand`.
  String get bottomSheetExpand => 'Expand';

  /// The action that moves the sheet down one snap point.
  /// English: `Collapse`.
  String get bottomSheetCollapse => 'Collapse';
}
