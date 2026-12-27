import 'dart:async';

import 'package:monorithm_ui/media.dart';

/// A microphone for the tests. It answers at once, and it keeps the actions that it got.
class FakeMicrophone extends MonoAudioRecorderDevice<String> {
  /// The actions in their sequence: start, stop, and cancel.
  final List<String> calls = [];

  /// The answer of the user. Null: the user permitted the microphone before.
  Completer<void>? answer;

  /// The end of a stop. Null: the recording is there at once.
  Completer<void>? end;

  /// The error of the next starts.
  Object? problem;

  /// The error of the next stops.
  Object? lost;

  /// The sign of the system: the microphone is on.
  bool isOn = false;

  int _count = 0;

  @override
  Future<void> start() async {
    calls.add('start');
    await answer?.future;
    if (problem case final problem?) throw problem;
    isOn = true;
  }

  @override
  Future<String> stop() async {
    calls.add('stop');
    isOn = false;
    await end?.future;
    if (lost case final lost?) throw lost;
    return 'sound ${++_count}';
  }

  @override
  Future<void> cancel() async {
    calls.add('cancel');
    isOn = false;
  }
}
