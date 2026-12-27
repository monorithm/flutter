import 'common_words.dart';

/// The words of the audio recorder.
mixin AudioRecorderWords on CommonWords {
  /// The name of the recorder.
  String get audioRecorderLabel => 'Audio recorder';

  /// The name of the microphone.
  String get audioRecorderRecord => 'Record audio';

  /// The activity while the device asks for the microphone.
  String get audioRecorderWaiting => 'Waiting for the microphone';

  /// The text of the dot while the microphone records.
  String get audioRecorderRecording => 'Recording';

  /// The text at the maximum length, or when the microphone went off.
  String get audioRecorderStopped => 'Recording stopped';

  /// How to record. It shows after a short hold.
  String get audioRecorderHint => 'Hold to record. Release to send.';

  /// How to record, after the user permitted the microphone.
  String get audioRecorderHoldAgain => 'You can use the microphone now. Hold to record.';

  /// How to cancel, while the user holds.
  String get audioRecorderSlide => 'Slide to cancel';

  /// The text after the slide got to the point where a release cancels.
  String get audioRecorderRelease => 'Release to cancel';

  /// The action that removes the recording.
  String get audioRecorderCancel => commonCancel;

  /// The action that ends and sends the recording.
  String get audioRecorderSend => 'Stop and send';

  /// The user refused the microphone.
  String get audioRecorderDenied =>
      'The microphone is blocked. Allow it in the settings of the device, then try again.';

  /// The action that opens the settings of the device.
  String get audioRecorderOpenSettings => commonOpenSettings;

  /// The device has no microphone.
  String get audioRecorderNoMicrophone => 'There is no microphone. Connect a microphone, then try again.';

  /// The device cannot record.
  String get audioRecorderNotSupported => 'This device cannot record audio. Use a different device.';

  /// The recording did not operate.
  String get audioRecorderFailed => 'Cannot record the audio. Try again.';
}
