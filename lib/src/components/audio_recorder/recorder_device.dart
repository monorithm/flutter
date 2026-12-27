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
/// ```dart
/// class Microphone extends MonoAudioRecorderDevice<String> {
///   final _recorder = AudioRecorder();
///
///   @override
///   Future<void> start() async {
///     if (!await _recorder.hasPermission()) {
///       throw const MonoAudioRecorderException(MonoAudioRecorderProblem.denied);
///     }
///     await _recorder.start(const RecordConfig(), path: newPath());
///   }
///
///   @override
///   Future<String> stop() async => (await _recorder.stop())!;
///
///   @override
///   Future<void> cancel() => _recorder.cancel();
/// }
/// ```
abstract class MonoAudioRecorderDevice<T extends Object> {
  void Function(MonoAudioRecorderProblem? problem)? _listener;

  /// Asks the user for the microphone if this is necessary, and starts. It completes when the microphone records. It throws a
  /// [MonoAudioRecorderException] when it cannot start.
  Future<void> start();

  /// Stops the microphone and gives the recording. After [tellStopped], it gives the part of before the stop. It throws when
  /// there is no recording.
  Future<T> stop();

  /// Stops the microphone and removes the recording, also a recording that [stop] gave.
  Future<void> cancel();

  /// Call it when the microphone went off by itself, for example because of a call. The recording is not lost: the user sends it
  /// or cancels it.
  void tellStopped() => _listener?.call(null);

  /// Call it when a recording that runs failed.
  void tellFailed([MonoAudioRecorderProblem problem = MonoAudioRecorderProblem.failed]) => _listener?.call(problem);
}

/// The recorder listens to [device]. Null stops it.
void listenToDevice(
  MonoAudioRecorderDevice<Object> device,
  void Function(MonoAudioRecorderProblem? problem)? listener,
) => device._listener = listener;

/// A recording that the user sent.
class MonoAudioRecorderRecording<T extends Object> {
  /// Makes the recording.
  const MonoAudioRecorderRecording({required this.content, required this.duration});

  /// The recording of the library of the app.
  final T content;

  /// The length.
  final Duration duration;
}
