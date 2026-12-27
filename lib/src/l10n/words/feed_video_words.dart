import 'common_words.dart';

/// The words of the feed video.
mixin FeedVideoWords on CommonWords {
  /// The name of the picture as a control that starts the video.
  String get feedVideoPlay => 'Play video';

  /// The name of the picture as a control that stops the video at its position.
  String get feedVideoPause => 'Pause video';

  /// The name of the control that starts the sound.
  String get feedVideoSoundOn => 'Turn on sound';

  /// The name of the control that stops the sound.
  String get feedVideoSoundOff => 'Turn off sound';

  /// The label of a post that does not start because of the data saver.
  String get feedVideoSaver => 'Data saver';

  /// The name of the group of the actions.
  String get feedVideoActions => 'Actions';

  /// The name of the information of the post, when it scrolls.
  String get feedVideoInformation => 'Information';

  /// The activity while the video loads.
  String get feedVideoLoading => commonLoading;

  /// The problem of a video that cannot play.
  String get feedVideoFailed => 'Cannot play this video';

  /// The action that loads the video again.
  String get feedVideoRetry => commonRetry;
}
