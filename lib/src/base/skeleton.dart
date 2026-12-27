import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// The region of content that loads. All shapes in it have one shimmer, which stops after 5 seconds.
///
/// The shapes have no semantics. The region tells the loading in words, one time.
class SkeletonRegion extends StatefulWidget {
  /// Makes a region with [label], for example "Loading the orders".
  const SkeletonRegion({super.key, required this.label, required this.child});

  /// The status for a screen reader. An empty text gives no status.
  final String label;

  /// The shapes.
  final Widget child;

  @override
  State<SkeletonRegion> createState() => _SkeletonRegionState();
}

class _SkeletonRegionState extends State<SkeletonRegion> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = context.mono.duration;
    _clock.duration = duration.shimmer;
    if (reducedMotionOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat(count: duration.shimmerLimit.inMicroseconds ~/ duration.shimmer.inMicroseconds);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: widget.label.isNotEmpty,
    label: widget.label,
    child: ExcludeSemantics(
      child: _Shimmer(clock: _clock, child: widget.child),
    ),
  );
}

class _Shimmer extends InheritedWidget {
  const _Shimmer({required this.clock, required super.child});

  final Animation<double> clock;

  @override
  bool updateShouldNotify(_Shimmer oldWidget) => clock != oldWidget.clock;
}

/// One shape of content that loads.
class SkeletonShape extends StatelessWidget {
  /// Makes a shape. With no [height], the shape is as high as its parent.
  const SkeletonShape({super.key, this.width, this.height, this.radius});

  /// The width.
  final double? width;

  /// The height.
  final double? height;

  /// The radius. The default is `radius.sm`.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final clock = context.dependOnInheritedWidgetOfExactType<_Shimmer>()?.clock;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius ?? mono.radius.sm),
          child: CustomPaint(
            painter: _ShapePainter(mono.color.selected, mono.color.skeletonShimmer, clock, Directionality.of(context)),
            child: SizedBox(width: width, height: height),
          ),
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.color, this.light, this.clock, this.direction) : super(repaint: clock);

  final Color color;
  final Color light;
  final Animation<double>? clock;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = color);
    final time = clock?.value ?? 0;
    if (time <= 0 || time >= 1) return;
    final way = direction == TextDirection.ltr ? time : 1 - time;
    final band = Rect.fromLTWH(size.width * (2 * way - 1), 0, size.width, size.height);
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)])
            .createShader(band),
    );
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.light != light ||
      oldDelegate.clock != clock ||
      oldDelegate.direction != direction;
}
