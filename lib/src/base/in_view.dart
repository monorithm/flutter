import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';
import 'motion.dart';

/// Scrolls the page until the widget of [context] shows between the top edge and the bars at the bottom edge.
///
/// A widget that shows already does not move, unless [alignment] is set: 0.5 brings it to the middle of the scroll view.
Future<void> bringIntoView(BuildContext context, {double? alignment, double margin = 16}) async {
  final scrollable = Scrollable.maybeOf(context);
  final target = context.findRenderObject();
  if (scrollable == null || target is! RenderBox || !target.hasSize) return;
  final position = scrollable.position;
  final view = scrollable.context.findRenderObject()! as RenderBox;
  final box = target.localToGlobal(Offset.zero, ancestor: view) & target.size;
  final covered = BottomEdge.coveredOf(context, view);
  final free = view.size.height - covered;
  final double move;
  if (alignment != null) {
    move = box.center.dy - free * alignment;
  } else if (box.top < margin || box.height + 2 * margin > free) {
    move = box.top - margin;
  } else if (box.bottom > free - margin) {
    move = box.bottom - free + margin;
  } else {
    return;
  }
  final to = (position.pixels + move).clamp(position.minScrollExtent, position.maxScrollExtent);
  if ((to - position.pixels).abs() < 1) return;
  if (reducedMotionOf(context)) {
    position.jumpTo(to);
  } else {
    await position.animateTo(
      to,
      duration: travelTime(context.mono, to - position.pixels),
      curve: context.mono.easing.easeInOut,
    );
  }
}
