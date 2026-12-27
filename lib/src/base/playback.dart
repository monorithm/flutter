import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What a [MonoPlayback] does now.
@immutable
final class MonoPlaybackState {
  /// Makes a state. The default is an item that is at its start and does not play.
  const MonoPlaybackState({
    this.isPlaying = false,
    this.isWaiting = false,
    this.isEnded = false,
    this.isFailed = false,
    this.position = Duration.zero,
    this.duration,
    this.loaded = Duration.zero,
    this.caption = '',
  });

  /// True from the start of the play to a pause, the end, or a failure. It stays true while the item waits for data.
  final bool isPlaying;

  /// True while the item waits for data, at the first load and also in the middle.
  final bool isWaiting;

  /// True when the item played to its end, until the next play or the next move.
  final bool isEnded;

  /// True when the item cannot play, until the next load.
  final bool isFailed;

  /// The current time.
  final Duration position;

  /// The length. Null: it is not known.
  final Duration? duration;

  /// The end of the loaded part. Only a video player shows it.
  final Duration loaded;

  /// The text of the captions at the current time, or an empty text. Only a video player shows it.
  final String caption;

  /// The same state with some different values.
  MonoPlaybackState copyWith({
    bool? isPlaying,
    bool? isWaiting,
    bool? isEnded,
    bool? isFailed,
    Duration? position,
    Duration? duration,
    Duration? loaded,
    String? caption,
  }) => MonoPlaybackState(
    isPlaying: isPlaying ?? this.isPlaying,
    isWaiting: isWaiting ?? this.isWaiting,
    isEnded: isEnded ?? this.isEnded,
    isFailed: isFailed ?? this.isFailed,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    loaded: loaded ?? this.loaded,
    caption: caption ?? this.caption,
  );

  @override
  bool operator ==(Object other) =>
      other is MonoPlaybackState &&
      other.isPlaying == isPlaying &&
      other.isWaiting == isWaiting &&
      other.isEnded == isEnded &&
      other.isFailed == isFailed &&
      other.position == position &&
      other.duration == duration &&
      other.loaded == loaded &&
      other.caption == caption;

  @override
  int get hashCode => Object.hash(isPlaying, isWaiting, isEnded, isFailed, position, duration, loaded, caption);
}

/// One sound item or one video that can play. This package does not decode media: the app connects its media library here.
///
/// Make a class for the library of the app. It sends the actions to the library, and it sets [state] at each change that the
/// library tells, also for a pause of the system, for example for a call. A library can tell the change some time after the
/// action.
///
/// ```dart
/// class VoiceNote extends MonoPlayback {
///   VoiceNote(this._player) {
///     _changes = _player.changes.listen((_) => _read());
///     _read();
///   }
///
///   final Player _player;
///   late final StreamSubscription<void> _changes;
///
///   void _read() => state = MonoPlaybackState(
///     // Some libraries tell that they play also at the end and after a failure.
///     isPlaying: _player.playing && !_player.completed && _player.error == null,
///     isWaiting: _player.buffering,
///     isEnded: _player.completed,
///     isFailed: _player.error != null,
///     position: _player.position,
///     duration: _player.duration,
///   );
///
///   @override
///   Future<void> load() => _player.open();
///
///   @override
///   void play() => unawaited(_player.play());
///
///   @override
///   void pause() => unawaited(_player.pause());
///
///   @override
///   Future<void> seek(Duration position) async {
///     await _player.seek(position);
///     // The state has the new time, and it is no longer at the end.
///     _read();
///   }
///
///   @override
///   void setSpeed(double speed) => unawaited(_player.setSpeed(speed));
///
///   @override
///   void dispose() {
///     unawaited(_changes.cancel());
///     unawaited(_player.close());
///     super.dispose();
///   }
/// }
/// ```
///
/// The app makes the object, and it calls [dispose] when no widget shows the item. A widget pauses its item when it goes away.
/// Two widgets can show the same object at the same time, for example a list and the page of one voice note: the item then
/// plays in the two, and it stops when the last one goes away.
///
/// The app also makes the settings of the system: the sound in the background, the controls on the lock screen, the silent
/// switch, and a pause when the headphones go out.
abstract class MonoPlayback with ChangeNotifier {
  MonoPlaybackState _state = const MonoPlaybackState();
  double _speed = 1;
  bool _isDisposed = false;
  bool _waits = false;

  /// What the item does now. A widget follows it, and it never assumes that an action was successful.
  MonoPlaybackState get state => _state;

  /// Tells a new state to the widgets.
  @protected
  set state(MonoPlaybackState next) {
    if (_isDisposed || next == _state) return;
    _state = next;
    _tell();
  }

  /// The speed: 1 is the usual one.
  ///
  /// The object keeps it. Thus it stays when the user scrolls the player away and comes back, and an app can read the speed that
  /// the user selected and set it for the next item.
  double get speed => _speed;
  set speed(double speed) {
    if (_isDisposed) return;
    final isNew = speed != _speed;
    _speed = speed;
    setSpeed(speed);
    if (isNew) _tell();
  }

  void _tell() {
    // A widget also pauses its item while the tree changes. A listener in the tree cannot build at that time.
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) return notifyListeners();
    if (_waits) return;
    _waits = true;
    scheduleMicrotask(() {
      _waits = false;
      if (!_isDisposed) notifyListeners();
    });
  }

  /// True after [dispose]. A widget then sends no more actions.
  bool get isDisposed => _isDisposed;

  /// Loads the item again after a failure. It completes when the item can go to a time. An error is a failure of the item.
  ///
  /// The app starts the first load. Before the first play, it is best to load only the length.
  Future<void> load();

  /// Starts the item at its current time. It can come before the item is loaded: the item then starts when it has data.
  void play();

  /// Stops the item at its current time.
  void pause();

  /// Goes to a time. When it completes, [state] has the new time, and it is no longer at the end.
  ///
  /// It can complete with an error, for example when the library has a time limit for a move. The widget then shows the time of
  /// [state] again. It does not give the error to the app.
  Future<void> seek(Duration position);

  /// Sends the speed to the library. Only [speed] calls it. A new load keeps the speed.
  @protected
  void setSpeed(double speed) {}

  @override
  @mustCallSuper
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// One video that can play, see [MonoPlayback].
abstract class MonoVideoPlayback extends MonoPlayback {
  double? _ratio;

  /// The width of the picture divided by its height. Null, 0, or a value that is not a number: it is not known.
  ///
  /// The player reads it each time that the app sets [state], also when the state is the same as before. When the app does not
  /// set the state, call `notifyListeners()` for a new ratio.
  double? get aspectRatio;

  @override
  set state(MonoPlaybackState next) {
    final isNew = next != state;
    super.state = next;
    // With no listener, no player shows the picture. The library of the app is possibly not there at that time.
    if (_isDisposed || !hasListeners) return;
    final ratio = aspectRatio;
    final known = ratio != null && ratio.isFinite && ratio > 0 ? ratio : null;
    final isTurned = known != _ratio;
    _ratio = known;
    if (isTurned && !isNew) _tell();
  }

  /// The picture of the video, for example a `Texture`. It fills the space that it gets, and it has no controls.
  ///
  /// Two places never show it at the same time. When the video goes to the full screen, it goes out of the page.
  Widget buildPicture(BuildContext context);

  /// Sets the sound off or on.
  void setMuted(bool muted); // ignore: avoid_positional_boolean_parameters

  /// Sets the captions on or off. The text comes in [MonoPlaybackState.caption]. Load them only after they are on.
  void setCaptions(bool on) {} // ignore: avoid_positional_boolean_parameters
}
