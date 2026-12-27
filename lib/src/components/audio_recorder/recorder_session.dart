import 'dart:async';

import 'package:flutter/foundation.dart';

import 'recorder_device.dart';
import 'recorder_take.dart';

export 'recorder_take.dart' show RecorderGrip, recorderClock;

/// What the row shows.
enum RecorderPhase {
  /// The row is at rest. The library can make a recording that the user sent.
  idle,

  /// The recorder waits for the microphone.
  asking,

  /// The microphone records, or the recording stopped and waits for the user.
  recording,
}

/// The text in the row at rest.
sealed class RecorderMessage {
  const RecorderMessage();
}

/// It tells how to record. It goes away after a time.
final class RecorderHint extends RecorderMessage {
  /// [again] is true after the question of the system for the microphone: the user can hold now.
  const RecorderHint({this.again = false});

  /// The user can use the microphone now.
  final bool again;
}

/// The problem and the next step. It stays until the next press.
final class RecorderFailure extends RecorderMessage {
  /// Tells [problem].
  const RecorderFailure(this.problem);

  /// The problem.
  final MonoAudioRecorderProblem problem;
}

/// The times of the session.
typedef RecorderTimes = ({Duration shortest, Duration hint});

/// What the session asks the widget, and what it tells the app.
abstract interface class RecorderListener<T extends Object> {
  /// True when the user sees the row.
  bool get isShown;

  /// The microphone records. One of the three next functions comes after it.
  void onStart();

  /// The recording goes out. It can come after the end of the session.
  void onSend(MonoAudioRecorderRecording<T> recording);

  /// The recording ended, and nothing goes out.
  void onCancel();

  /// It cannot start, or it failed. It can come after the end of the session.
  void onProblem(MonoAudioRecorderProblem problem);
}

/// The row: the take that it shows, and the text at rest. A take that the user sent is no longer a part of the row.
class RecorderSession<T extends Object> extends ChangeNotifier implements TakeRow<T> {
  /// Tells the changes to [listener].
  RecorderSession({required this.listener, required this.times});

  static const Duration _step = Duration(milliseconds: 200); // ignore-rule: the time between two reads of a clock

  /// The app.
  final RecorderListener<T> listener;

  /// The shortest recording, and the time of a hint.
  final RecorderTimes Function() times;

  MonoAudioRecorderDevice<T>? _device;
  RecorderTake<T>? _take;
  RecorderMessage? _message;
  Duration? _maxDuration;
  Duration? _pressedAt;
  Timer? _hint;
  Timer? _clock;
  bool _isDisposed = false;

  /// What the row shows.
  RecorderPhase get phase => switch (_take?.step) {
    TakeStep.asking => RecorderPhase.asking,
    TakeStep.recording || TakeStep.stopped => RecorderPhase.recording,
    TakeStep.left || TakeStep.sending || TakeStep.ended || null => RecorderPhase.idle,
  };

  /// True while a finger holds the microphone. A release ends the recording.
  bool get isHeld => phase != RecorderPhase.idle && _take!.grip == RecorderGrip.hold;

  /// True: the microphone went off, and the recording waits for the user.
  bool get isStopped => _take?.step == TakeStep.stopped;

  /// The text in the row at rest. A problem that comes during the next recording shows after it.
  RecorderMessage? get message => phase == RecorderPhase.idle ? _message : null;

  /// The length of the recording. It has its own listeners, because it changes some times in each second.
  ValueListenable<Duration> get length => _length;
  final ValueNotifier<Duration> _length = ValueNotifier(Duration.zero);

  /// The microphone of the app. A new one cancels the recording.
  set device(MonoAudioRecorderDevice<T> device) {
    if (identical(_device, device)) return;
    _device = device;
    if (_take == null) return;
    _drop();
    // The text after an early release waits for the answer. This answer does not come.
    _show(_message);
  }

  /// The maximum length, or null.
  set maxDuration(Duration? maxDuration) {
    if (_maxDuration == maxDuration) return;
    _maxDuration = maxDuration;
    _take?.maxLength = maxDuration;
  }

  // The user.

  /// A finger comes on the microphone.
  void hold() => _onMicrophone(RecorderGrip.hold);

  /// A press on the microphone with no hold.
  void press() {
    // The first press of a double press can put a different control at its place. The second press does nothing.
    final last = _pressedAt;
    if (last != null && recorderClock() - last < times().shortest) return;
    _pressedAt = recorderClock();
    _onMicrophone(RecorderGrip.controls);
  }

