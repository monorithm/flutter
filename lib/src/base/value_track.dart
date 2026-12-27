import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import 'motion.dart';

/// The bar of a value from 0 to 1, for a progress and a meter. The fill grows from the start side with `spring.control`.
///
/// It has no semantics: the component tells its name and its value.
class ValueTrack extends StatefulWidget {
  /// Fills [value] of the track. Null: the amount is not known, and the fill moves across the track in a loop.
  const ValueTrack({super.key, required this.value, this.fill, this.track, this.height, this.jumpsBack = false});

  /// The part that is full, from 0 to 1.
  final double? value;

  /// The color of the fill. The default is `color.accent`.
  final Color? fill;

  /// The color of the track. The default is `color.selected`.
  final Color? track;

  /// The height. The default is 6 px.
  final double? height;

  /// True: a smaller value shows with no motion.
  final bool jumpsBack;

  @override
  State<ValueTrack> createState() => _ValueTrackState();
}

class _ValueTrackState extends State<ValueTrack> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  bool? _reduced;

  /// A new number starts the bar again at its value.
  int _start = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(ValueTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.value;
    final now = widget.value;
    if (widget.jumpsBack && before != null && now != null && now < before) _start++;
    _run();
  }

  void _run() {
    if (widget.value != null) {
      _reduced = null;
      return _loop.stop();
    }
    final reduced = reducedMotionOf(context);
    if (_reduced == reduced) return;
    _reduced = reduced;
    _loop
      ..duration = reduced ? context.mono.duration.pulse : context.mono.duration.shimmer
      ..repeat();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final value = widget.value;
    final fill = widget.fill ?? mono.color.accent;
    final track = widget.track ?? mono.color.selected;
    final direction = Directionality.of(context);
    Widget paint(double from, double to, Color fill) =>
        CustomPaint(painter: _TrackPainter(from, to, fill, track, direction), size: Size.infinite);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height ?? ProgressGeometry(mono).trackHeight,
          width: double.infinity,
          child: value != null
              ? SpringValue(
                  key: ValueKey(_start),
                  value: value.clamp(0, 1),
                  spring: mono.spring.control,
                  builder: (context, value, _) => paint(0, value.clamp(0, 1), fill),
                )
              : AnimatedBuilder(
                  animation: _loop,
                  builder: (context, _) {
                    if (!_reduced!) return paint(2 * _loop.value - 1, 2 * _loop.value, fill);
                    // With reduced motion, the full bar changes its opacity, as the spinner does.
                    final low = mono.opacity.pulse;
                    final opacity = low + (1 - low) * (2 * _loop.value - 1).abs();
                    return paint(0, 1, fill.withValues(alpha: fill.a * opacity));
                  },
                ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.from, this.to, this.fill, this.track, this.direction);

  /// The start and the end of the fill, as a part of the track. They can be out of the track.
  final double from;
  final double to;
  final Color fill;
  final Color track;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & size, radius))
      ..drawRect(Offset.zero & size, Paint()..color = track);
    final start = size.width * from;
    final end = size.width * to;
    final bar = direction == TextDirection.ltr
        ? Rect.fromLTRB(start, 0, end, size.height)
        : Rect.fromLTRB(size.width - end, 0, size.width - start, size.height);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(bar, radius), Paint()..color = fill)
      ..restore();
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) =>
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.fill != fill ||
      oldDelegate.track != track ||
      oldDelegate.direction != direction;
}
