import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/tab_order.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'list_scope.dart';

/// The parts of a list that are the same for each form of it: the focus, and the space next to its rows. It has no render object,
/// thus [child] can be a box or a sliver.
class ListFrame extends StatefulWidget {
  /// Makes the frame of one list.
  const ListFrame({super.key, required this.flush, required this.child});

  /// True lets the plain rows go out of the list.
  final bool flush;

  /// The semantics of the list with its rows.
  final Widget child;

  @override
  State<ListFrame> createState() => _ListFrameState();
}

class _ListFrameState extends State<ListFrame> {
  final PageTabOrder _tabOrder = PageTabOrder();

  /// The free space at the left side and at the right side of the list. The normal places in a page or in a card have more.
  double _left = double.infinity;
  double _right = double.infinity;
  bool _isScrollingBack = false;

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
    return (left, right);
  }

  /// Tab, when the row with the focus is out of sight in a lazy list: the list first scrolls back to it. Flutter has no place for
  /// such a row, and it would go to the row at the top.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.tab ||
        keys.isControlPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (_isScrollingBack) return KeyEventResult.handled;
    final focused = FocusManager.instance.primaryFocus;
    final row = _lazyRowOf(focused?.context?.findRenderObject());
    if (row == null || !_isAway(row)) return KeyEventResult.ignored;
    _isScrollingBack = true;
    final isBack = keys.isShiftPressed;
    _scrollTo(row, () {
      _isScrollingBack = false;
      if (focused!.hasPrimaryFocus) isBack ? focused.previousFocus() : focused.nextFocus();
    });
    return KeyEventResult.handled;
  }

  static RenderBox? _lazyRowOf(RenderObject? place) {
    for (var part = place; part != null; part = part.parent) {
      if (part is RenderBox && part.parentData is SliverMultiBoxAdaptorParentData) return part;
    }
    return null;
  }

  static bool _isAway(RenderBox row) => (row.parentData! as SliverMultiBoxAdaptorParentData).keptAlive;

  /// Scrolls until the list has a place for [row], and then calls [then]. The heights of the rows between are not known, thus it
  /// can need more than one step.
  void _scrollTo(RenderBox row, VoidCallback then, [int steps = 5]) {
    final position = Scrollable.maybeOf(context)?.position;
    if (!mounted || !row.attached || !_isAway(row) || position == null || steps == 0) return then();
    position.jumpTo(_offsetOf(row).clamp(position.minScrollExtent, position.maxScrollExtent));
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _scrollTo(row, then, steps - 1))
      ..ensureVisualUpdate();
  }

  static double _offsetOf(RenderBox row) {
    final viewport = RenderAbstractViewport.of(row);
    final list = row.parent! as RenderSliverMultiBoxAdaptor;
    final near = list.firstChild;
    if (near == null || list.childScrollOffset(near) == null) return viewport.getOffsetToReveal(list, 0).offset;
    var height = 0.0;
    var count = 0;
    for (RenderBox? child = near; child != null; child = list.childAfter(child)) {
      height += child.size.height;
      count++;
    }
    final rows = list.indexOf(row) - list.indexOf(near);
    return viewport.getOffsetToReveal(near, 0).offset + rows * height / count;
  }

  @override
  Widget build(BuildContext context) {
    final inline = ListRowGeometry(context.mono).paddingInline;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final (left, right) = (math.min(_left, inline), math.min(_right, inline));
    return FocusHome(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: FocusTraversalGroup(
          policy: _tabOrder,
          child: FirstNewRow(
            child: ListScope(
              out: widget.flush
                  ? EdgeInsetsDirectional.only(start: isLtr ? left : right, end: isLtr ? right : left)
                  : null,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
