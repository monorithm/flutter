import 'package:monorithm_ui/media.dart';

/// A microphone for the gallery. It makes no sound, and it gives only the time of the recording.
class SampleMicrophone extends MonoAudioRecorderDevice<int> {
  /// With [problem], no recording starts.
  SampleMicrophone({this.problem});

  /// The problem of each start.
  final MonoAudioRecorderProblem? problem;
  int _count = 0;

  @override
  Future<void> start() async {
    if (problem case final problem?) throw MonoAudioRecorderException(problem);
  }

  @override
  Future<int> stop() async => ++_count;

  @override
  Future<void> cancel() async {}
}
