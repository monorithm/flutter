import 'package:flutter/widgets.dart';

import 'tree_order.dart';
import 'visible_part.dart';

/// Gives the focus to [node], and scrolls it into view by the smallest distance, up or down. Flutter only scrolls down for Tab,
/// and only up for Shift and Tab. Thus Tab from the last control to the first one shows nothing.
///
/// It is the `requestFocusCallback` of each traversal policy of the package.
void showFocused(
  FocusNode node, {
  ScrollPositionAlignmentPolicy? alignmentPolicy,
  double? alignment,
  Duration? duration,
  Curve? curve,
}) {
  node.requestFocus();
  final context = node.context;
  if (context == null) return;
  // A control that is higher than its scroll view shows its start.
  Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
  Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
}

/// The sequence of Tab in a page: the reading order of Flutter, but a scroll view is one block at its place in the window.
///
/// With no blocks, a control that scrolls out at the top is above the app bar. Shift and Tab then go from the middle of the
/// content to the bar.
class PageTabOrder extends ReadingOrderTraversalPolicy {
  /// Makes the policy. Keep it in a state, because it remembers the last steps of the arrow keys.
  PageTabOrder() : super(requestFocusCallback: showFocused);

  @override
  Iterable<FocusNode> sortDescendants(Iterable<FocusNode> descendants, FocusNode currentNode) =>
      _sort([...descendants.where((node) => node == currentNode || _hasLayout(node))], null, currentNode);

  /// False for a new control in a row that a lazy list keeps out of its view. Flutter cannot sort it. The control with the focus
  /// is always in the sort: a field can get a new form out of view, for example when the window becomes small.
  static bool _hasLayout(FocusNode node) => switch (node.context?.findRenderObject()) {
    RenderBox(:final hasSize) => hasSize,
    _ => true,
  };

  List<FocusNode> _sort(List<FocusNode> nodes, ScrollableState? around, FocusNode currentNode) {
    if (nodes.length < 2) return nodes;
    final blocks = <ScrollableState, _Block>{};
    final items = <FocusNode>[];
    for (final node in nodes) {
      final view = _outermost(node, around);
      if (view == null) {
        items.add(node);
      } else {
        blocks
            .putIfAbsent(view, () {
              final block = _Block(view);
              items.add(block);
              return block;
            })
            .nodes
            .add(node);
      }
    }
    if (blocks.isEmpty) return _place(items, currentNode);
    final sorted = [
      for (final item in _place(items, currentNode))
        if (item is _Block) ..._sort(item.nodes, item.view, currentNode) else item,
    ];
    for (final block in blocks.values) {
      block.dispose();
    }
    return sorted;
  }

  /// The reading order of [items]. A row that a lazy list keeps while it is out of view has no place in the window: it goes
  /// before or after the rows that show, as in the list.
  List<FocusNode> _place(List<FocusNode> items, FocusNode currentNode) {
    final shown = {
      for (final item in items)
        if (hasPlace(item.context?.findRenderObject())) item,
    };
    final sorted = super.sortDescendants(shown, currentNode);
    if (shown.length == items.length) return sorted.toList();
    final all = inTreeOrder(items, (item) => item.context!);
    return [
      ...all.takeWhile((item) => !shown.contains(item)),
      ...sorted,
      ...all.skipWhile((item) => !shown.contains(item)).where((item) => !shown.contains(item)),
    ];
  }

  /// The scroll view of [node] that is directly in [around], or null.
  static ScrollableState? _outermost(FocusNode node, ScrollableState? around) {
    ScrollableState? result;
    var view = node.context?.findAncestorStateOfType<ScrollableState>();
    while (view != null && view != around) {
      result = view;
      view = view.context.findAncestorStateOfType<ScrollableState>();
    }
    return result;
  }
}

/// A scroll view in the sort. It stands for its controls.
class _Block extends FocusNode {
  _Block(this.view);

  final ScrollableState view;
  final List<FocusNode> nodes = [];

  @override
  BuildContext get context => view.context;

  @override
  Rect get rect {
    final box = view.context.findRenderObject()! as RenderBox;
    return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  }
}