  /// It starts a recording. During the wait of the last press, it ends the wait.
  void _onMicrophone(RecorderGrip grip) {
    switch (phase) {
      case RecorderPhase.idle:
        // The last take can wait for its answer. The new one gets it.
        _take?.cancel();
        _message = null;
        _take = RecorderTake(device: _device!, row: this, grip: grip)
          ..maxLength = _maxDuration
          ..ask();
        _tell();
      case RecorderPhase.asking:
        _cancel();
      case RecorderPhase.recording:
    }
  }

  /// A press on Stop and send.
  void send() {
    if (phase != RecorderPhase.recording || _take!.age < times().shortest) return;
    _pressedAt = recorderClock();
    _send();
  }

  /// A press on Cancel, or Escape.
  void cancel() {
    _pressedAt = recorderClock();
    _cancel();
  }

  /// The finger left the microphone. [cancels] is true after a slide.
  void release({required bool cancels}) {
    if (!isHeld) return;
    if (phase == RecorderPhase.asking) return _leave(const RecorderHint());
    if (cancels) return _cancel();
    _take!.age < times().shortest ? _cancel(const RecorderHint()) : _send();
  }

  /// The system took the finger away. The recording is not lost: the user decides with the two controls.
  void interrupt() {
    if (phase == RecorderPhase.asking) return _leave();
    if (phase == RecorderPhase.idle) return;
    _take!.grip = RecorderGrip.controls;
    _tell();
  }

  /// The user does not see the row, thus the microphone goes off, or it does not go on. The recording is not lost.
  void hide() {
    _take?.stop();
    interrupt();
  }

  // The end of a take in the row.

  void _send() {
    final take = _take!;
    _rest();
    take.send();
  }

  void _cancel([RecorderMessage? message]) {
    final take = _take;
    if (take == null) return;
    take.cancel();
    _rest(message);
    // An app that got onStart always gets one answer.
    if (take.hasStarted) listener.onCancel();
  }

  /// The user leaves before the answer. The take stays, because its answer gives the next text. [message] shows until then.
  void _leave([RecorderMessage? message]) {
    _take!.leave();
    _show(message, waits: true);
  }

  /// The recorder goes away, or it has a different device. The app gets its answer after the change of the tree.
  void _drop() {
    final take = _take;
    _take = null;
    take?.cancel();
    if (take?.hasStarted ?? false) scheduleMicrotask(listener.onCancel);
  }

  void _rest([RecorderMessage? message]) {
    _take = null;
    _show(message);
  }

  void _show(RecorderMessage? message, {bool waits = false}) {
    // A problem stays until the next press. It can be the problem of the recording before this one.
    if (_message is! RecorderFailure || message is RecorderFailure) {
      _hint?.cancel();
      _message = message;
      if (message is RecorderHint && !waits) _hint = Timer(times().hint, () => _show(null));
    }
    _tell();
  }

  void _tell() {
    _length.value = _take?.length ?? Duration.zero;
    notifyListeners();
  }

  // The take.

  @override
  bool get isShown => listener.isShown;

  @override
  void onTakeStart(RecorderTake<T> take) {
    _clock?.cancel();
    _clock = Timer.periodic(_step, _onClock);
    _tell();
    listener.onStart();
  }

  void _onClock(Timer clock) {
    final take = _take;
    if (take == null || take.step != TakeStep.recording) return clock.cancel();
    // Many things can hide the row, for example a dialog, or a tab that the user swipes away. Not each one tells it.
    if (!isShown) return hide();
    _length.value = take.length;
  }

  @override
  void onTakeStop(RecorderTake<T> take) => _tell();

  @override
  void onTakeUnused(RecorderTake<T> take) {
    if (!identical(take, _take)) return;
    if (take.grip == RecorderGrip.controls) return _rest();
    // After a short time, there was no question, and the usual text is correct.
    _rest(RecorderHint(again: recorderClock() - take.pressedAt >= times().shortest));
  }

  @override
  void onTakeSent(RecorderTake<T> take, MonoAudioRecorderRecording<T> recording) => listener.onSend(recording);

  @override
  void onTakeProblem(RecorderTake<T> take, MonoAudioRecorderProblem problem) {
    if (identical(take, _take)) _take = null;
    if (!_isDisposed) _show(RecorderFailure(problem));
    listener.onProblem(problem);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _drop();
    _clock?.cancel();
    _hint?.cancel();
    _length.dispose();
    super.dispose();
  }
}
