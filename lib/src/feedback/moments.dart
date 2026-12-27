import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'feedback.g.dart';
import 'feedback_output.dart';

export 'feedback_output.dart' show MonoFeedbackOutput;
export 'sound_output.dart' show MonoPlayingSound, MonoSoundLevel, MonoSoundPlayer;

/// One moment that a component emits.
@immutable
final class MonoMomentEvent {
  /// Makes the event.
  const MonoMomentEvent(this.moment, {this.variant, required this.source});

  /// What occurs, for example a press or an error.
  final MonoMoment moment;

  /// The variant, for example `on` or `off` for [MonoMoment.toggle].
  final String? variant;

  /// The id of the contract of the component, for example `button`.
  final String source;

  @override
  bool operator ==(Object other) =>
      other is MonoMomentEvent && other.moment == moment && other.variant == variant && other.source == source;

  @override
  int get hashCode => Object.hash(moment, variant, source);

  @override
  String toString() => [source, moment.name, ?variant].join(' ');
}

/// Gets each moment of the components.
typedef MonoMomentHandler = void Function(MonoMomentEvent event);

/// Gives the moments of the components below it to the app.
///
/// A component emits a moment, and it never starts a haptic or a sound. [MonoFeedbackOutput] does it for the app. Two feedback
/// widgets, one in the other, each get the moment, the inner one first.
class MonoFeedback extends StatelessWidget {
  /// Calls [onMoment] for each moment of the components in [child].
  const MonoFeedback({super.key, this.onMoment, this.silent = false, required this.child});

  /// Gets each moment. It can call `setState`: a moment of a build comes after the frame. An error in it does not stop the
  /// component.
  final MonoMomentHandler? onMoment;

  /// True stops the moments: no handler above gets them.
  final bool silent;

  /// The widgets that emit the moments.
  final Widget child;

  /// Emits a moment of the app itself, for example [MonoMoment.launch] at its start, or [MonoMoment.ring] for a call. The
  /// variant `off` stops the ring. A component emits its own moments.
  ///
  /// [context] must be below `MonoApp`, `MonoRoot`, or a [MonoFeedback], for example the context of the first page.
  static void emit(BuildContext context, MonoMoment moment, {String? variant, String source = 'app'}) {
    assert(
      context.getInheritedWidgetOfExactType<_FeedbackScope>() != null,
      'MonoFeedback.emit has a context above MonoApp, thus nothing gets the moment ${moment.name}. Use a context below '
      'MonoApp, for example the context of the first page.',
    );
    emitMoment(context, moment, variant: variant, source: source);
  }

  /// The names of the haptic and of the sound that [moment] plays at [context], for example for a page with the options of the
  /// user. A name is null when the design has none, when the device has none, and when an option stops it. The widget of [context]
  /// builds again after a change of an option.
  ///
  /// It does not know a short silence: two moments one directly after the other, a video with its sound, and an app that is not in
  /// front. The sound of [MonoMoment.launch] plays one time after each start of the app.
  static ({String? haptic, String? sound}) outputOf(BuildContext context, MonoMoment moment, {String? variant}) {
    final output = OutputScope.maybeOf(context);
    var scope = context.dependOnInheritedWidgetOfExactType<_FeedbackScope>();
    while (scope != null && scope.onMoment != output?.play) {
      scope = scope.silent ? null : scope.above;
    }
    return output == null || scope == null ? (haptic: null, sound: null) : output.namesOf(moment, variant);
  }

  @override
  Widget build(BuildContext context) => _FeedbackScope(
    onMoment: onMoment,
    silent: silent,
    above: context.dependOnInheritedWidgetOfExactType<_FeedbackScope>(),
    child: child,
  );
}

class _FeedbackScope extends InheritedTheme {
  const _FeedbackScope({required this.onMoment, required this.silent, required this.above, required super.child});

  final MonoMomentHandler? onMoment;
  final bool silent;
  final _FeedbackScope? above;

  void emit(MonoMomentEvent event) {
    try {
      onMoment?.call(event);
    } on Object catch (error, stack) {
      // A defect in the statistics of an app must not stop the action of its button.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'monorithm_ui',
          context: ErrorDescription('while onMoment got $event'),
        ),
      );
    }
    if (!silent) above?.emit(event);
  }

  @override
  Widget wrap(BuildContext context, Widget child) =>
      _FeedbackScope(onMoment: onMoment, silent: silent, above: above, child: child);

  @override
  bool updateShouldNotify(_FeedbackScope oldWidget) =>
      onMoment != oldWidget.onMoment || silent != oldWidget.silent || above != oldWidget.above;
}

/// Emits [moment] from the component [source]. This is the only way to a haptic and to a sound.
///
/// Call it one time, at the time that the contract names, for example at the release of a press.
void emitMoment(BuildContext context, MonoMoment moment, {String? variant, required String source}) =>
    momentsAt(context)(MonoMomentEvent(moment, variant: variant, source: source));

/// The function that gives the moments of a component at [context] to the app. A component that goes out of the tree gets it before
/// that, for example for the moment close of an open menu that the app removes.
MonoMomentHandler momentsAt(BuildContext context) {
  final scope = context.getInheritedWidgetOfExactType<_FeedbackScope>();
  return (event) {
    if (scope == null) return;
    // A field can get its error during a build, and no handler can call setState then.
    final scheduler = SchedulerBinding.instance;
    scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks
        ? scheduler.addPostFrameCallback((_) => scope.emit(event))
        : scope.emit(event);
  };
}
