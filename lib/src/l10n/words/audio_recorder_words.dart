import 'common_words.dart';

/// The words of the audio recorder.
mixin AudioRecorderWords on CommonWords {
  /// The name of the recorder.
  /// English: `Audio recorder`.
  String get audioRecorderLabel => 'Audio recorder';

  /// The name of the microphone.
  /// English: `Record audio`.
  String get audioRecorderRecord => 'Record audio';

  /// The activity while the device asks for the microphone.
  /// English: `Waiting for the microphone`.
  String get audioRecorderWaiting => 'Waiting for the microphone';

  /// The text of the dot while the microphone records.
  /// English: `Recording`.
  String get audioRecorderRecording => 'Recording';

  /// The text at the maximum length, or when the microphone went off.
  /// English: `Recording stopped`.
  String get audioRecorderStopped => 'Recording stopped';

  /// How to record. It shows after a short hold.
  /// English: `Hold to record. Release to send.`
  String get audioRecorderHint => 'Hold to record. Release to send.';

  /// How to record, after the user permitted the microphone.
  /// English: `You can use the microphone now. Hold to record.`
  String get audioRecorderHoldAgain => 'You can use the microphone now. Hold to record.';

  /// How to cancel, while the user holds.
  /// English: `Slide to cancel`.
  String get audioRecorderSlide => 'Slide to cancel';

  /// The text after the slide got to the point where a release cancels.
  /// English: `Release to cancel`.
  String get audioRecorderRelease => 'Release to cancel';

  /// The action that removes the recording.
  /// The same as [commonCancel].
  String get audioRecorderCancel => commonCancel;

  /// The action that ends and sends the recording.
  /// English: `Stop and send`.
  String get audioRecorderSend => 'Stop and send';

  /// The user refused the microphone.
  /// English: `The microphone is blocked. Allow it in the settings of the device, then try again.`
  String get audioRecorderDenied =>
      'The microphone is blocked. Allow it in the settings of the device, then try again.';

  /// The action that opens the settings of the device.
  /// The same as [commonOpenSettings].
  String get audioRecorderOpenSettings => commonOpenSettings;

  /// The device has no microphone.
  /// English: `There is no microphone. Connect a microphone, then try again.`
  String get audioRecorderNoMicrophone => 'There is no microphone. Connect a microphone, then try again.';

  /// The device cannot record.
  /// English: `This device cannot record audio. Use a different device.`
  String get audioRecorderNotSupported => 'This device cannot record audio. Use a different device.';

  /// The recording did not operate.
  /// English: `Cannot record the audio. Try again.`
  String get audioRecorderFailed => 'Cannot record the audio. Try again.';
}
