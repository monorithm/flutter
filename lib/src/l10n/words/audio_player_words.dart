import 'common_words.dart';

/// The words of the audio player.
mixin AudioPlayerWords on CommonWords {
  /// The name of the control that starts the audio.
  String get audioPlayerPlay => 'Play audio';

  /// The name of the control that stops the audio at its position.
  String get audioPlayerPause => 'Pause audio';

  /// The activity while the audio loads.
  String get audioPlayerLoading => commonLoading;

  /// The name of the control that loads the audio again.
  String get audioPlayerRetry => commonRetry;

  /// The problem and the next step.
  String get audioPlayerFailed => 'Cannot play the audio. Try again.';

  /// The name of the waveform as a control.
  String get audioPlayerSeek => 'Seek';

  /// The value of the waveform. The default gives "0:14 of 0:42".
  String audioPlayerSeekValue(String time, String length) => '$time of $length';

  /// The name of the speed control. The speed has its sign, for example "1.5x".
  String audioPlayerSpeed(String speed) => 'Playback speed $speed';
}
