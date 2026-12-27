import 'common_words.dart';

/// The words of the document row. A name is the name of the file.
mixin DocumentRowWords on CommonWords {
  /// The name of the action that opens the document.
  String documentRowViewName(String name) => 'View $name';

  /// The name of the action that downloads the document.
  String documentRowDownloadName(String name) => 'Download $name';

  /// The name of the action that stops the upload.
  String documentRowCancelName(String name) => 'Cancel the upload of $name';

  /// The name of the action that uploads the document again.
  String documentRowRetryName(String name) => 'Try again: $name';

  /// The name of the action that removes the document.
  String documentRowRemoveName(String name) => commonRemoveName(name);

  /// The text of the action that removes the document.
  String get documentRowRemove => commonRemove;

  /// The name of the bar.
  String documentRowUploadingName(String name) => 'Uploading $name';

  /// The amount of the upload: the percentage, a middle dot, and "96 of 240 KB".
  String documentRowAmount(String percent, String uploaded, String size) => '$percent \u00b7 $uploaded of $size';

  /// The activity while the system examines the file.
  String get documentRowExamining => 'Examining the file';

  /// The state of a file that the user can open. A screen reader tells it after the examination.
  String get documentRowReady => 'Ready';

  /// The problem of a failed upload, when the app gives no error.
  String get documentRowFailed => 'The upload did not complete.';
}
