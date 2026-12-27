import 'dart:async';

import 'package:flutter/foundation.dart';

import '../feedback/feedback_output.dart';
import 'playback.dart';

/// What the app learns from a [PlaybackSession].
enum PlaybackEvent {
  /// The item started.
  play,

  /// The item stopped before its end.
  pause,

  /// The item played to its end.
  end,

  /// The item cannot play.
  failure,
}

/// The item of one player on the screen: what the user wants, and what the [MonoPlayback] of the app does.
///
/// One item with sound plays at a time. When a session starts, the session that played before stops and keeps its time. While an
/// item plays with sound, the short sounds of the app are quiet.
///
/// Two sessions can have the same item, for example a list and the page of one voice note. They play and stop together.
class PlaybackSession extends ChangeNotifier {
  /// Makes a session with no item. [onEvent] never comes while the tree changes.
  PlaybackSession({required this.onEvent, this.returnsToStart = false, this.loops = false, this._hasSound = true});

  /// Tells the app what occurred.
  final void Function(PlaybackEvent event) onEvent;

  /// True: at its end, the item goes back to its start. False: it stays at its end.
  final bool returnsToStart;

  /// True: the item starts again at its end, and it tells no end.
  final bool loops;

  /// The session that has the turn to play with sound.
  static PlaybackSession? _current;

  /// The sessions that have an item.
  static final Set<PlaybackSession> _all = {};

  static List<PlaybackSession> _sessionsOf(MonoPlayback playback) => [
    for (final session in _all)
      if (identical(session._playback, playback)) session,
  ];

  /// The items that got a pause before their start. A library can tell the start later: it is then not a new start.
  static final Expando<bool> _stopped = Expando();

  /// Stops the item that plays with sound, for example when a recording starts.
  static void stopCurrent() => _current?.pause();

  MonoPlayback? _playback;
  MonoPlaybackState _seen = const MonoPlaybackState();
  Duration? _given;

  /// The user pressed play, or the item plays.
  bool _wanted = false;
  bool _isRunning = false;
  bool _failed = false;
  bool _reloads = false;

  /// During a new load: the state is no longer the old failure.
  bool _isClear = false;

  /// The library repaired the item after a failure, with no press of the user.
  bool _isRepaired = false;

  /// The user stopped the wait.
  bool _quiet = false;

  /// The item goes from its end to its start for the next loop, and it does not play now.
  bool _goesAround = false;

  /// The time of a move that is not complete.
  Duration? _target;
  Duration _resume = Duration.zero;
  int _seeks = 0;
  int _loads = 0;
  double _speed = 1;
  bool _hasStarted = false;
  bool _hasSound;
  bool _reads = false;
  bool _isDisposed = false;

  /// The item plays: the app got [PlaybackEvent.play], and it gets an end or a pause.
  bool get _running => _isRunning;
  set _running(bool running) {
    _isRunning = running;
    _setSilence();
  }

  /// The short sounds of the app do not play over an item with sound.
  void _setSilence() {
    final silence = FeedbackQuiet.instance;
    _isRunning && _hasSound ? silence.hold(this) : silence.release(this);
  }

  /// The item. Null: the app does not have it now, for example because it asks for the address.
  MonoPlayback? get playback => _playback;

  /// Changes the item. It does not call the listeners.
  set playback(MonoPlayback? next) {
    final old = _playback;
    if (identical(old, next)) return;
    if (old != null) {
      _leave(old);
      _wanted = false;
    }
    _playback = next;
    _loads++;
    _seeks++;
    _target = null;
    _resume = Duration.zero;
    _reloads = _quiet = _isRepaired = _goesAround = _hasStarted = false;
    _seen = next?.state ?? const MonoPlaybackState();
    _failed = _seen.isFailed;
    if (next == null) return;
    _all.add(this);
    next.addListener(_onChange);
    // An item keeps its speed. An item with the usual speed gets the one that the user selected here.
    if (next.speed != 1) {
      _speed = next.speed;
    } else if (_speed != 1) {
      next.speed = _speed;
    }
    if (_failed) return;
    if (_seen.isPlaying) {
      if (_wanted) scheduleMicrotask(() => _tell(PlaybackEvent.play));
      _wanted = _running = _hasStarted = true;
      scheduleMicrotask(_takeTurn);
    } else if (_wanted) {
      // The user pressed play before the app had the item.
      _hasStarted = true;
      next.play();
    }
  }

