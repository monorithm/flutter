import 'dart:async';

import 'package:flutter/foundation.dart';

import 'feedback.g.dart';
import 'haptic_output.dart';
import 'synth.dart';

/// The sounds that the user wants.
enum MonoSoundLevel {
  /// No sound.
  off,

  /// The results, the calls, and the new notifications. An app starts with this level.
  alerts,

  /// Also the short sounds of the controls.
  all;

  bool _plays(FeedbackSound sound) => switch (this) {
    off => false,
    alerts => sound.level == SoundLevel.alerts,
    all => true,
  };
}

/// Plays the short sounds of the design.
///
/// The package makes the sounds, and it has no audio plugin. Thus the app gives the player, with the plugin that it selects:
///
/// - A sound must start in less than 100 ms after [play]. A player that opens a file for each sound is too slow.
/// - The sounds of the app must stop with the silent switch of the phone, and they must not stop the music of the user. On
///   iOS, this is the audio category `ambient`. On Android, it is the usage `assistance sonification`.
abstract interface class MonoSoundPlayer {
  /// Keeps [file] ready with the name [name]. It is a WAV file with two sides, 16 bits, and 48,000 samples in one second.
  Future<void> load(String name, Uint8List file);

  /// Starts the sound [name] immediately. With [loops], it starts again after its end, with no gap.
  MonoPlayingSound play(String name, {bool loops = false});
}

/// A sound that a [MonoSoundPlayer] started.
abstract interface class MonoPlayingSound {
  /// Makes the sound quieter in the time [fade], and then stops it. The sound can be at its end before.
  void stop(Duration fade);
}

/// The answers to an act of the user come first, and the start of the app before them. The ring needs the longest time to
/// make, and a call can come in at each time, thus it is before the others.
const _first = [FeedbackSound.signature, FeedbackSound.success, FeedbackSound.error, FeedbackSound.ring];

/// Makes the file of a sound outside the thread of the user interface. A test can replace it.
@visibleForTesting
Future<Uint8List> Function(FeedbackSound sound) makeSoundFile = (sound) => compute(renderSoundFile, sound);

/// The sounds that used their one time in this session of the app.
final Set<FeedbackSound> _used = {};

/// Lets each sound play again as at the start of the app.
@visibleForTesting
void resetSoundSession() => _used.clear();

/// Starts the sounds of the moments. A sound that a rule stops does not play later.
class SoundOutput {
  /// Uses [now] for the times between two sounds.
  SoundOutput(this.now);

  /// The time.
  final FeedbackClock now;

  MonoSoundPlayer? _player;
  MonoSoundLevel _level = MonoSoundLevel.off;
  bool _isQuiet = false;
  bool _makes = false;
  bool _isDisposed = false;
  final Set<FeedbackSound> _ready = {};
  final Set<FeedbackSound> _failed = {};
  final Map<FeedbackSound, Duration> _lastOf = {};
  ({FeedbackSound sound, Duration holdUntil, MonoPlayingSound? playing})? _current;
  Timer? _ring;

  /// Sets the player of the app and the options. It starts to make the sounds that [level] needs.
  void update({required MonoSoundPlayer? player, required MonoSoundLevel level, required bool isQuiet}) {
    if (player != _player) {
      _stop();
      _ready.clear();
      _failed.clear();
    }
    _player = player;
    _level = level;
    _isQuiet = isQuiet;
    if (_current case final current? when isQuiet || !level._plays(current.sound)) _stop();
    unawaited(_make());
  }

  /// Starts [sound], or drops it: the level does not have it, it is not ready, a more important sound plays, or the same sound
  /// played a short time before.
  void play(FeedbackSound sound) {
    // The first moment uses the one time, also when a rule below drops the sound.
    if (sound.once && !_used.add(sound)) return;
    final player = _player;
    if (player == null || _isQuiet || !_level._plays(sound) || !_ready.contains(sound)) return;
    final time = now();
    final loops = sound.cycle != null;
    if (_current case final current? when time < current.holdUntil) {
      if (sound.priority < current.sound.priority || (loops && current.sound == sound)) return;
    }
    if (_lastOf[sound] case final at? when time - at < sound.gap) return;
    _stop();
    _lastOf[sound] = time;
    if (loops) return _startRing(sound, time);
    _current = (sound: sound, holdUntil: time + sound.dry, playing: _start(player, sound));
  }

  /// Stops the ring.
  void stopRing() {
    if (_current?.sound.cycle != null) _stop();
  }

  /// Stops all.
  void dispose() {
    _isDisposed = true;
    _stop();
  }

  /// The ring starts a short time after its moment, together with its haptic, and it stops after its limit.
  void _startRing(FeedbackSound sound, Duration time) {
    final end = time + RingTimes.lead + RingTimes.limit;
    _current = (sound: sound, holdUntil: end, playing: null);
    _ring = Timer(RingTimes.lead, () {
      final player = _player;
      if (player == null) return;
      _current = (sound: sound, holdUntil: end, playing: _start(player, sound, loops: true));
      _ring = Timer(RingTimes.limit, _stop);
    });
  }

  MonoPlayingSound? _start(MonoSoundPlayer player, FeedbackSound sound, {bool loops = false}) {
    try {
      return player.play(sound.name, loops: loops);
    } on Object catch (error, stack) {
      _report(error, stack, 'while a sound started');
      return null;
    }
  }

  void _stop() {
    _ring?.cancel();
    _ring = null;
    final playing = _current?.playing;
    _current = null;
    try {
      playing?.stop(soundFade);
    } on Object catch (error, stack) {
      _report(error, stack, 'while a sound stopped');
    }
  }

  FeedbackSound? get _next {
    if (_isDisposed || _player == null) return null;
    int place(FeedbackSound sound) => _first.contains(sound) ? _first.indexOf(sound) : _first.length;
    final wanted = [
      for (final sound in FeedbackSound.values)
        if (_level._plays(sound) && !_ready.contains(sound) && !_failed.contains(sound) && !_used.contains(sound))
          sound,
    ]..sort((a, b) => place(a) != place(b) ? place(a) - place(b) : a.dry.compareTo(b.dry));
    return wanted.firstOrNull;
  }

  /// Makes the sounds, one after the other.
  Future<void> _make() async {
    if (_makes) return;
    _makes = true;
    while (_next != null) {
      final sound = _next!;
      final player = _player!;
      try {
        await player.load(sound.name, await makeSoundFile(sound));
        if (player == _player) _ready.add(sound);
      } on Object catch (error, stack) {
        if (player == _player) _failed.add(sound);
        _report(error, stack, 'while the sound ${sound.name} got ready');
      }
    }
    _makes = false;
  }

  void _report(Object error, StackTrace stack, String when) => FlutterError.reportError(
    FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui', context: ErrorDescription(when)),
  );
}
