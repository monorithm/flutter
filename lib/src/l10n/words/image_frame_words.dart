import 'common_words.dart';

/// The words of the image frame.
mixin ImageFrameWords on CommonWords {
  /// The state of an image that the system prepares after its upload.
  /// English: `Processing`.
  String get imageFrameProcessing => 'Processing';

  /// The problem of an image that cannot load.
  /// English: `Cannot show the image`.
  String get imageFrameFailed => 'Cannot show the image';

  /// The action that loads the image again.
  /// The same as [commonRetry].
  String get imageFrameRetry => commonRetry;
}
