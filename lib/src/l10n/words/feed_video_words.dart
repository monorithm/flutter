import 'common_words.dart';

/// The words of the feed video.
mixin FeedVideoWords on CommonWords {
  /// The name of the picture as a control that starts the video.
  /// English: `Play video`.
  String get feedVideoPlay => 'Play video';

  /// The name of the picture as a control that stops the video at its position.
  /// English: `Pause video`.
  String get feedVideoPause => 'Pause video';

  /// The name of the control that starts the sound.
  /// English: `Turn on sound`.
  String get feedVideoSoundOn => 'Turn on sound';

  /// The name of the control that stops the sound.
  /// English: `Turn off sound`.
  String get feedVideoSoundOff => 'Turn off sound';

  /// The label of a post that does not start because of the data saver.
  /// English: `Data saver`.
  String get feedVideoSaver => 'Data saver';

  /// The name of the group of the actions.
  /// English: `Actions`.
  String get feedVideoActions => 'Actions';

  /// The name of the information of the post, when it scrolls.
  /// English: `Information`.
  String get feedVideoInformation => 'Information';

  /// The activity while the video loads.
  /// The same as [commonLoading].
  String get feedVideoLoading => commonLoading;

  /// The problem of a video that cannot play.
  /// English: `Cannot play this video`.
  String get feedVideoFailed => 'Cannot play this video';

  /// The action that loads the video again.
  /// The same as [commonRetry].
  String get feedVideoRetry => commonRetry;
}
