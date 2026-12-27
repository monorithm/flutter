import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'list_focus.dart';
import 'list_scope.dart';

/// The parts of a list that are the same for each form of it: the focus, and the space next to its rows. It has no render object,
/// thus [child] can be a box or a sliver.
class ListFrame extends StatefulWidget {
  /// Makes the frame of one list.
  const ListFrame({super.key, required this.flush, this.isNew, required this.child});

  /// True lets the plain rows go out of the list.
  final bool flush;

  /// For a lazy list: tells that no row is left from the time before the last change.
  final bool Function()? isNew;

  /// The semantics of the list with its rows.
  final Widget child;

  @override
  State<ListFrame> createState() => _ListFrameState();
}

class _ListFrameState extends State<ListFrame> {
  /// The free space at the left side and at the right side of the list. The normal places in a page or in a card have more.
  double _left = double.infinity;
  double _right = double.infinity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context);
    _measure();
  }

  @override
  void didUpdateWidget(ListFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _measure();
  }

  void _measure() {
    if (!widget.flush) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final (left, right) = _spaceAround();
      if (left != _left || right != _right) {
        setState(() {
          _left = left;
          _right = right;
        });
      }
    });
  }

  /// The space between the list and the nearest edge that cuts it: the page, or a scroll view.
  (double, double) _spaceAround() {
    final limit = ListRowGeometry(context.mono).paddingInline;
    final list = context.findRenderObject();
    final width = switch (list) {
      RenderBox(hasSize: true) => list.size.width,
      RenderSliver(:final geometry?) when geometry.visible => list.constraints.crossAxisExtent,
      _ => null,
    };
    if (width == null) return (_left, _right);
    final page = ModalRoute.of(context)?.subtreeContext?.findRenderObject();
    var (left, right) = (limit, limit);
    void cut(RenderObject by, Rect? edge) {
      if (edge == null) return;
      final rect = MatrixUtils.transformRect(list!.getTransformTo(by), Rect.fromLTWH(0, 0, width, 1));
      left = math.min(left, math.max(0, rect.left - edge.left));
      right = math.min(right, math.max(0, edge.right - rect.right));
    }

    RenderBox? box;
    var child = list!;
    for (var parent = child.parent; parent != null; parent = child.parent) {
      if (child is RenderBox) box = child;
      if (parent is RenderViewportBase && parent.axis == Axis.horizontal) {
        // The pages of a swipe. The place of a page in the swipe does not count.
        if (box != null) cut(box, Offset.zero & box.size);
        break;
      }
      cut(parent, parent.describeApproximatePaintClip(child));
      if (parent == page || parent is RenderView) {
        // A transition moves the page. Thus the edge is the one of the page.
        cut(parent, parent is RenderBox ? Offset.zero & parent.size : Offset.zero & (parent as RenderView).size);
        break;
      }
      child = parent;
    }
    // A row that a lazy list keeps out of its view has no place: each number is NaN. The last space stays.
    return left.isNaN || right.isNaN ? (_left, _right) : (left, right);
  }

  @override
  Widget build(BuildContext context) {
    final inline = ListRowGeometry(context.mono).paddingInline;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final (left, right) = (math.min(_left, inline), math.min(_right, inline));
    return ListFocus(
      isNew: widget.isNew,
      child: ListScope(
        out: widget.flush ? EdgeInsetsDirectional.only(start: isLtr ? left : right, end: isLtr ? right : left) : null,
        child: widget.child,
      ),
    );
  }
}
