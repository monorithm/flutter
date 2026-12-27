import 'package:flutter/widgets.dart';

import 'last_input.dart';
import 'roving.dart';

/// Moves the focus away from [leaving] before it goes out of the tree. Call it before the removal, for example in the action
/// that removes a chip.
///
/// - After a key, the focus goes to the nearest item of the same `RovingGroup`, else to the next control of the page, else to
///   the previous one. The page scrolls until this control shows.
/// - After a press, and with no such control, it goes to the nearest [FocusHome]. It never goes to a text field, because this
///   opens the keyboard of a phone.
///
/// It does nothing when the focus is at a different place.
void keepFocusNear(BuildContext leaving) {
  final focused = FocusManager.instance.primaryFocus;
  final area = leaving.findRenderObject();
  final box = focused?.context?.findRenderObject();
  if (focused == null || area == null || box == null || !isInside(area, box)) return;
  if (LastInput.isKey) {
    if (focusNearestItem(leaving)) return;
    final scope = focused.nearestScope;
    // The control with the focus is in the list also when it is not a Tab stop, because its place is the start.
    final order = readingOrder({...?scope?.traversalDescendants, focused});
    bool stays(FocusNode node) =>
        node.canRequestFocus && !isInside(area, node.context?.findRenderObject()) && !_isAround(node, focused);
    final from = order.indexOf(focused);
    final next = order.skip(from + 1).where(stays).firstOrNull ?? order.take(from).where(stays).lastOrNull;
    if (next != null) return FocusTraversalPolicy.defaultTraversalRequestFocusCallback(next);
  }
  final home = FocusHome.maybeOf(leaving);
  home == null ? focused.unfocus() : home.requestFocus();
}

bool _isAround(FocusNode node, FocusNode focused) => focused.ancestors.contains(node);

/// The nodes in the reading order: from the top to the bottom, and from the start side to the end side.
List<FocusNode> readingOrder(Iterable<FocusNode> nodes) {
  final list = nodes.where((node) => node.context != null).toList();
  if (list.length < 2) return list;
  return inReadingOrder(
    list,
    (node) => node.rect,
    direction: Directionality.maybeOf(list.first.context!) ?? TextDirection.ltr,
  );
}

/// A part of the page that gets the focus when a control in it goes away, for example a set of chips or the content of a
/// page. It is not in the Tab order, and it shows no ring.
class FocusHome extends StatefulWidget {
  /// Makes a home for the focus of the controls in [child].
  const FocusHome({super.key, this.focusNode, this.label, required this.child});

  /// A node of the parent. It must have `skipTraversal: true`. Null makes one.
  final FocusNode? focusNode;

  /// The name of the part for a screen reader. With no name, the part has no semantics.
  final String? label;

  /// The content.
  final Widget child;

  /// The focus node of the nearest home, or null.
  static FocusNode? maybeOf(BuildContext context) => context.findAncestorStateOfType<_FocusHomeState>()?._focus;

  @override
  State<FocusHome> createState() => _FocusHomeState();
}

class _FocusHomeState extends State<FocusHome> {
  late final FocusNode _node = FocusNode(debugLabel: 'focus home', skipTraversal: true);

  FocusNode get _focus => widget.focusNode ?? _node;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Focus(focusNode: _focus, includeSemantics: false, child: widget.child);
    final label = widget.label;
    return label == null ? content : Semantics(container: true, explicitChildNodes: true, label: label, child: content);
  }
}