  /// Leaves [old]: a widget no longer shows it. A different widget with the same item continues it.
  void _leave(MonoPlayback old) {
    old.removeListener(_onChange);
    _all.remove(this);
    final other = _sessionsOf(old).where((session) => session._wanted).firstOrNull;
    final wasRunning = _running;
    _running = false;
    if (other == null && (wasRunning || _wanted)) _halt(old);
    if (identical(_current, this)) _current = other != null && other._hasSound ? other : null;
    if (wasRunning && !_isDisposed) scheduleMicrotask(() => _tell(PlaybackEvent.pause));
  }

  void _tell(PlaybackEvent event) {
    if (!_isDisposed) onEvent(event);
  }

  /// The length from the app, for the time before the item knows it.
  set givenDuration(Duration? duration) => _given = duration;

  /// The length, or null.
  Duration? get duration {
    final known = _seen.duration;
    if (known != null && known > Duration.zero) return known;
    final given = _given;
    return given != null && given > Duration.zero ? given : null;
  }

  /// The current time. After a move, it is the new time immediately.
  Duration get position {
    final time = _target ?? _seen.position;
    return time.isNegative ? Duration.zero : time;
  }

  /// The end of the loaded part.
  Duration get loaded => _seen.loaded;

  /// The text of the captions.
  String get caption => _seen.caption;

  /// True after a press on play, until the item stops. The control then has the action Pause.
  bool get isOn => _wanted && !_failed;

  /// True when the item cannot play.
  bool get isFailed => _failed;

  /// True while the user waits for the item.
  bool get isWaiting => !_failed && !_quiet && (_reloads || _wanted && (_playback == null || _seen.isWaiting));

  /// True while the item loads and nobody knows its length. The user did not press play.
  bool get isLearning => !_failed && !_quiet && _seen.isWaiting && duration == null;

  /// True when the item is at its end and does not play.
  bool get isEnded {
    if (_failed || _wanted || _reloads) return false;
    final length = duration;
    final target = _target;
    if (target != null) return length != null && target >= length;
    return _seen.isEnded || length != null && _seen.position >= length;
  }

  /// True after the first play or the first move of the item in this session.
  bool get hasStarted => _hasStarted;

  /// The speed.
  double get speed => _playback?.speed ?? _speed;
  set speed(double speed) {
    final playback = _playback;
    if (playback != null && playback.isDisposed) return;
    _speed = speed;
    playback?.speed = speed;
    notifyListeners();
  }

  /// False for a video with no sound. It does not stop a different item, and a different item does not stop it.
  set hasSound(bool hasSound) {
    if (_hasSound == hasSound) return;
    _hasSound = hasSound;
    _setSilence();
    if (hasSound && _wanted) {
      _takeTurn();
    } else if (!hasSound && identical(_current, this)) {
      _current = null;
    }
  }

  void _takeTurn() {
    if (!_hasSound || !_wanted || _isDisposed) return;
    final before = _current;
    _current = this;
    if (before == null || identical(before, this)) return;
    final isSameItem = _playback != null && identical(before._playback, _playback);
    if (!isSameItem) before.pause();
  }

  /// Plays or pauses the item.
  void toggle() => _wanted ? pause() : play();

  /// Starts the item, also from its end. With no item, it starts when the app gives it.
  void play() {
    final playback = _playback;
    if (_failed || playback != null && playback.isDisposed) return;
    final wasEnded = isEnded;
    _wanted = true;
    _quiet = _isRepaired = false;
    _takeTurn();
    if (playback != null) {
      _hasStarted = true;
      _stopped[playback] = null;
      // A new load starts the item at its end.
      if (!_reloads) {
        if (wasEnded) _goTo(playback, Duration.zero);
        playback.play();
      }
    }
    notifyListeners();
  }

  /// Stops the item at its time, or the wait for it.
  void pause() {
    final playback = _playback;
    if (playback != null) _halt(playback);
    for (final session in playback == null ? [this] : _sessionsOf(playback)) {
      session
        .._wanted = session._goesAround = false
        .._quiet = true
        .._onChange()
        ..notifyListeners();
    }
  }

  void _halt(MonoPlayback playback) {
    if (_wanted && !playback.state.isPlaying) _stopped[playback] = true;
    if (!playback.isDisposed) playback.pause();
  }

  /// Goes to a time. An item that plays and goes to its end is at its end, as after the last sound.
  void seek(Duration to) {
    final playback = _playback;
    final length = duration;
    if (playback == null || playback.isDisposed || length == null || _failed || _reloads) return;
    final time = to.isNegative
        ? Duration.zero
        : to > length
        ? length
        : to;
    _hasStarted = true;
    _goTo(playback, time);
    if (_running && time == length) _end(playback);
    notifyListeners();
  }

