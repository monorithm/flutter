import 'dart:async';

import 'package:flutter/gestures.dart';

import '../../base/playback_session.dart';
import '../../feedback/feedback_output.dart';
import 'recorder_device.dart';

final Stopwatch _watch = Stopwatch()..start();

/// The time of the recorder. In a widget test, it is the time that `tester.pump` moves.
Duration recorderClock() {
  final clock = GestureBinding.instance.samplingClock;
  // The clock of a device can go back. A stopwatch cannot.
  return clock.runtimeType == SamplingClock
      ? _watch.elapsed
      : Duration(microseconds: clock.now().microsecondsSinceEpoch);
}

/// What ends a recording.
enum RecorderGrip {
  /// A release of the microphone.
  hold,

  /// Cancel and Stop and send.
  controls,
}

/// The steps of a [RecorderTake].
///
/// | Step | What ends it | Next step |
/// | --- | --- | --- |
/// | [asking] | The microphone is on | [recording] |
/// | | The user leaves before the answer | [left] |
/// | [left] | The answer | [ended] |
/// | [recording] | The microphone goes off, but the user did not end the recording | [stopped] |
/// | [recording], [stopped] | The user sends | [sending] |
/// | [sending] | The library gives the recording | [ended] |
/// | Each step but [sending] | The user cancels | [ended] |
/// | Each step | A problem | [ended] |
///
/// A take never goes back to a step. Thus a late answer of the library has no effect.
enum TakeStep {
  /// The take waits for the library, and the library can wait for the answer of the user.
  asking,

  /// The user left before the answer. No recording starts, but the answer gives the next text.
  left,

  /// The microphone is on.
  recording,

  /// The microphone is off, and the recording waits for the user: at the maximum length, after a call, for a different recorder, or
  /// when the user does not see the row.
  stopped,

  /// The user sent the recording, and the library makes it. The row is at rest.
  sending,

  /// The app has the recording, or there is none.
  ended,
}

/// The row that shows a take.
abstract interface class TakeRow<T extends Object> {
  /// True when the user sees the row. The microphone stays on only then.
  bool get isShown;

  /// The microphone is on.
  void onTakeStart(RecorderTake<T> take);

  /// The microphone went off, and the recording waits for the user.
  void onTakeStop(RecorderTake<T> take);

  /// The microphone is free, and the take does not use it: the user left, or does not see the row.
  void onTakeUnused(RecorderTake<T> take);

  /// The library has the recording that the user sent.
  void onTakeSent(RecorderTake<T> take, MonoAudioRecorderRecording<T> recording);

  /// The take cannot start, or it failed.
  void onTakeProblem(RecorderTake<T> take, MonoAudioRecorderProblem problem);
}

/// One recording, from the press on the microphone to its end. [step] tells where it is.
///
/// A take that the user sent ends without the row: a new take can start in this time, and the recorder can go away.
class RecorderTake<T extends Object> implements DeviceUser {
  /// Makes a take with the microphone [device].
  RecorderTake({required this.device, required this.row, required this.grip});

  /// The time that the library has for the end of a recording. The user is not a part of this wait.
  static const Duration _patience = Duration(seconds: 30); // ignore-rule: a time of the program, not of the design

  /// The microphone of the app.
  final MonoAudioRecorderDevice<T> device;

  /// The row.
  final TakeRow<T> row;

  /// What ends the recording. It changes when the system takes the finger away.
  RecorderGrip grip;

  /// The time of the press.
  final Duration pressedAt = recorderClock();

  /// The step.
  TakeStep get step => _step;
  TakeStep _step = TakeStep.asking;

  Duration? _startedAt;
  Duration? _stoppedAt;

  /// The microphone went off. The library can tell it before the end of its start.
  bool _isOff = false;
  Duration? _maxLength;
  Timer? _limit;
  T? _content;

  /// True after the start of the microphone, also at the end. The app knows the take, and it must get an answer.
  bool get hasStarted => _startedAt != null;

  /// The length of the recording.
  Duration get length => _lengthAt(_stoppedAt ?? recorderClock());

  /// The time after the start, also when the microphone is off.
  Duration get age => _lengthAt(recorderClock());

  Duration _lengthAt(Duration time) => time - (_startedAt ?? time);

  /// The maximum length, or null. At this length, the microphone goes off.
  set maxLength(Duration? value) {
    _maxLength = value;
    _setLimit();
  }

  void _setLimit() {
    _limit?.cancel();
    final max = _maxLength;
    if (max != null && _step == TakeStep.recording) _limit = Timer(max - length, onStopped);
  }

  // What the user does.

