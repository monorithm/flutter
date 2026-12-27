import 'dart:async';
import 'dart:math' as math;

import 'package:monorithm_ui/media.dart';

/// The level of a sample tone at a time, from 0 to 1.
double _level(double seconds, int seed) =>
    math.min(1, (math.sin(seconds * 2.1 + seed) * 0.6 + math.sin(seconds * 0.7 + seed * 2) * 0.4).abs());

/// The peaks of a sample, as the media processing gives them.
List<double> samplePeaks(int seconds, int seed) => [
  for (var at = 0; at < 72; at++) _level((at + 0.5) / 72 * seconds, seed),
];

/// What a sample does.
enum SampleKind {
  /// It plays, with no sound.
  good,

  /// It never gets data.
  slow,

  /// It cannot play.
  broken,
}

/// An item that only counts its time. Thus the gallery needs no media library and no network.
mixin _Clock on MonoPlayback {
  SampleKind get kind;
  Duration get length;

  static const Duration _tick = Duration(milliseconds: 100);
  Timer? _timer;
  double _speed = 1;

  void begin() => state = switch (kind) {
    SampleKind.good => MonoPlaybackState(duration: length, loaded: length * 0.6),
    SampleKind.slow => const MonoPlaybackState(isWaiting: true),
    SampleKind.broken => const MonoPlaybackState(isFailed: true),
  };

  @override
  Future<void> load() async {
    state = const MonoPlaybackState(isWaiting: true);
    await Future<void>.delayed(const Duration(seconds: 1));
    begin();
  }

  @override
  void play() {
    state = state.copyWith(isPlaying: true, isEnded: false);
    _timer ??= Timer.periodic(_tick, (_) => _move());
  }

  void _move() {
    if (kind != SampleKind.good) return;
    final to = state.position + _tick * _speed;
    if (to < length) {
      state = state.copyWith(position: to, caption: captionAt(to));
    } else {
      pause();
      state = state.copyWith(position: length, isEnded: true);
    }
  }

  String captionAt(Duration time) => '';

  @override
  void pause() {
    _timer?.cancel();
    _timer = null;
    state = state.copyWith(isPlaying: false);
  }

  @override
  Future<void> seek(Duration position) async =>
      state = state.copyWith(position: position, isEnded: false, caption: captionAt(position));

  @override
  void setSpeed(double speed) => _speed = speed;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// A sample of a voice note.
class SampleSound extends MonoPlayback with _Clock {
  /// Makes a sample of [seconds].
  SampleSound(int seconds, {this.kind = SampleKind.good}) : length = Duration(seconds: seconds) {
    begin();
  }

  @override
  final SampleKind kind;

  @override
  final Duration length;
}
