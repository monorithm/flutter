import 'package:flutter/widgets.dart';

import 'last_input.dart';

/// Moves the focus away from [leaving] before it goes out of the tree. Call it before the removal, for example in the action
/// that removes a chip.
///
/// - After a key, the focus goes to the next control of the same area, or to the previous one.
/// - After a press, and with no such control, it goes to the nearest [FocusHome]. It never goes to a text field, because this
///   opens the keyboard of a phone.
///
/// It does nothing when the focus is at a different place.
void keepFocusNear(BuildContext leaving) {
  final focused = FocusManager.instance.primaryFocus;
  final area = leaving.findRenderObject();
  final box = focused?.context?.findRenderObject();
  if (focused == null || area == null || box == null || !_contains(area, box)) return;
  if (LastInput.isKey) {
    final scope = focused.nearestScope;
    final order = scope == null ? const <FocusNode>[] : readingOrder(scope.traversalDescendants);
    final inside = [
      for (final node in order)
        if (node.context?.findRenderObject() case final RenderObject other) (node, _contains(area, other)),
    ];
    final last = inside.lastIndexWhere((entry) => entry.$2);
    final next =
        inside.skip(last + 1).where((entry) => !entry.$2).firstOrNull ??
        inside.take(last < 0 ? 0 : last).where((entry) => !entry.$2).lastOrNull;
    if (next != null) return next.$1.requestFocus();
  }
  FocusHome.maybeOf(leaving)?.requestFocus();
}

bool _contains(RenderObject area, RenderObject? child) {
  for (RenderObject? node = child; node != null; node = node.parent) {
    if (node == area) return true;
  }
  return false;
}

/// The nodes in the reading order: from the top to the bottom, and from the start side to the end side.
List<FocusNode> readingOrder(Iterable<FocusNode> nodes) {
  final list = nodes.where((node) => node.context != null).toList();
  if (list.length < 2) return list;
  final isRtl = Directionality.maybeOf(list.first.context!) == TextDirection.rtl;
  return list..sort((a, b) {
    final from = a.rect, to = b.rect;
    if ((from.center.dy - to.center.dy).abs() > 4) return from.center.dy.compareTo(to.center.dy);
    return isRtl ? to.center.dx.compareTo(from.center.dx) : from.center.dx.compareTo(to.center.dx);
  });
}

/// A part of the page that gets the focus when a control in it goes away, for example a set of chips or the content of a
/// page. It is not in the Tab order, and it shows no ring.
class FocusHome extends StatefulWidget {
  /// Makes a home for the focus of the controls in [child].
  const FocusHome({super.key, this.label, required this.child});

  /// The name of the part for a screen reader. With no name, the part has no semantics.
  final String? label;

  /// The content.
  final Widget child;

  /// The focus node of the nearest home, or null.
  static FocusNode? maybeOf(BuildContext context) => context.findAncestorStateOfType<_FocusHomeState>()?._node;

  @override
  State<FocusHome> createState() => _FocusHomeState();
}

class _FocusHomeState extends State<FocusHome> {
  final FocusNode _node = FocusNode(debugLabel: 'focus home', skipTraversal: true);

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Focus(focusNode: _node, includeSemantics: false, child: widget.child);
    final label = widget.label;
    return label == null ? content : Semantics(container: true, explicitChildNodes: true, label: label, child: content);
  }
}
