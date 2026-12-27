import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';
import 'motion.dart';

/// Scrolls the page until the widget of [context] shows between the top edge and the bars at the bottom edge.
///
/// A widget that shows already does not move, unless [alignment] is set: 0.5 brings it to the middle of the scroll view. A
/// widget that is higher than the free space shows its top edge. With [animate] false, the page goes there at once, for
/// example in each frame in which the on-screen keyboard opens.
Future<void> bringIntoView(BuildContext context, {double? alignment, double margin = 16, bool animate = true}) async {
  final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
  final target = context.findRenderObject();
  if (scrollable == null || target is! RenderBox || !target.hasSize) return;
  final position = scrollable.position;
  if (!position.hasPixels || !position.hasContentDimensions) return;
  final view = scrollable.context.findRenderObject()! as RenderBox;
  // The outermost viewport below the scroll view: a horizontal list can be between it and the widget.
  RenderAbstractViewport? viewport;
  for (RenderObject? node = target; node != null && node != view; node = node.parent) {
    if (node case final RenderAbstractViewport found) viewport = found;
  }
  if (viewport == null) return;
  // The offsets come from the layout and not from the place on the screen. Thus a second call in the same frame gives the
  // same place, and a header that stays at the top edge does not cover the widget.
  final leading = viewport.getOffsetToReveal(target, 0).offset;
  final trailing = viewport.getOffsetToReveal(target, 1).offset;
  final height = view.size.height;
  final isReversed = axisDirectionIsReversed(position.axisDirection);
  final top = isReversed ? position.pixels - trailing : leading - position.pixels;
  final bottom = height + (isReversed ? position.pixels - leading : trailing - position.pixels);
  final free = height - BottomEdge.coveredOf(context, view);
  final double move;
  if (alignment != null) {
    move = (top + bottom) / 2 - free * alignment;
  } else if (target.size.height + 2 * margin > free) {
    // The user can be at the end of a high field, thus a field whose top edge is above the view stays.
    if (top <= margin && bottom > margin) return;
    move = top - margin;
  } else if (top < margin) {
    move = top - margin;
  } else if (bottom > free - margin) {
    move = bottom - free + margin;
  } else {
    return;
  }
  // A list that starts at the bottom edge has its positions in the opposite direction.
  final along = isReversed ? -move : move;
  final to = (position.pixels + along).clamp(position.minScrollExtent, position.maxScrollExtent);
  if ((to - position.pixels).abs() < 1) return;
  if (!animate || reducedMotionOf(context)) {
    position.jumpTo(to);
  } else {
    await position.animateTo(
      to,
      duration: travelTime(context.mono, to - position.pixels),
      curve: context.mono.easing.easeInOut,
    );
  }
}
