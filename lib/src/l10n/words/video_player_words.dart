import 'common_words.dart';

/// The words of the video player.
mixin VideoPlayerWords on CommonWords {
  /// The name of the control that starts the video.
  String get videoPlayerPlay => 'Play video';

  /// The name of the control that stops the video at its position.
  String get videoPlayerPause => 'Pause video';

  /// The name of the control that starts the video again after its end.
  String get videoPlayerReplay => 'Replay';

  /// The name of the control that stops the sound.
  String get videoPlayerMute => 'Turn off sound';

  /// The name of the control that starts the sound again.
  String get videoPlayerUnmute => 'Turn on sound';

  /// The name of the control of the captions.
  String get videoPlayerCaptions => 'Captions';

  /// The control that shows the video in a small window above the other windows.
  String get videoPlayerFloat => 'Picture in picture';

  /// The control that shows the video on the full screen.
  String get videoPlayerFull => 'Full screen';

  /// The control that ends the full screen.
  String get videoPlayerExitFull => 'Exit full screen';

  /// The name of the timeline.
  String get videoPlayerSeek => 'Seek';

  /// The value of the timeline. The default gives "0:14 of 0:45".
  String videoPlayerSeekValue(String time, String length) => '$time of $length';

  /// The activity while the video loads.
  String get videoPlayerLoading => commonLoading;

  /// The problem of a video that cannot play.
  String get videoPlayerFailed => 'Cannot play this video';

  /// The action that loads the video again.
  String get videoPlayerRetry => commonRetry;
}
