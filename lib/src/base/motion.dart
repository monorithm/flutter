import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';

// The rules of motion:
// - Reduced motion removes each movement and each scale. A fade and a change of color stay.
// - A controller with the normal behavior plays at 5 % of its time when the system turns animations off. Thus each
//   controller of the package has AnimationBehavior.preserve, and the widget asks reducedMotionOf.
// - Do not use AnimatedOpacity, AnimatedContainer, or AnimatedSwitcher: they have the normal behavior. Use the widgets of
//   this file.

/// True when nothing must move at [context].
bool reducedMotionOf(BuildContext context) => MonoTheme.reducedMotionOf(context);

/// The time of a transition from its [travel], the largest movement of one edge in logical pixels: 150 ms with no travel,
/// and 38 ms more for each doubling of the travel, with a maximum.
///
/// [expressive] is only for a rare and important moment. A spring replaces this rule after a drag.
Duration travelTime(MonoTokens mono, double travel, {bool expressive = false}) {
  final timing = mono.timing;
  final distance = travel.isNaN ? 0.0 : travel.abs();
  final time =
      (timing.base.inMicroseconds + timing.step.inMicroseconds * math.log(1 + distance / timing.unit) / math.ln2) *
      (expressive ? timing.expressiveFactor : 1);
  final limit = (expressive ? timing.expressiveMax : timing.max).inMicroseconds;
  return Duration(milliseconds: (math.min(limit, time) / 1000).round());
}

/// Moves [controller] to [target] with [spring]. The velocity of a motion that did not end stays.
///
/// The controller must be unbounded. With reduced motion, set the value of the controller and do not call this function.
TickerFuture springTo(
  AnimationController controller,
  double target,
  SpringDescription spring, {
  double? velocity,
  double precision = 0.005,
}) => controller.animateWith(
  SpringSimulation(
    spring,
    controller.value,
    target,
    velocity ?? controller.velocity,
    snapToEnd: true,
    tolerance: Tolerance(distance: precision, velocity: precision * 100),
  ),
);

/// True when the time of an animation runs at [context]. It does not run in a part of the page that a parent hides. A popover of
/// this part can stay above the page: a new value then shows at once.
bool timeRunsAt(BuildContext context) => TickerMode.getValuesNotifier(context).value.enabled;

/// A value that goes to [value] with a spring. A new target keeps the velocity. With reduced motion, the value changes at
/// once.
class SpringValue extends StatefulWidget {
  /// Animates [value] with [spring].
  const SpringValue({
    super.key,
    required this.value,
    required this.spring,
    this.precision = 0.005,
    this.animate = true,
    this.onEnd,
    required this.builder,
    this.child,
  });

  /// The target.
  final double value;

  /// A spring of the tokens, for example `context.mono.spring.control`.
  final SpringDescription spring;

  /// The distance to the target at which the motion ends. The default is correct for a value from 0 to 1.
  final double precision;

  /// False sets a new value at once, for example while a finger moves it.
  final bool animate;

  /// Called when the value is at its target, never during a build. A new target in the middle of the motion does not call it.
  final VoidCallback? onEnd;

  /// Builds the widget for the value of this frame.
  final ValueWidgetBuilder<double> builder;

  /// A part that does not change with the value.
  final Widget? child;

  @override
  State<SpringValue> createState() => _SpringValueState();
}

class _SpringValueState extends State<SpringValue> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The user turns on reduced motion in the middle of a motion.
    if (reducedMotionOf(context) && _controller.isAnimating) _jump();
  }

  void _jump() {
    _controller.value = widget.value;
    if (widget.onEnd == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onEnd?.call();
    });
  }

  @override
  void didUpdateWidget(SpringValue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (!widget.animate || reducedMotionOf(context) || !timeRunsAt(context)) {
      _jump();
    } else {
      springTo(
        _controller,
        widget.value,
        widget.spring,
        precision: widget.precision,
      ).whenComplete(() => widget.onEnd?.call());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => widget.builder(context, _controller.value, child),
    child: widget.child,
  );
}

/// The color between two colors, as a browser calculates it: each color counts with its opacity.
///
/// [Color.lerp] does not look at the opacity. A dark fill that comes from nothing then gets light in the middle, when the start
/// is a light color with no opacity.
Color? mixColor(Color? a, Color? b, double t) {
  if (a == null || b == null) return Color.lerp(a, b, t);
  final opacity = (a.a + (b.a - a.a) * t).clamp(0.0, 1.0);
  if (opacity == 0) return Color.lerp(a, b, t);
  return Color.lerp(a, b, b.a * t / opacity)!.withValues(alpha: opacity);
}

