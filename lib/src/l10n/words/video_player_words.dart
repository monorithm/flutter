import 'common_words.dart';

/// The words of the video player.
mixin VideoPlayerWords on CommonWords {
  /// The name of the control that starts the video.
  /// English: `Play video`.
  String get videoPlayerPlay => 'Play video';

  /// The name of the control that stops the video at its position.
  /// English: `Pause video`.
  String get videoPlayerPause => 'Pause video';

  /// The name of the control that starts the video again after its end.
  /// English: `Replay`.
  String get videoPlayerReplay => 'Replay';

  /// The name of the control that stops the sound.
  /// English: `Turn off sound`.
  String get videoPlayerMute => 'Turn off sound';

  /// The name of the control that starts the sound again.
  /// English: `Turn on sound`.
  String get videoPlayerUnmute => 'Turn on sound';

  /// The name of the control of the captions.
  /// English: `Captions`.
  String get videoPlayerCaptions => 'Captions';

  /// The control that shows the video in a small window above the other windows.
  /// English: `Picture in picture`.
  String get videoPlayerFloat => 'Picture in picture';

  /// The control that shows the video on the full screen.
  /// English: `Full screen`.
  String get videoPlayerFull => 'Full screen';

  /// The control that ends the full screen.
  /// English: `Exit full screen`.
  String get videoPlayerExitFull => 'Exit full screen';

  /// The name of the timeline.
  /// English: `Seek`.
  String get videoPlayerSeek => 'Seek';

  /// The value of the timeline. The default gives "0:14 of 0:45".
  String videoPlayerSeekValue(String time, String length) => '$time of $length';

  /// The activity while the video loads.
  /// The same as [commonLoading].
  String get videoPlayerLoading => commonLoading;

  /// The problem of a video that cannot play.
  /// English: `Cannot play this video`.
  String get videoPlayerFailed => 'Cannot play this video';

  /// The action that loads the video again.
  /// The same as [commonRetry].
  String get videoPlayerRetry => commonRetry;
}
