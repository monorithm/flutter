import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'announcer.dart';
import 'motion.dart';
import 'tells_when_shown.dart';
import 'text_style.dart';

/// The region of content that loads. All shapes in it have one shimmer.
///
/// - The shimmer stops after 5 seconds, and a status text shows at the center. The size of the region does not change.
/// - A screen reader does not read the shapes. The region has the name [label], and the announcer tells it one time.
/// - A region in a region, for example a card in a group of cards that loads, has no shimmer, name, or status of its own.
class SkeletonRegion extends StatelessWidget {
  /// Makes a region with [label], for example "Loading the orders".
  const SkeletonRegion({super.key, required this.label, this.status, required this.child});

  /// The name of the content that loads. An empty text gives no name and no status.
  final String label;

  /// The status text after the shimmer. The default is [label]. An empty text shows none.
  final String? status;

  /// The shapes.
  final Widget child;

  @override
  Widget build(BuildContext context) => context.getInheritedWidgetOfExactType<_Shimmer>() == null
      ? _Region(label: label, status: status ?? label, child: child)
      : child;
}

class _Region extends StatefulWidget {
  const _Region({required this.label, required this.status, required this.child});

  final String label;
  final String status;
  final Widget child;

  @override
  State<_Region> createState() => _RegionState();
}

class _RegionState extends State<_Region> with SingleTickerProviderStateMixin, TellsWhenShown {
  /// Goes one time from 0 to 1 in the time limit of the shimmer. It also runs with reduced motion, for the status text.
  late final AnimationController _clock =
      AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        setState(() {});
        if (widget.status != widget.label) announce(context, widget.status);
      });

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) whenShown(_tell);
    _started = true;
    _run();
  }

  void _tell() => announce(context, widget.label);

  /// With reduced motion and with no status text, there is nothing to measure.
  void _run() {
    if (_clock.duration != null || (widget.status.isEmpty && reducedMotionOf(context))) return;
    _clock
      ..duration = context.mono.duration.shimmerLimit
      ..forward();
  }

  @override
  void didUpdateWidget(_Region oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label) whenShown(_tell);
    _run();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shapes = _Shimmer(
      clock: _clock,
      moves: !_clock.isCompleted && !reducedMotionOf(context),
      // One layer for all shapes, because they change in the same frame.
      child: RepaintBoundary(child: widget.child),
    );
    final content = ExcludeSemantics(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          shapes,
          if (_clock.isCompleted && widget.status.isNotEmpty)
            Positioned.fill(child: IgnorePointer(child: _Status(widget.status))),
        ],
      ),
    );
    return widget.label.isEmpty ? content : Semantics(container: true, label: widget.label, child: content);
  }
}

/// The status text on the shapes. It does not go over the content next to a small region.
class _Status extends StatelessWidget {
  const _Status(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final mono = context.mono;
      // The limits are 4 rem and 6 rem: they grow with the text size of the user.
      final rem = 16 * textFactorOf(context);
      if (box.maxWidth <= 6 * rem) return const SizedBox.shrink();
      final style = textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted);
      final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
      final space = box.maxHeight - 2 * mono.space.x1;
      // The lines that the region has space for. A screen reader gets the full text.
      final lines = switch (box.maxHeight) {
        double.infinity => null,
        final height when height <= 4 * rem => 1,
        _ => math.max(1, space ~/ line),
      };
      return Center(
        child: DecoratedBox(
          // On a shape, the muted text has a contrast of less than 4.5 in the light theme.
          decoration: BoxDecoration(color: mono.color.surface, borderRadius: BorderRadius.circular(mono.radius.sm)),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: mono.space.x2, vertical: mono.space.x1),
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: lines,
              overflow: lines == null ? null : TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
      );
    },
  );
}

class _Shimmer extends InheritedWidget {
  const _Shimmer({required this.clock, required this.moves, required super.child});

  final Animation<double> clock;
  final bool moves;

  @override
  bool updateShouldNotify(_Shimmer oldWidget) => clock != oldWidget.clock || moves != oldWidget.moves;
}

/// One shape of content that loads.
class SkeletonShape extends StatelessWidget {
  /// Makes a shape. With no [width] or no [height], the shape fills its parent.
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
    final shimmer = context.dependOnInheritedWidgetOfExactType<_Shimmer>();
    return ExcludeSemantics(
      child: LimitedBox(
        maxWidth: width ?? 0,
        maxHeight: height ?? 0,
        child: ConstrainedBox(
          constraints: BoxConstraints.tightFor(width: width ?? double.infinity, height: height ?? double.infinity),
          child: CustomPaint(
            painter: _ShapePainter(
              color: mono.color.selected,
              light: mono.color.skeletonShimmer,
              radius: radius ?? mono.radius.sm,
              clock: shimmer != null && shimmer.moves ? shimmer.clock : null,
              loops: mono.duration.shimmerLimit.inMicroseconds / mono.duration.shimmer.inMicroseconds,
              direction: Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter({
    required this.color,
    required this.light,
    required this.radius,
    required this.clock,
    required this.loops,
    required this.direction,
  }) : super(repaint: clock);

  final Color color;
  final Color light;
  final double radius;
  final Animation<double>? clock;

  /// The number of times that the shimmer goes across the shape while [clock] goes from 0 to 1.
  final double loops;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).scaleRadii();
    canvas.drawRRect(shape, Paint()..color = color);
    final time = clock?.value ?? 0;
    if (time <= 0 || time >= 1) return;
    final part = time * loops % 1;
    final way = direction == TextDirection.ltr ? part : 1 - part;
    final band = Rect.fromLTWH(size.width * (2 * way - 1), 0, size.width, size.height);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)])
            .createShader(band),
    );
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.light != light ||
      oldDelegate.radius != radius ||
      oldDelegate.clock != clock ||
      oldDelegate.direction != direction;
}