/// The box between two boxes, with [mixColor] for its fill and its border.
BoxDecoration? mixBox(BoxDecoration? a, BoxDecoration? b, double t) => BoxDecoration.lerp(
  a,
  b,
  t,
)?.copyWith(color: mixColor(a?.color, b?.color, t), border: _mixBorder(a?.border, b?.border, t));

BoxBorder? _mixBorder(BoxBorder? a, BoxBorder? b, double t) {
  // A side with no line has a color that nobody sees.
  Color colorOf(BorderSide side) => side.style == BorderStyle.none ? side.color.withValues(alpha: 0) : side.color;
  BorderSide side(BorderSide a, BorderSide b) =>
      BorderSide.lerp(a, b, t).copyWith(color: mixColor(colorOf(a), colorOf(b), t));
  return switch ((a, b)) {
    (final Border a, final Border b) => Border(
      top: side(a.top, b.top),
      right: side(a.right, b.right),
      bottom: side(a.bottom, b.bottom),
      left: side(a.left, b.left),
    ),
    (final BorderDirectional a, final BorderDirectional b) => BorderDirectional(
      top: side(a.top, b.top),
      start: side(a.start, b.start),
      end: side(a.end, b.end),
      bottom: side(a.bottom, b.bottom),
    ),
    _ => BoxBorder.lerp(a, b, t),
  };
}

/// A value that changes over a time. It also plays when the system turns animations off, because a fade and a change of
/// color stay. Use it only for a fade, a color, a border, or a shadow.
class Smooth<T> extends StatefulWidget {
  /// Animates [value].
  const Smooth({
    super.key,
    required this.value,
    required this.lerp,
    this.duration,
    this.curve,
    required this.builder,
    this.child,
  });

  /// The target.
  final T value;

  /// The value between two values, for example [mixColor].
  final T? Function(T? a, T? b, double t) lerp;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The curve. The default is `easing.standard`.
  final Curve? curve;

  /// Builds the widget for the value of this frame.
  final ValueWidgetBuilder<T> builder;

  /// A part that does not change with the value.
  final Widget? child;

  @override
  State<Smooth<T>> createState() => _SmoothState<T>();
}

class _SmoothState<T> extends State<Smooth<T>> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  late T _from = widget.value;

  T get _now {
    if (_controller.value >= 1) return widget.value;
    final curve = widget.curve ?? context.mono.easing.standard;
    return widget.lerp(_from, widget.value, curve.transform(_controller.value)) ?? widget.value;
  }

  @override
  void didUpdateWidget(Smooth<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (!timeRunsAt(context)) {
      _controller.value = 1;
      return;
    }
    if (_controller.value >= 1) {
      _from = oldWidget.value;
    } else {
      final curve = oldWidget.curve ?? context.mono.easing.standard;
      _from = widget.lerp(_from, oldWidget.value, curve.transform(_controller.value)) ?? oldWidget.value;
    }
    _controller
      ..duration = widget.duration ?? context.mono.duration.fast
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => widget.builder(context, _now, child),
    child: widget.child,
  );
}

/// An opacity that changes over a time, also with reduced motion.
class SmoothOpacity extends StatelessWidget {
  /// Fades [child] to [opacity].
  const SmoothOpacity({
    super.key,
    required this.opacity,
    this.duration,
    this.curve,
    this.keepsSemantics = false,
    required this.child,
  });

  /// The target, from 0 to 1.
  final double opacity;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The curve. The default is `easing.standard`.
  final Curve? curve;

  /// True: a screen reader also finds [child] when nobody can see it, for example controls that hide after a time.
  final bool keepsSemantics;

  /// The widget that fades.
  final Widget child;

  @override
  Widget build(BuildContext context) => Smooth<double>(
    value: opacity,
    lerp: (a, b, t) => a! + (b! - a) * t,
    duration: duration,
    curve: curve,
    builder: (context, value, child) =>
        Opacity(opacity: value.clamp(0, 1), alwaysIncludeSemantics: keepsSemantics, child: child),
    child: child,
  );
}

/// A box whose fill, border, radius, and shadow change over a time, also with reduced motion.
class SmoothBox extends StatelessWidget {
  /// Changes to [decoration].
  const SmoothBox({
    super.key,
    required this.decoration,
    this.position = DecorationPosition.background,
    this.duration,
    this.curve,
    this.child,
  });

  /// The target.
  final BoxDecoration decoration;

  /// Below or above [child].
  final DecorationPosition position;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The curve. The default is `easing.standard`.
  final Curve? curve;

  /// The content.
  final Widget? child;

  @override
  Widget build(BuildContext context) => Smooth<BoxDecoration>(
    value: decoration,
    lerp: mixBox,
    duration: duration,
    curve: curve,
    builder: (context, value, child) => DecoratedBox(decoration: value, position: position, child: child),
    child: child,
  );
}
