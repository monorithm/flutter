import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/motion.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';

/// The sign of the selected segment. It moves to the segment [index] with [spring]. It fills the track that is around it.
class SegmentPill extends StatelessWidget {
  /// Makes the pill for a track with [count] segments of the same width.
  const SegmentPill({super.key, required this.index, required this.count, required this.spring, required this.enabled});

  /// The selected segment.
  final int index;

  /// The number of segments.
  final int count;

  /// The spring of the motion.
  final SpringDescription spring;

  /// False shows the disabled opacity.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = SegmentedControlGeometry(mono);
    final direction = Directionality.of(context);
    return IgnorePointer(
      child: SpringValue(
        value: index.toDouble(),
        spring: spring,
        builder: (context, place, pill) => CustomSingleChildLayout(
          delegate: _PillPlace(
            place: place,
            count: count,
            inset: geometry.trackInset,
            gap: geometry.segmentGap,
            direction: direction,
          ),
          child: pill,
        ),
        child: Opacity(
          opacity: enabled ? 1 : mono.opacity.disabled,
          child: DecoratedBox(
            key: const Key('segment pill'),
            decoration: BoxDecoration(
              color: mono.color.segmentPill,
              borderRadius: BorderRadius.circular(mono.radius.sm),
              boxShadow: mono.shadow.raised,
            ),
          ),
        ),
      ),
    );
  }
}

class _PillPlace extends SingleChildLayoutDelegate {
  const _PillPlace({
    required this.place,
    required this.count,
    required this.inset,
    required this.gap,
    required this.direction,
  });

  /// The index of the segment, with the fraction between two segments.
  final double place;
  final int count;
  final double inset;
  final double gap;
  final TextDirection direction;

  double _width(Size track) => (track.width - 2 * inset - (count - 1) * gap) / count;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final track = constraints.biggest;
    return BoxConstraints.tight(Size(_width(track), track.height - 2 * inset));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final start = inset + place * (childSize.width + gap);
    return Offset(direction == TextDirection.ltr ? start : size.width - start - childSize.width, inset);
  }

  @override
  bool shouldRelayout(_PillPlace oldDelegate) =>
      oldDelegate.place != place ||
      oldDelegate.count != count ||
      oldDelegate.inset != inset ||
      oldDelegate.gap != gap ||
      oldDelegate.direction != direction;
}

/// Gives the full width of the container to its child, or the width of the child where the container has no limit, for
/// example in a row.
class FillWidth extends SingleChildRenderObjectWidget {
  /// Fills the width with [child].
  const FillWidth({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFillWidth();
}

class _RenderFillWidth extends RenderProxyBox {
  static BoxConstraints _filled(BoxConstraints constraints) =>
      constraints.hasBoundedWidth ? constraints.tighten(width: constraints.maxWidth) : constraints;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      child?.getDryLayout(_filled(constraints)) ?? constraints.smallest;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      child?.getDryBaseline(_filled(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_filled(constraints), parentUsesSize: true);
    size = child.size;
  }
}
