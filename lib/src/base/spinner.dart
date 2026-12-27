import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// The sign of an action in progress. It shows after 400 ms, and one turn takes one second. With reduced motion, it does not
/// turn: its opacity changes.
///
/// It has no semantics. The control tells its busy state in words.
class Spinner extends StatefulWidget {
  /// Makes a spinner in the color of the text around it.
  const Spinner({super.key, this.size, this.color, this.stroke = 2, this.delayed = true, this.onShown});

  /// The size. The default is the icon size of the density.
  final double? size;

  /// The color. The default is the color of the text at this place.
  final Color? color;

  /// The width of the line.
  final double stroke;

  /// False shows the spinner at once, for example after a wait that the parent already did.
  final bool delayed;

  /// Called when the spinner shows after its delay.
  final VoidCallback? onShown;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with TickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _wait = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  bool? _reduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = context.mono.duration;
    final reduced = reducedMotionOf(context);
    if (_reduced == null) {
      if (widget.delayed) {
        _wait
          ..duration = duration.spinnerDelay
          ..forward().whenComplete(() {
            if (!mounted) return;
            setState(() {});
            widget.onShown?.call();
          });
      } else {
        _wait.value = 1;
      }
    }
    if (_reduced == reduced) return;
    _reduced = reduced;
    _turn
      ..duration = reduced ? duration.pulse : duration.spin
      ..repeat();
  }

  @override
  void dispose() {
    _turn.dispose();
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final size = widget.size ?? mono.size.icon;
    if (_wait.value < 1) return SizedBox.square(dimension: size);
    final color = widget.color ?? DefaultTextStyle.of(context).style.color ?? mono.color.fg;
    final low = mono.opacity.pulse;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _turn,
          child: CustomPaint(size: Size.square(size), painter: _SpinnerPainter(color, widget.stroke)),
          builder: (context, child) => _reduced!
              ? Opacity(opacity: low + (1 - low) * (2 * _turn.value - 1).abs(), child: child)
              : Transform.rotate(angle: 2 * math.pi * _turn.value, child: child),
        ),
      ),
    );
  }
}

class _SpinnerPainter extends CustomPainter {
  const _SpinnerPainter(this.color, this.stroke);

  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    // The ring has the size of the other icons: a radius of 6.5 in a grid of 16.
    final box = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide * 6.5 / 16);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(box, 0, 2 * math.pi, false, paint..color = color.withValues(alpha: color.a * 0.3))
      ..drawArc(box, -math.pi / 2, math.pi / 2, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_SpinnerPainter oldDelegate) => oldDelegate.color != color || oldDelegate.stroke != stroke;
}
