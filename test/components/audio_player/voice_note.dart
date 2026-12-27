import 'dart:async';

import 'package:monorithm_ui/media.dart';

// The example in the comment of MonoPlayback, as real code. A test compares the two: if you change the one, change the other one.

class VoiceNote extends MonoPlayback {
  VoiceNote(this._player) {
    _changes = _player.changes.listen((_) => _read());
    _read();
  }

  final Player _player;
  late final StreamSubscription<void> _changes;

  void _read() => state = MonoPlaybackState(
    // Some libraries tell that they play also at the end and after a failure.
    isPlaying: _player.playing && !_player.completed && _player.error == null,
    isWaiting: _player.buffering,
    isEnded: _player.completed,
    isFailed: _player.error != null,
    position: _player.position,
    duration: _player.duration,
  );

  @override
  Future<void> load() => _player.open();

  @override
  void play() => unawaited(_player.play());

  @override
  void pause() => unawaited(_player.pause());

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    // The state has the new time, and it is no longer at the end.
    _read();
  }

  @override
  void setSpeed(double speed) => unawaited(_player.setSpeed(speed));

  @override
  void dispose() {
    unawaited(_changes.cancel());
    unawaited(_player.close());
    super.dispose();
  }
}

/// The media library of the example. As some real ones, it tells that it plays also at the end of the item, and after a move
/// from the end it then continues.
class Player {
  /// With [answersAfter], each action has its effect later, in the sequence of the actions.
  Player({this.answersAfter = Duration.zero});

  final Duration answersAfter;
  final StreamController<void> _changes = StreamController.broadcast();
  bool playing = false, completed = false, buffering = false;
  Object? error;
  Duration position = Duration.zero;
  Duration? duration = const Duration(seconds: 42);
  double speed = 1;

  Stream<void> get changes => _changes.stream;

  /// True when the user hears the item.
  bool get isHeard => playing && !completed && error == null;

  Future<void> _do(void Function() change) async {
    if (answersAfter > Duration.zero) await Future<void>.delayed(answersAfter);
    change();
    tell();
  }

  /// Tells a change.
  void tell() => _changes.isClosed ? null : _changes.add(null);

  Future<void> open() => _do(() {
    completed = false;
    error = null;
  });

  Future<void> play() => _do(() => playing = true);

  Future<void> pause() => _do(() => playing = false);

  Future<void> seek(Duration to) => _do(() {
    position = to;
    completed = false;
  });

  Future<void> setSpeed(double to) => _do(() => speed = to);

  Future<void> close() => _changes.close();

  /// The item comes to its end.
  void complete() {
    completed = true;
    position = duration!;
    tell();
  }
}
