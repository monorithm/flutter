import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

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
  all,
}

/// The sounds of each level. It is not for the app, which does not have [FeedbackSound].
extension SoundsOfLevel on MonoSoundLevel {
  /// True when this level has [sound].
  bool plays(FeedbackSound sound) => switch (this) {
    MonoSoundLevel.off => false,
    MonoSoundLevel.alerts => sound.level == SoundLevel.alerts,
    MonoSoundLevel.all => true,
  };
}

/// Plays the short sounds of the design.
///
/// The package makes the sounds, and it has no audio plugin. Thus the app gives the player, with the plugin that it selects:
///
/// - A sound must start in less than 100 ms after [play]. A player that opens a file for each sound is too slow.
/// - The sounds of the app must stop with the silent switch of the phone, and they must not stop the music of the user. On
///   iOS, this is the audio category `ambient`. On Android, it is the usage `assistance sonification`.
///
/// In this example, `Engine`, `EngineSound`, and `EngineVoice` are from the audio plugin of the app:
///
/// ```dart
/// class AppSounds implements MonoSoundPlayer {
///   final Map<String, EngineSound> _sounds = {};
///
///   @override
///   Future<void> load(String name, Uint8List file) async => _sounds[name] = await Engine.open(file);
///
///   @override
///   MonoPlayingSound play(String name, {bool loops = false}) => AppSound(_sounds[name]!.start(loops: loops));
/// }
///
/// class AppSound implements MonoPlayingSound {
///   AppSound(this.voice);
///
///   final EngineVoice voice;
///
///   @override
///   void stop(Duration fade) => voice.fadeOutAndStop(fade);
/// }
///
/// // Keep one object. A new player at each build loads all the sounds again.
/// final sounds = AppSounds();
///
/// Widget build(BuildContext context) => MonoApp(soundPlayer: sounds, home: const Home());
/// ```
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

/// The time that the sound of the start waits for its file.
const _launchWait = Duration(seconds: 1); // ignore-rule: a time of the program, not of the design

/// The longest time that a player needs to load a file.
const _loadLimit = Duration(seconds: 10); // ignore-rule: a time of the program, not of the design

/// The work on a sound between two frames, in a program with one thread.
const _budget = Duration(milliseconds: 4); // ignore-rule: a time of the program, not of the design

/// True where the synthesis has no thread of its own: a page in a browser. A test can replace it.
@visibleForTesting
bool hasOneThread = kIsWeb;

Future<Uint8List> _makeFile(FeedbackSound sound) => hasOneThread
    ? renderSoundFileInParts(sound, budget: _budget, pause: () => SchedulerBinding.instance.endOfFrame)
    : compute(renderSoundFile, sound);

/// Makes the file of a sound. A test can replace it.
@visibleForTesting
Future<Uint8List> Function(FeedbackSound sound) makeSoundFile = _makeFile;

/// The files of this session. The synthesis needs much time, thus a new player gets the same files.
final Map<FeedbackSound, Future<Uint8List>> _files = {};

/// The file of [sound]. After an error, the next call tries again.
Future<Uint8List> _fileOf(FeedbackSound sound) async {
  try {
    return await (_files[sound] ??= makeSoundFile(sound));
  } on Object {
    unawaited(_files.remove(sound)?.then((_) {}, onError: (_) {}));
    rethrow;
  }
}

/// The sounds that used their one time in this session of the app.
final Set<FeedbackSound> _used = {};

/// Lets each sound play again as at the start of the app, and makes the files again.
@visibleForTesting
void resetSoundSession() {
  _used.clear();
  _files.clear();
}

/// Starts the sounds of the moments. A sound that a rule stops does not play later. Only two sounds wait for their file: the
/// one of the start, for a short time, and the ring, while the call rings.
class SoundOutput {
  /// Uses [now] for the times between two sounds.
  SoundOutput(this.now);

  /// The time.
  final FeedbackClock now;

  MonoSoundPlayer? _player;
  MonoSoundLevel _level = MonoSoundLevel.off;
  bool _isQuiet = false;
  bool _isDisposed = false;
  final Set<FeedbackSound> _ready = {};
  final Set<FeedbackSound> _failed = {};
  final Map<FeedbackSound, Duration> _lastOf = {};
  ({FeedbackSound sound, Duration holdUntil, MonoPlayingSound? playing})? _current;
  Timer? _ring;

  /// The start of the ring that waits for its file.
  Duration? _ringFrom;

  /// The sound of the start that waits for its file, and the end of the wait.
  ({FeedbackSound sound, Duration until})? _waits;

  /// The number of the series of loads. Each player has its own series.
  int _series = 0;
  bool _makes = false;
  bool _needsRing = !hasOneThread;
  Timer? _limit;

  /// Sets the player of the app and the options. It starts to make the sounds that [level] needs.
  void update({required MonoSoundPlayer? player, required MonoSoundLevel level, required bool isQuiet}) {
    if (player != _player) {
      _stop();
      _endSeries();
      _ready.clear();
      _failed.clear();
    }
    _player = player;
    _level = level;
    _isQuiet = isQuiet;
    if (_current case final current? when isQuiet || !level.plays(current.sound)) _stop();
    if (_waits case final waits? when isQuiet || !level.plays(waits.sound)) _waits = null;
    unawaited(_make());
  }

