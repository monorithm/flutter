import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../base/playback_session.dart';
import '../../feedback/feedback_output.dart';
import 'recorder_device.dart';

/// The clock of the recorder. A test gives its own.
@visibleForTesting
Duration Function() recorderClock = _realTime;

final Stopwatch _watch = Stopwatch()..start();
Duration _realTime() => _watch.elapsed;

/// The steps of a recording.
enum RecorderPhase {
  /// There is no recording.
  idle,

  /// The recorder waits for the microphone.
  asking,

  /// The microphone records, or the recording stopped and waits for the user.
  recording,
}

/// What ends the recording.
enum RecorderGrip {
  /// A release of the microphone.
  hold,

  /// Cancel and Stop and send.
  controls,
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

/// What the session tells the app.
abstract interface class RecorderListener<T extends Object> {
  /// The microphone records.
  void onStart();

  /// The recording goes out.
  void onSend(MonoAudioRecorderRecording<T> recording);

  /// The recording ended, and nothing goes out.
  void onCancel();

  /// It cannot start, or it failed.
  void onProblem(MonoAudioRecorderProblem problem);
}

/// One press on the microphone, from its start to its end.
class _Take<T extends Object> {
  Duration? startedAt;
  Duration? endedAt;

  /// The recording after the microphone went off.
  Future<T>? content;
  bool isSending = false;

  /// The microphone went off by itself.
  bool isHalted = false;

  /// The app has the recording.
  bool isTaken = false;
  Timer? limit;
}

/// The question for the microphone, the recording, and its end. A late answer of a press that ended has no effect.
class RecorderSession<T extends Object> extends ChangeNotifier {
  /// Tells the changes to [listener].
  RecorderSession({required this.listener, required this.times});

  /// The app.
  final RecorderListener<T> listener;

  /// The shortest recording, and the time of a hint.
  RecorderTimes Function() times;

  /// The maximum length, or null.
  Duration? maxDuration;

  MonoAudioRecorderDevice<T>? _device;
  _Take<T>? _take;
  Timer? _hint;
  bool _isDisposed = false;

  /// The device does one thing at a time.
  Future<void> _last = Future.value();

  /// The step.
  RecorderPhase get phase => switch (_take) {
    null => RecorderPhase.idle,
    _Take(startedAt: null) => RecorderPhase.asking,
    _ => RecorderPhase.recording,
  };

  /// What ends the recording.
  RecorderGrip get grip => _grip;
  RecorderGrip _grip = RecorderGrip.controls;

  /// The text in the row at rest.
  RecorderMessage? get message => _message;
  RecorderMessage? _message;

  /// True: the microphone went off, and the recording waits for the user.
  bool get isStopped => _take?.isHalted ?? false;

  /// The length of the recording.
  Duration get length {
    final start = _take?.startedAt;
    return start == null ? Duration.zero : (_take!.endedAt ?? recorderClock()) - start;
  }

  /// The microphone of the app. A new one cancels the recording.
  set device(MonoAudioRecorderDevice<T> device) {
    final old = _device;
    if (identical(old, device)) return;
    if (old != null) {
      _end();
      listenToDevice(old, null);
    }
    _device = device;
    listenToDevice(device, (problem) => problem == null ? halt() : _onFailure(problem));
  }

  void _show([RecorderMessage? message]) {
    _hint?.cancel();
    _message = message;
    if (message is RecorderHint) _hint = Timer(times().hint, _show);
    if (!_isDisposed) notifyListeners();
  }

