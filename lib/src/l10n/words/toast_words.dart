import 'common_words.dart';

/// The words of the toast.
mixin ToastWords on CommonWords {
  /// The name of the area with the toasts.
  /// English: `Notifications`.
  String get toastRegion => 'Notifications';

  /// The name of the close button.
  /// The same as [commonClose].
  String get toastDismiss => commonClose;

  /// What a screen reader tells about the action of a toast. The default gives "Undo is available".
  String toastActionAvailable(String action) => '$action is available';
}