  /// Starts [sound], or drops it: the level does not have it, it is not ready, a more important sound plays, or the same sound
  /// played a short time before.
  void play(FeedbackSound sound) {
    if (sound.once && _used.contains(sound)) return;
    final player = _player;
    if (player == null || _isQuiet || !_level.plays(sound) || _failed.contains(sound)) return;
    final time = now();
    final loops = sound.cycle != null;
    if (!_ready.contains(sound) && !loops) {
      if (sound.once) _waits = (sound: sound, until: time + _launchWait);
      return;
    }
    if (_current case final current? when time < current.holdUntil) {
      if (sound.priority < current.sound.priority || (loops && current.sound == sound)) return;
    }
    if (_lastOf[sound] case final at? when time - at < sound.gap) return;
    _stop();
    _lastOf[sound] = time;
    if (loops) return _startRing(sound, time);
    if (sound.once) _used.add(sound);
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
    _endSeries();
  }

  /// The ring starts a short time after its moment, together with its haptic, and it stops after its limit.
  void _startRing(FeedbackSound sound, Duration time) {
    final from = time + RingTimes.lead;
    final end = from + RingTimes.limit;
    _current = (sound: sound, holdUntil: end, playing: null);
    if (!_ready.contains(sound)) {
      _ringFrom = from;
      _needsRing = true;
      unawaited(_make());
      _ring = Timer(end - time, _stop);
      return;
    }
    _ring = Timer(RingTimes.lead, () => _loop(sound, end));
  }

  void _loop(FeedbackSound sound, Duration end) {
    final player = _player;
    if (player == null) return;
    _current = (sound: sound, holdUntil: end, playing: _start(player, sound, loops: true));
    _ring = Timer(end - now(), _stop);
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
    _ringFrom = null;
    _waits = null;
    final playing = _current?.playing;
    _current = null;
    try {
      playing?.stop(soundFade);
    } on Object catch (error, stack) {
      _report(error, stack, 'while a sound stopped');
    }
  }

  /// Starts the sound that waited for its file.
  void _onReady(FeedbackSound sound) {
    if (_waits case final waits? when waits.sound == sound) {
      _waits = null;
      if (now() <= waits.until) play(sound);
    }
    if (_ringFrom case final from? when _current?.sound == sound) {
      _ringFrom = null;
      _ring?.cancel();
      final end = _current!.holdUntil;
      // The accents of the haptic and of the sound stay together, thus the sound starts with the next cycle.
      var next = from;
      while (next < now()) {
        next += RingTimes.cycle;
      }
      if (next >= end) return _stop();
      _ring = Timer(next - now(), () => _loop(sound, end));
    }
  }

  FeedbackSound? get _next {
    if (_isDisposed || _player == null) return null;
    int place(FeedbackSound sound) => _ringFrom != null && sound.cycle != null
        ? -1
        : _first.contains(sound)
        ? _first.indexOf(sound)
        : _first.length;
    final wanted = [
      for (final sound in FeedbackSound.values)
        if (_level.plays(sound) && !_ready.contains(sound) && !_failed.contains(sound) && !_used.contains(sound))
          if (_needsRing || sound.cycle == null) sound,
    ]..sort((a, b) => place(a) != place(b) ? place(a) - place(b) : a.dry.compareTo(b.dry));
    return wanted.firstOrNull;
  }

  void _endSeries() {
    _series++;
    _makes = false;
    _limit?.cancel();
    _limit = null;
  }

  /// Makes the sounds, one after the other.
  Future<void> _make() async {
    if (_makes) return;
    _makes = true;
    final series = _series;
    while (series == _series && _next != null) {
      final sound = _next!;
      final player = _player!;
      try {
        final file = await _fileOf(sound);
        if (series != _series) return;
        await _load(player, sound, file);
        if (series != _series) return;
        _ready.add(sound);
        _onReady(sound);
      } on Object catch (error, stack) {
        if (series == _series) {
          _failed.add(sound);
          if (_current?.sound == sound) _stop();
        }
        _report(error, stack, 'while the sound ${sound.name} got ready');
      }
    }
    if (series == _series) _makes = false;
  }

  /// A player that never answers must not stop the sounds after this one.
  Future<void> _load(MonoSoundPlayer player, FeedbackSound sound, Uint8List file) async {
    final tooLate = Completer<void>();
    final limit = _limit = Timer(_loadLimit, () {
      tooLate.completeError(TimeoutException('The sound player did not load the file.', _loadLimit));
    });
    try {
      await Future.any([player.load(sound.name, file), tooLate.future]);
    } finally {
      limit.cancel();
    }
  }

  void _report(Object error, StackTrace stack, String when) => FlutterError.reportError(
    FlutterErrorDetails(exception: error, stack: stack, library: 'monorithm_ui', context: ErrorDescription(when)),
  );
}
