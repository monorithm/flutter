import 'dart:async';

import 'package:flutter/foundation.dart';

/// Why a recording cannot start, or why it failed.
enum MonoAudioRecorderProblem {
  /// The user or the system does not permit the microphone.
  denied,

  /// The device has no microphone.
  noMicrophone,

  /// The device cannot record.
  notSupported,

  /// A different problem.
  failed,
}

/// The problem of a [MonoAudioRecorderDevice]. A different error is [MonoAudioRecorderProblem.failed].
class MonoAudioRecorderException implements Exception {
  /// Tells [problem]. [message] is for the log of the app and not for the user.
  const MonoAudioRecorderException(this.problem, [this.message]);

  /// The problem.
  final MonoAudioRecorderProblem problem;

  /// A text for a person who corrects the app.
  final String? message;

  @override
  String toString() => 'MonoAudioRecorderException: ${problem.name}${message == null ? '' : ', $message'}';
}

/// The microphone of the app. The package has no recorder of its own: the app connects its library with this class.
///
/// [T] is the recording of the library, for example the path of a file, or bytes. The recorder calls one function at a time.
///
/// Make one object, and keep it while the app runs. A recording that the user sent can end after its page closed. Two recorders
/// can have the same object: when the second one starts, the recording of the first one stops and waits for its user.
///
/// This example connects the package `record` on a phone or a computer. `newPath` gives a new file in a temporary folder.
///
/// ```dart
/// class Microphone extends MonoAudioRecorderDevice<String> {
///   Microphone() {
///     // For example, a call takes the microphone. The library tells its state late, thus also after a stop of the recorder.
///     _recorder.onStateChanged().listen((state) {
///       if (_isOn && state != RecordState.record) tellStopped();
///     }, onError: (Object _) => tellFailed());
///   }
///
///   final _recorder = AudioRecorder();
///   bool _isOn = false;
///   String? _path;
///
///   @override
///   Future<void> start() async {
///     _path = null;
///     if (!await _recorder.hasPermission()) {
///       throw const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
///     }
///     final path = _path = await newPath();
///     _isOn = true;
///     await _recorder.start(const RecordConfig(), path: path);
///   }
///
///   @override
///   Future<String> stop() async {
///     _isOn = false;
///     // The library can give no path when the microphone went off before.
///     return await _recorder.stop() ?? _path!;
///   }
///
///   @override
///   Future<void> cancel() async {
///     _isOn = false;
///     await _recorder.stop();
///     // The library has a cancel too, but it can keep a file that is complete, or remove the file of the last recording.
///     if (_path case final path?) await File(path).delete();
///   }
/// }
/// ```
abstract class MonoAudioRecorderDevice<T extends Object> {
  DeviceUser? _user;
  final List<Future<void> Function()> _work = [];

  /// Asks the user for the microphone if this is necessary, and starts. It completes when the microphone records. It throws a
  /// [MonoAudioRecorderException] when it cannot start. The app can show its own dialog before the question.
  ///
  /// It must always complete. The recorder waits with no limit, because the user can need a long time for the answer. The next
  /// recording with this object starts only after it.
  Future<void> start();

  /// Stops the microphone and gives the recording. It also comes after [tellStopped]: it then gives the recording up to that time.
  /// It throws when there is no recording.
  ///
  /// It has 30 seconds. After this time the recording is lost, and the user gets a text. Do work that can take longer in
  /// `onSend`, for example a conversion.
  Future<T> stop();

  /// Stops the microphone and removes the recording of the last [start], also when the microphone went off before, and also a
  /// recording that [stop] gave. An error of it has no effect.
  ///
  /// It is only for the last [start]. Thus there is no call for a recording that a second recorder stopped.
  Future<void> cancel();

  /// Call it when the microphone went off by itself, for example because of a call. The recording is not lost: the user sends it
  /// or cancels it.
  ///
  /// Do not call it for a [stop] or a [cancel]. Some libraries tell their state late: the message would then stop the next
  /// recording.
  void tellStopped() => _user?.onStopped();

  /// Call it when a recording that runs failed.
  void tellFailed([MonoAudioRecorderProblem problem = MonoAudioRecorderProblem.failed]) => _user?.onFailed(problem);
}

/// The recording that the library makes. It gets the messages of the library.
abstract interface class DeviceUser {
  /// The microphone went off by itself.
  void onStopped();

  /// The recording failed.
  void onFailed(MonoAudioRecorderProblem problem);

  /// A different recorder wants the microphone. The future completes when the microphone is off.
  Future<void> giveWay();
}

/// The part of a device that only the recorder uses. It belongs to the device and not to a recorder: a recorder can go away or
/// get a new place, and a page can have a second recorder with the same device.
extension DeviceQueue<T extends Object> on MonoAudioRecorderDevice<T> {
  /// The recording of the last start, until the app has it or the library removed it.
  DeviceUser? get user => _user;
  set user(DeviceUser? user) => _user = user;

  /// Runs [work] when all the work before it is complete, and never while the tree changes.
  void inTurn(Future<void> Function() work) {
    _work.add(work);
    if (_work.length == 1) scheduleMicrotask(_run);
  }

  Future<void> _run() async {
    while (_work.isNotEmpty) {
      try {
        await _work.first();
      } on Object catch (error, stack) {
        // An error in a function of the app, for example in `onStart`, does not stop the next work.
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui'));
      }
      _work.removeAt(0);
    }
  }
}

/// A recording that the user sent.
class MonoAudioRecorderRecording<T extends Object> {
  /// Makes the recording.
  const MonoAudioRecorderRecording({required this.content, required this.duration});

  /// The recording of the library of the app.
  final T content;

  /// The length.
  final Duration duration;
}
