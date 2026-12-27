import 'package:flutter/rendering.dart';

/// True when [object] has a place in the window. It has none before its first layout, and in a row that a lazy list keeps while
/// the row is out of view: each number of its place is then NaN.
bool hasPlace(RenderObject? object) =>
    object != null &&
    object.attached &&
    (object is! RenderBox || object.hasSize) &&
    MatrixUtils.transformPoint(object.getTransformTo(null), Offset.zero).isFinite;

/// The part of [box] that shows, in its own coordinates. Each scroll view and each clip around it, and the window, can cut it.
/// It is [Rect.zero] when nothing shows.
///
/// It reads the last layout. Call it before a change, and not in the middle of a layout.
Rect visiblePartOf(RenderBox box) {
  if (!box.attached || !box.hasSize) return Rect.zero;
  var visible = Offset.zero & box.size;
  // From the coordinates of the box to the ones of the part around it.
  var way = Matrix4.identity();
  RenderObject node = box;
  while (true) {
    final above = node.parent;
    if (above == null || above is RenderView) break;
    final step = Matrix4.identity();
    above.applyPaintTransform(node, step);
    visible = MatrixUtils.transformRect(step, visible);
    way = step..multiply(way);
    final clip = above.describeApproximatePaintClip(node);
    if (clip != null) visible = visible.intersect(clip);
    // A list gives a row that it only keeps a transform of zero, and each number is then NaN: it is not larger than zero.
    if (!(visible.width > 0 && visible.height > 0)) return Rect.zero;
    node = above;
  }
  if (node is RenderBox) visible = visible.intersect(Offset.zero & node.size);
  if (!(visible.width > 0 && visible.height > 0)) return Rect.zero;
  return MatrixUtils.inverseTransformRect(way, visible);
}
