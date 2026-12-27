import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'feedback.g.dart';
import 'haptic_output.dart';
import 'moments.dart';
import 'sound_output.dart';

final Stopwatch _watch = Stopwatch()..start();

/// The time of the haptics and the sounds. A test can replace it.
@visibleForTesting
FeedbackClock feedbackClock = _elapsed;

Duration _elapsed() => _watch.elapsed;

/// Sets the time of the device again.
@visibleForTesting
void resetFeedbackClock() => feedbackClock = _elapsed;

/// Starts the haptic and the sound of each moment of the components below it.
///
/// `MonoApp` and `MonoRoot` have one, around all their pages. Below a different one, only the inner one starts them, with the
/// options of the two: each option can only remove an output. With no [soundPlayer], the inner one has the player of the outer
/// one. The options of the device always win.
///
/// - The haptics are for the app of a phone or of a tablet. A page in a browser has none. They stop while the app is not in
///   front.
/// - The sounds need the [soundPlayer] of the app. They stop on a phone while the app is not in front, because the
///   notifications of the system then have their own sound. On a desktop, they also play while a different window is in
///   front.
class MonoFeedbackOutput extends StatefulWidget {
  /// Starts the haptics and the sounds of the moments in [child].
  const MonoFeedbackOutput({
    super.key,
    this.haptics = true,
    this.sound = MonoSoundLevel.alerts,
    this.soundPlayer,
    this.isRecording = false,
    required this.child,
  });

  /// False is the option of the user for no haptics.
  final bool haptics;

  /// The option of the user for the sounds.
  final MonoSoundLevel sound;

  /// Plays the sounds. With null, the app has no sounds. Keep one object: a new player loads all the sounds again.
  final MonoSoundPlayer? soundPlayer;

  /// True while the microphone or the camera of the app records, and in a call: no haptic and no sound starts.
  ///
  /// `MonoAudioRecorder` does not need it. It stops the sounds itself, and its haptics stay: the finger must feel the point where
  /// a release cancels.
  final bool isRecording;

  /// The widgets that emit the moments.
  final Widget child;

  @override
  State<MonoFeedbackOutput> createState() => _MonoFeedbackOutputState();
}

/// The last moment that had its output. An outer widget gets the same object after an inner one.
MonoMomentEvent? _played;

class _MonoFeedbackOutputState extends State<MonoFeedbackOutput> with WidgetsBindingObserver {
  final HapticOutput _haptics = HapticOutput(() => feedbackClock());
  final SoundOutput _sounds = SoundOutput(() => feedbackClock());

  OutputScope? _outer;

  bool get _hasHaptics => widget.haptics && (_outer?.haptics ?? true);
  bool get _isRecording => widget.isRecording || (_outer?.isRecording ?? false);
  MonoSoundPlayer? get _player => widget.soundPlayer ?? _outer?.player;
  MonoSoundLevel get _level {
    final outer = _outer?.sound ?? widget.sound;
    return outer.index < widget.sound.index ? outer : widget.sound;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FeedbackQuiet.instance.addListener(_update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _outer = context.dependOnInheritedWidgetOfExactType<OutputScope>();
    _update();
  }

  @override
  void didUpdateWidget(MonoFeedbackOutput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _update();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FeedbackQuiet.instance.removeListener(_update);
    _haptics.stopRing();
    _sounds.dispose();
    super.dispose();
  }

  void _update() {
    final state = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    final isPhone = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.android || TargetPlatform.fuchsia => true,
      TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => false,
    };
    final isVisible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    final quiet = FeedbackQuiet.instance;
    _haptics
      ..isOn = _hasHaptics && !_isRecording && !quiet.stopsHaptics
      ..isInFront = state == AppLifecycleState.resumed;
    _sounds.update(
      player: _player,
      level: _level,
      isQuiet: _isRecording || quiet.stopsSounds || (isPhone && !isVisible),
    );
  }

  void _play(MonoMomentEvent event) {
    if (identical(event, _played)) return;
    _played = event;
    if (event.moment == MonoMoment.ring && event.variant == 'off') {
      _haptics.stopRing();
      return _sounds.stopRing();
    }
    final (:haptic, :sound) = _outputOf(event.moment, event.variant);
    if (haptic != null) _haptics.play(haptic);
    if (sound != null) _sounds.play(sound);
  }

  @override
  Widget build(BuildContext context) => OutputScope(
    haptics: _hasHaptics,
    sound: _level,
    player: _player,
    isRecording: _isRecording,
    play: _play,
    child: MonoFeedback(onMoment: _play, child: widget.child),
  );
}

/// The haptic and the sound of the design for [moment].
({HapticPattern? haptic, FeedbackSound? sound}) _outputOf(MonoMoment moment, String? variant) {
  final output = momentOutputs[moment]!;
  return (haptic: variant == 'off' ? output.hapticOff ?? output.haptic : output.haptic, sound: output.sound);
}

/// The options of an output, for the outputs below it and for [MonoFeedback.outputOf].
class OutputScope extends InheritedWidget {
  /// Gives the options to [child].
  const OutputScope({
    super.key,
    required this.haptics,
    required this.sound,
    required this.player,
    required this.isRecording,
    required this.play,
    required super.child,
  });

  /// The options of the output and of the outputs above it.
  final bool haptics;

  /// The option for the sounds.
  final MonoSoundLevel sound;

  /// The player.
  final MonoSoundPlayer? player;

  /// True stops all.
  final bool isRecording;

  /// The function of the output that gets the moments.
  final MonoMomentHandler play;

  /// The nearest options.
  static OutputScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OutputScope>();

  /// The names of the haptic and of the sound that [moment] plays with these options.
  ({String? haptic, String? sound}) namesOf(MonoMoment moment, String? variant) {
    final (haptic: pattern, sound: tone) = _outputOf(moment, variant);
    final hasPattern = pattern != null && haptics && !isRecording && hasHaptic(pattern);
    final hasTone = tone != null && player != null && !isRecording && sound.plays(tone);
    return (haptic: hasPattern ? pattern.name : null, sound: hasTone ? tone.name : null);
  }

  @override
  bool updateShouldNotify(OutputScope oldWidget) =>
      haptics != oldWidget.haptics ||
      sound != oldWidget.sound ||
      player != oldWidget.player ||
      isRecording != oldWidget.isRecording;
}

/// The parts of the package that need silence, for example the recorder and a video that plays with its sound.
class FeedbackQuiet extends ChangeNotifier {
  FeedbackQuiet._();

  /// The one list of the app.
  static final FeedbackQuiet instance = FeedbackQuiet._();

  final Map<Object, bool> _owners = {};

  /// True while no sound can start.
  bool get stopsSounds => _owners.isNotEmpty;

  /// True while no haptic can start.
  bool get stopsHaptics => _owners.containsValue(true);

  /// Stops the sounds until [release] with the same [owner]. With [haptics], it also stops the haptics: a microphone records
  /// the noise of the motor, and the picture of a camera shakes.
  void hold(Object owner, {bool haptics = false}) {
    if (_owners[owner] == haptics) return;
    _owners[owner] = haptics;
    notifyListeners();
  }

  /// Ends the silence of [owner].
  void release(Object owner) {
    if (_owners.remove(owner) != null) notifyListeners();
  }
}