  void _goTo(MonoPlayback playback, Duration time) {
    final move = ++_seeks;
    _target = time;
    void onMoved() {
      if (_isDisposed || move != _seeks) return;
      _target = null;
      _seen = playback.state.copyWith(isPlaying: _seen.isPlaying);
      notifyListeners();
      _onChange();
    }

    // A library can refuse a move. The time of the state then shows again.
    Future.sync(() => playback.seek(time)).then((_) => onMoved(), onError: (_) => onMoved());
  }

  /// Loads the item again after a failure, and goes to the last time. It starts only if the user pressed play before.
  void retry() {
    final playback = _playback;
    if (!_failed || playback == null || playback.isDisposed) return;
    final load = ++_loads;
    final resume = _resume;
    _failed = false;
    _reloads = true;
    _isClear = _quiet = _isRepaired = false;
    _target = resume;
    // The press takes the turn, and not the end of the load: an item that the user starts during the load then plays.
    _takeTurn();
    notifyListeners();
    void onLoaded({required bool isFailed}) {
      if (_isDisposed || load != _loads || playback.isDisposed) return;
      _reloads = false;
      if (isFailed || playback.state.isFailed) {
        _fail(resume);
      } else {
        // A library can keep its state of before the failure.
        _seen = playback.state.copyWith(isPlaying: false);
        _target = null;
        final speed = playback.speed;
        if (speed != 1) playback.speed = speed;
        if (resume > Duration.zero) _goTo(playback, resume);
        if (_wanted) playback.play();
        _onChange();
      }
      notifyListeners();
    }

    Future.sync(playback.load).then((_) => onLoaded(isFailed: false), onError: (_) => onLoaded(isFailed: true));
  }

  /// The library can send some changes one after the other, for example a pause and then the end. The session reads them
  /// together, and never while the tree changes.
  void _onChange() {
    if (_reads || _isDisposed) return;
    _reads = true;
    scheduleMicrotask(_read);
  }

  void _read() {
    _reads = false;
    final playback = _playback;
    if (_isDisposed || playback == null) return;
    final before = _seen;
    final last = position;
    final now = _seen = playback.state;
    if (_reloads) {
      if (!now.isFailed) {
        _isClear = true;
      } else if (_isClear) {
        _loads++;
        _reloads = false;
        _fail(last);
      }
    } else if (now.isFailed) {
      if (!_failed) _fail(last);
    } else {
      final wasFailed = _failed;
      if (wasFailed) {
        // The library or the app loaded the item again.
        _failed = false;
        _isRepaired = true;
        if (!now.isPlaying) _wanted = false;
      }
      if (now.isPlaying && !now.isEnded) _goesAround = false;
      if (!_running) {
        if (now.isPlaying && (wasFailed || !before.isPlaying)) {
          _onStart(playback);
        } else if (!now.isPlaying && before.isPlaying) {
          _stopped[playback] = null;
        }
      } else if (now.isEnded && _target == null) {
        // During a move, the state can have the end of before the move.
        _end(playback);
      } else if (!now.isPlaying && !_goesAround) {
        // The user, a different item, the app, or the system stopped it.
        _running = _wanted = false;
        _tell(PlaybackEvent.pause);
      }
    }
    if (!_isDisposed) notifyListeners();
  }

  /// The library started the item: after a press on play, or by itself, for example from the controls on the lock screen.
  void _onStart(MonoPlayback playback) {
    final current = _current;
    final hasOther = _hasSound && current != null && current._wanted && !identical(current._playback, playback);
    final isOld = _stopped[playback] ?? _isRepaired && hasOther;
    _isRepaired = false;
    if (isOld) {
      // The user stopped the item before it started, or started a different one after its failure.
      _wanted = false;
      return playback.pause();
    }
    _running = _wanted = _hasStarted = true;
    _quiet = false;
    _takeTurn();
    _tell(PlaybackEvent.play);
  }

  void _end(MonoPlayback playback) {
    // A library that cannot go to the start stays at the end. The item then stops.
    if (loops && !_goesAround) {
      _goesAround = true;
      _goTo(playback, Duration.zero);
      return playback.play();
    }
    final sessions = _sessionsOf(playback).where((session) => session._running).toList();
    for (final session in sessions) {
      session._running = session._wanted = false;
    }
    // Some libraries still play at the end: after the move to the start, the item would start again.
    playback.pause();
    if (returnsToStart) _goTo(playback, Duration.zero);
    for (final session in sessions) {
      session._tell(loops ? PlaybackEvent.pause : PlaybackEvent.end);
    }
  }

  void _fail(Duration last) {
    _resume = last;
    _target = null;
    _seeks++;
    _failed = true;
    _running = false;
    if (identical(_current, this)) _current = null;
    _tell(PlaybackEvent.failure);
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_playback case final playback?) _leave(playback);
    if (identical(_current, this)) _current = null;
    super.dispose();
  }
}
