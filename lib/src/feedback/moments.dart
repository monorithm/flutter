import 'package:flutter/widgets.dart';

import 'feedback.g.dart';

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
/// A component emits a moment, and it never starts a haptic or a sound. [MonoFeedbackOutput] does it for the app. Two feedback widgets, one in the other, each get
/// the moment, the inner one first.
class MonoFeedback extends StatelessWidget {
  /// Calls [onMoment] for each moment of the components in [child].
  const MonoFeedback({super.key, this.onMoment, this.silent = false, required this.child});

  /// Gets each moment.
  final MonoMomentHandler? onMoment;

  /// True stops the moments: no handler above gets them.
  final bool silent;

  /// The widgets that emit the moments.
  final Widget child;

  /// Emits a moment of the app itself, for example [MonoMoment.launch] at its start, or [MonoMoment.ring] for a call. The
  /// variant `off` stops the ring. A component emits its own moments.
  static void emit(BuildContext context, MonoMoment moment, {String? variant, String source = 'app'}) =>
      emitMoment(context, moment, variant: variant, source: source);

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
    onMoment?.call(event);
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
void emitMoment(BuildContext context, MonoMoment moment, {String? variant, required String source}) {
  context.getInheritedWidgetOfExactType<_FeedbackScope>()?.emit(
    MonoMomentEvent(moment, variant: variant, source: source),
  );
}
