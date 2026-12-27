import 'dart:async';

import 'package:flutter/foundation.dart';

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
/// One item with sound plays at a time. When a session starts, the session that played before stops and keeps its time.
class PlaybackSession extends ChangeNotifier {
  /// Makes a session with no item. [onEvent] never comes while the tree changes.
  PlaybackSession({required this.onEvent, this.returnsToStart = false, this.loops = false, this._hasSound = true});

  /// Tells the app what occurred.
  final void Function(PlaybackEvent event) onEvent;

  /// True: at its end, the item goes back to its start. False: it stays at its end.
  final bool returnsToStart;

  /// True: the item starts again at its end, and it tells no end.
  final bool loops;

  static PlaybackSession? _current;

  /// Stops the item that plays with sound, for example when a recording starts.
  static void stopCurrent() => _current?.pause();

  MonoPlayback? _playback;
  MonoPlaybackState _seen = const MonoPlaybackState();
  Duration? _given;

  /// The user pressed play, or the item plays.
  bool _wanted = false;

  /// The item plays: the app got [PlaybackEvent.play], and it gets an end or a pause.
  bool _running = false;
  bool _failed = false;
  bool _reloads = false;

  /// During a new load: the state is no longer the old failure.
  bool _isClear = false;

  /// The user stopped the wait.
  bool _quiet = false;

  /// The time of a move that is not complete.
  Duration? _target;
  Duration _resume = Duration.zero;
  int _seeks = 0;
  int _loads = 0;
  double _speed = 1;
  bool _hasSound;
  bool _reads = false;
  bool _isDisposed = false;

  /// The item. Null: the app does not have it now, for example because it asks for the address.
  MonoPlayback? get playback => _playback;

  /// Changes the item. It does not call the listeners.
  set playback(MonoPlayback? next) {
    final old = _playback;
    if (identical(old, next)) return;
    if (old != null) {
      _stop(old);
      _wanted = false;
    }
    _playback = next;
    _loads++;
    _seeks++;
    _target = null;
    _resume = Duration.zero;
    _reloads = _quiet = false;
    _seen = next?.state ?? const MonoPlaybackState();
    _failed = _seen.isFailed;
    if (next == null) return;
    next.addListener(_onChange);
    if (_speed != 1) next.setSpeed(_speed);
    if (_wanted && !_failed) {
      // The user pressed play before the app had the item.
      next.play();
    } else if (_seen.isPlaying) {
      _wanted = _running = true;
      scheduleMicrotask(_takeTurn);
    }
  }

  /// Leaves [old]: a widget no longer shows it.
  void _stop(MonoPlayback old) {
    old.removeListener(_onChange);
    final wasRunning = _running;
    _running = false;
    if ((wasRunning || _wanted) && !old.isDisposed) old.pause();
    if (identical(_current, this)) _current = null;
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

  /// The speed.
  double get speed => _speed;
  set speed(double speed) {
    if (_speed == speed) return;
    _speed = speed;
    _playback?.setSpeed(speed);
    notifyListeners();
  }

  /// False for a video with no sound. It does not stop a different item, and a different item does not stop it.
  set hasSound(bool hasSound) {
    if (_hasSound == hasSound) return;
    _hasSound = hasSound;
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
    if (before != null && !identical(before, this)) before.pause();
  }

  /// Plays or pauses the item.
  void toggle() => _wanted ? pause() : play();

  /// Starts the item, also from its end. With no item, it starts when the app gives it.
  void play() {
    if (_failed) return;
    final wasEnded = isEnded;
    _wanted = true;
    _quiet = false;
    _takeTurn();
    final playback = _playback;
    // A new load starts the item at its end.
    if (playback != null && !_reloads) {
      if (wasEnded) _goTo(playback, Duration.zero);
      playback.play();
    }
    notifyListeners();
  }

  /// Stops the item at its time, or the wait for it.
  void pause() {
    _wanted = false;
    _quiet = true;
    final playback = _playback;
    if (playback != null && !playback.isDisposed) playback.pause();
    notifyListeners();
  }

  /// Goes to a time. An item that plays and goes to its end is at its end, as after the last sound.
  void seek(Duration to) {
    final playback = _playback;
    final length = duration;
    if (playback == null || length == null || _failed || _reloads) return;
    final time = to.isNegative
        ? Duration.zero
        : to > length
        ? length
        : to;
    _goTo(playback, time);
    if (_running && time == length) _end(playback);
    notifyListeners();
  }

  void _goTo(MonoPlayback playback, Duration time) {
    final move = ++_seeks;
    _target = time;
    unawaited(
      playback.seek(time).whenComplete(() {
        if (_isDisposed || move != _seeks) return;
        _target = null;
        _seen = playback.state.copyWith(isPlaying: _seen.isPlaying);
        notifyListeners();
        _onChange();
      }),
    );
  }

  /// Loads the item again after a failure, and goes to the last time. It starts only if the user pressed play before.
  void retry() {
    final playback = _playback;
    if (!_failed || playback == null) return;
    final load = ++_loads;
    final resume = _resume;
    _failed = false;
    _reloads = true;
    _isClear = _quiet = false;
    _target = resume;
    notifyListeners();
    void onLoaded({required bool isFailed}) {
      if (_isDisposed || load != _loads) return;
      _reloads = false;
      if (isFailed || playback.state.isFailed) {
        _fail(resume);
      } else {
        // A library can keep its state of before the failure.
        _seen = playback.state.copyWith(isPlaying: false);
        _target = null;
        if (_speed != 1) playback.setSpeed(_speed);
        if (resume > Duration.zero) _goTo(playback, resume);
        if (_wanted) {
          _takeTurn();
          playback.play();
        }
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
      _failed = false;
      // During a move, the state can have the end of before the move.
      if (_running && now.isEnded && _target == null) {
        _end(playback);
      } else if (!_running && now.isPlaying && !before.isPlaying) {
        _running = _wanted = true;
        _takeTurn();
        _tell(PlaybackEvent.play);
      } else if (_running && !now.isPlaying) {
        // The user, a different item, the app, or the system stopped it.
        _running = _wanted = false;
        _tell(PlaybackEvent.pause);
      }
    }
    if (!_isDisposed) notifyListeners();
  }

  void _end(MonoPlayback playback) {
    if (loops) {
      _goTo(playback, Duration.zero);
      return playback.play();
    }
    _running = _wanted = false;
    if (playback.state.isPlaying) playback.pause();
    if (returnsToStart) _goTo(playback, Duration.zero);
    _tell(PlaybackEvent.end);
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
    if (_playback case final playback?) _stop(playback);
    if (identical(_current, this)) _current = null;
    super.dispose();
  }
}
