import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/src/base/playback.dart';

/// A media item for the tests. It answers at once, and it keeps the actions that it got.
mixin FakeActions on MonoPlayback {
  /// The actions in their sequence, for example `seek 0:00:05.000000`.
  final List<String> calls = [];

  /// The answer of the next loads. Null: a load is successful at once.
  Completer<void>? loads;

  /// The answer of the next moves. Null: a move is complete at once.
  Completer<void>? seeks;

  /// The number of times that the item got the action [name].
  int count(String name) => calls.where((call) => call.startsWith(name)).length;

  /// Sends a state, as the media library does.
  // ignore: use_setters_to_change_properties
  void send(MonoPlaybackState next) => state = next;

  /// The item plays to [seconds].
  void playTo(num seconds) =>
      state = state.copyWith(position: Duration(milliseconds: (seconds * 1000).round()), isWaiting: false);

  /// The item comes to its end.
  void end() => state = state.copyWith(position: state.duration, isPlaying: false, isEnded: true);

  /// The item cannot play.
  void fail() => state = state.copyWith(isFailed: true);

  @override
  Future<void> load() async {
    calls.add('load');
    await loads?.future;
    state = MonoPlaybackState(duration: state.duration);
  }

  @override
  void play() {
    calls.add('play');
    state = state.copyWith(isPlaying: true, isEnded: false);
  }

  @override
  void pause() {
    calls.add('pause');
    state = state.copyWith(isPlaying: false);
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek $position');
    await seeks?.future;
    state = state.copyWith(position: position, isEnded: false);
  }

  @override
  void setSpeed(double speed) => calls.add('speed $speed');
}

/// A sound for the tests.
class FakeSound extends MonoPlayback with FakeActions {
  /// Makes a sound of [seconds]. Null: it is not loaded.
  FakeSound([int? seconds = 42]) {
    state = seconds == null
        ? const MonoPlaybackState(isWaiting: true)
        : MonoPlaybackState(duration: Duration(seconds: seconds));
  }
}

/// A video for the tests.
class FakeVideo extends MonoVideoPlayback with FakeActions {
  /// Makes a video of [seconds]. Null: it is not loaded.
  FakeVideo([int? seconds = 45, this.aspectRatio = 16 / 9]) {
    state = seconds == null
        ? const MonoPlaybackState(isWaiting: true)
        : MonoPlaybackState(duration: Duration(seconds: seconds));
  }

  @override
  final double? aspectRatio;

  @override
  Widget buildPicture(BuildContext context) => const ColoredBox(key: ValueKey('picture'), color: Color(0xFF336699));

  @override
  void setMuted(bool muted) => calls.add('muted $muted');

  @override
  void setCaptions(bool on) => calls.add('captions $on');
}
