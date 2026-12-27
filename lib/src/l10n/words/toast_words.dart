import 'common_words.dart';

/// The words of the toast.
mixin ToastWords on CommonWords {
  /// The name of the area with the toasts.
  String get toastRegion => 'Notifications';

  /// The name of the close button.
  String get toastDismiss => commonClose;

  /// What a screen reader tells about the action of a toast. The default gives "Undo is available".
  String toastActionAvailable(String action) => '$action is available';
}