  /// Asks for the microphone, after the end of the recording before this one.
  void ask() {
    // The microphone goes on immediately after the answer, thus the sound item stops before the question.
    PlaybackSession.stopCurrent();
    device.inTurn(_start);
  }

  /// The user leaves before the answer.
  void leave() {
    if (_step != TakeStep.asking) return;
    _step = TakeStep.left;
    _permitSounds();
  }

  /// The microphone goes off, and the recording waits for the user.
  void stop() {
    if (_step != TakeStep.recording) return;
    _markStop();
    device.inTurn(_stop);
  }

  /// The user sends the recording. It goes out when the library has it.
  void send() {
    stop();
    if (_step != TakeStep.stopped) return;
    _step = TakeStep.sending;
    if (_content case final content?) _give(content);
  }

  /// The microphone goes off, and the recording goes away.
  void cancel() {
    if (_step == TakeStep.ended) return;
    _end();
    device.inTurn(_clear);
  }

  // What the library tells.

  @override
  void onStopped() {
    _isOff = true;
    if (_step != TakeStep.recording) return;
    stop();
    row.onTakeStop(this);
  }

  @override
  void onFailed(MonoAudioRecorderProblem problem) {
    // A late message does not remove a recording that is there.
    if (_step == TakeStep.ended || _content != null) return;
    cancel();
    row.onTakeProblem(this, problem);
  }

  @override
  Future<void> giveWay() async {
    if (_step == TakeStep.recording) {
      _markStop();
      row.onTakeStop(this);
    }
    // The end of this take can be in a later turn. It would then end the recording of the other take.
    await _stop();
  }

  // The calls to the library. Each one runs in its turn, and it ends its turn only when the microphone is off or records for
  // this take. A cancel in a later turn could end the next recording.

  Future<void> _start() async {
    await device.user?.giveWay();
    // The end of the last recording can take some time. If the user left in this time, there is no question.
    if (_step != TakeStep.asking || !row.isShown) return _leaveUnused();
    device.user = this;
    // A sound of the app would be in the recording. The haptics stay: the finger must feel the place where a release cancels.
    FeedbackQuiet.instance.hold(this);
    try {
      await device.start();
    } on Object catch (error) {
      final problem = _problemOf(error);
      // With a known cause, the library did not start, and it has nothing to remove. With each other error, the microphone can
      // be on.
      if (problem != MonoAudioRecorderProblem.failed) device.user = null;
      final off = _clear();
      _fail(problem);
      return off;
    }
    if (_step == TakeStep.asking && row.isShown) return _record();
    final off = _clear();
    _leaveUnused();
    return off;
  }

  void _record() {
    // The user can start a sound item during the wait.
    PlaybackSession.stopCurrent();
    _startedAt = recorderClock();
    _step = TakeStep.recording;
    _setLimit();
    if (_isOff) stop();
    row.onTakeStart(this);
  }

  Future<void> _stop() async {
    if (_step == TakeStep.ended) return _clear();
    // A different take needed the microphone before this turn.
    if (_content != null) return;
    final T content;
    try {
      content = await device.stop().timeout(_patience);
    } on Object catch (error) {
      final off = _clear();
      _fail(_problemOf(error));
      return off;
    }
    // The user cancelled during the stop, or the library told a problem.
    if (_step == TakeStep.ended) return _clear();
    _permitSounds();
    _content = content;
    if (_step == TakeStep.sending) _give(content);
  }

  /// The microphone goes off, and the library removes the recording.
  Future<void> _clear() async {
    // The library did not start for this take, or it has a newer recording.
    if (!identical(device.user, this)) return;
    device.user = null;
    try {
      await device.cancel().timeout(_patience);
    } on Object {
      // The recording is over for the user. An error has no next step.
    }
  }

  // The changes of the step.

  void _markStop() {
    _step = TakeStep.stopped;
    _stoppedAt = recorderClock();
    _limit?.cancel();
  }

  void _give(T content) {
    final recording = MonoAudioRecorderRecording(content: content, duration: length);
    if (identical(device.user, this)) device.user = null;
    _end();
    row.onTakeSent(this, recording);
  }

  void _leaveUnused() {
    if (_step == TakeStep.ended) return;
    _end();
    row.onTakeUnused(this);
  }

  void _fail(MonoAudioRecorderProblem problem) {
    if (_step == TakeStep.ended) return;
    _end();
    row.onTakeProblem(this, problem);
  }

  void _end() {
    _step = TakeStep.ended;
    _limit?.cancel();
    _permitSounds();
  }

  void _permitSounds() => FeedbackQuiet.instance.release(this);

  static MonoAudioRecorderProblem _problemOf(Object error) =>
      error is MonoAudioRecorderException ? error.problem : MonoAudioRecorderProblem.failed;
}
