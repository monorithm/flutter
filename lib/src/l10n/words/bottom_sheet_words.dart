import 'common_words.dart';

/// The words of the bottom sheet.
mixin BottomSheetWords on CommonWords {
  /// The name of the close button.
  String get bottomSheetClose => commonClose;

  /// The name of the handle.
  String get bottomSheetResize => 'Resize the sheet';

  /// The action that moves the sheet up one snap point.
  String get bottomSheetExpand => 'Expand';

  /// The action that moves the sheet down one snap point.
  String get bottomSheetCollapse => 'Collapse';
}
