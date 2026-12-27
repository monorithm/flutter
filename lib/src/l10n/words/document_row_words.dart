import 'common_words.dart';

/// The words of the document row. A name is the name of the file.
mixin DocumentRowWords on CommonWords {
  /// The name of the action that opens the document.
  /// English: `View $name`.
  String documentRowViewName(String name) => 'View $name';

  /// The name of the action that downloads the document.
  /// English: `Download $name`.
  String documentRowDownloadName(String name) => 'Download $name';

  /// The name of the action that stops the upload.
  /// English: `Cancel the upload of $name`.
  String documentRowCancelName(String name) => 'Cancel the upload of $name';

  /// The name of the action that uploads the document again.
  /// English: `Try again: $name`.
  String documentRowRetryName(String name) => 'Try again: $name';

  /// The name of the action that removes the document.
  /// The same as [commonRemoveName].
  String documentRowRemoveName(String name) => commonRemoveName(name);

  /// The text of the action that removes the document.
  /// The same as [commonRemove].
  String get documentRowRemove => commonRemove;

  /// The name of the bar.
  /// English: `Uploading $name`.
  String documentRowUploadingName(String name) => 'Uploading $name';

  /// The amount of the upload: the percentage, a middle dot, and "96 of 240 KB".
  /// English: `$percent \u00b7 $uploaded of $size`.
  String documentRowAmount(String percent, String uploaded, String size) => '$percent \u00b7 $uploaded of $size';

  /// The activity while the system examines the file.
  /// English: `Examining the file`.
  String get documentRowExamining => 'Examining the file';

  /// The state of a file that the user can open. A screen reader tells it after the examination.
  /// English: `Ready`.
  String get documentRowReady => 'Ready';

  /// The problem of a failed upload, when the app gives no error.
  /// English: `The upload did not complete.`
  String get documentRowFailed => 'The upload did not complete.';
}