  /// Runs [action] after the last one. An error of a cancel is not for the user.
  Future<R> _run<R>(Future<R> Function() action) {
    final next = _last.then((_) => action());
    _last = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  /// Ends the take. The microphone goes off, and the recording goes away.
  void _end() {
    final take = _take;
    _take = null;
    _permitSounds();
    take?.limit?.cancel();
    if (take == null || take.isTaken) return;
    // Before the answer of the user, the start itself cancels.
    if (take.startedAt != null) unawaited(_run(_device!.cancel).then((_) {}, onError: (_) {}));
  }

  /// The app makes no sound while the microphone is on, because the sound would be in the recording. The haptics stay: the
  /// finger must feel the place where a release cancels.
  void _stopSounds() => FeedbackQuiet.instance.hold(this);
  void _permitSounds() => FeedbackQuiet.instance.release(this);

  static MonoAudioRecorderProblem _problemOf(Object error) =>
      error is MonoAudioRecorderException ? error.problem : MonoAudioRecorderProblem.failed;

  void _onFailure(MonoAudioRecorderProblem problem) {
    if (_take != null && !_isDisposed) _fail(problem);
  }

  void _fail(MonoAudioRecorderProblem problem) {
    _end();
    _show(RecorderFailure(problem));
    listener.onProblem(problem);
  }

  /// Asks for the microphone and starts.
  Future<void> start(RecorderGrip grip) async {
    if (_take != null || _isDisposed) return;
    final device = _device!;
    final take = _take = _Take<T>();
    bool isNow() => identical(_take, take) && !_isDisposed;
    _asked = null;
    _grip = grip;
    _show();
    PlaybackSession.stopCurrent();
    try {
      await _run(() async {
        // The user cancelled during the end of the last recording.
        if (!isNow() && !_isAsked(take)) return;
        if (isNow()) _stopSounds();
        await device.start();
        if (!isNow()) await device.cancel();
      });
    } on Object catch (error) {
      if (isNow() || _isAsked(take)) {
        _asked = null;
        _fail(_problemOf(error));
      }
      return;
    }
    if (_isAsked(take)) {
      // The question of the system took the finger away. The user permitted the microphone, and can hold it now.
      _asked = null;
      return _show(const RecorderHint(again: true));
    }
    if (!isNow()) return;
    take.startedAt = recorderClock();
    if (maxDuration case final limit?) take.limit = Timer(limit, halt);
    notifyListeners();
    listener.onStart();
  }

  /// The take whose finger went away because of the question of the system.
  _Take<T>? _asked;
  bool _isAsked(_Take<T> take) => identical(_asked, take) && _take == null && !_isDisposed;

  /// The microphone goes off, and the recording waits for the user: the maximum length, a call, or an app that is not visible.
  void halt() {
    final take = _take;
    if (take == null || take.startedAt == null || take.content != null) return;
    _stop(take..isHalted = true);
    notifyListeners();
  }

  void _stop(_Take<T> take) {
    take
      ..limit?.cancel()
      ..endedAt = recorderClock();
    final content = take.content = _run(_device!.stop);
    // The user can wait with the answer, thus a failure shows immediately.
    content.then<void>(
      (_) {
        if (identical(_take, take)) _permitSounds();
      },
      onError: (Object error) {
        if (identical(_take, take)) _onFailure(_problemOf(error));
      },
    );
  }

  bool _isShort(_Take<T> take) => recorderClock() - take.startedAt! < times().shortest;

  /// Ends the recording and sends it.
  Future<void> send() async {
    final take = _take;
    if (take == null || take.startedAt == null || take.isSending || _isShort(take)) return;
    if (take.content == null) _stop(take);
    take.isSending = true;
    final T content;
    try {
      content = await take.content!;
    } on Object {
      return;
    }
    if (!identical(_take, take) || _isDisposed) return;
    take.isTaken = true;
    _end();
    _show();
    listener.onSend(MonoAudioRecorderRecording(content: content, duration: take.endedAt! - take.startedAt!));
  }

  /// Ends the recording and sends nothing.
  void cancel({bool withHint = false}) {
    final take = _take;
    if (take == null) return;
    final isStarted = take.startedAt != null;
    _end();
    _show(withHint ? const RecorderHint() : null);
    // An app that got onStart always gets one answer.
    if (isStarted) listener.onCancel();
  }

  /// The finger left the microphone. [cancels] is true after a slide.
  void release({required bool cancels}) {
    final take = _take;
    if (take == null) return;
    if (take.startedAt == null) return cancel(withHint: true);
    if (cancels) return cancel();
    if (_isShort(take)) return cancel(withHint: true);
    unawaited(send());
  }

  /// The system took the finger away. The recording is not lost: the user decides with the two controls.
  void interrupt() {
    final take = _take;
    if (take == null) return;
    if (take.startedAt == null) {
      // The question for the microphone took the finger. The answer of the user gives the next text.
      _asked = take;
      _take = null;
      _permitSounds();
      return _show();
    }
    _grip = RecorderGrip.controls;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _end();
    _hint?.cancel();
    if (_device case final device?) listenToDevice(device, null);
    super.dispose();
  }
}
