import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'last_input.dart';
import 'roving.dart';
import 'tab_order.dart';
import 'visible_part.dart';

/// True when the user goes from control to control, with a keyboard or with a screen reader. The focus then goes to a different
/// control when its control goes away.
///
/// It is false after a press with a pointer. The focus then goes to a part of the page, because the user did not select the
/// different control: the next Space scrolls the page, and it does not press this control.
bool get goesByControls =>
    LastInput.isKey || WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.accessibleNavigation;

/// Moves the focus away from [leaving] before it goes out of the tree. Call it before the removal, for example in the action
/// that removes a chip.
///
/// - With a keyboard or a screen reader, the focus goes to the nearest item of the same `RovingGroup`, else to the next control
///   of the page, else to the previous one. The page scrolls until this control shows.
/// - After a press, and with no such control, it goes to the nearest [FocusHome]. It never goes to a text field, because this
///   opens the keyboard of a phone.
///
/// It does nothing when the focus is at a different place.
void keepFocusNear(BuildContext leaving) {
  final focused = FocusManager.instance.primaryFocus;
  final area = leaving.findRenderObject();
  final box = focused?.context?.findRenderObject();
  if (focused == null || area == null || box == null || !isInside(area, box)) return;
  if (goesByControls) {
    if (focusNearestItem(leaving)) return;
    final scope = focused.nearestScope;
    // The control with the focus is in the list also when it is not a Tab stop, because its place is the start.
    final order = readingOrder({...?scope?.traversalDescendants, focused});
    bool stays(FocusNode node) =>
        node.canRequestFocus && !isInside(area, node.context?.findRenderObject()) && !_isAround(node, focused);
    final next = nearestNode(order, focused, stays);
    if (next != null) return showFocused(next);
  }
  final home = FocusHome.maybeOf(leaving);
  home == null ? focused.unfocus() : home.requestFocus();
}

bool _isAround(FocusNode node, FocusNode focused) => focused.ancestors.contains(node);

/// Gives the focus to [scope] and to no control in it. The scope also forgets its last control: Flutter does not give the focus
/// back to it, and the next Tab goes to the first control.
void leaveControls(FocusScopeNode scope) {
  var last = lastFocused(scope);
  // A scope forgets only a control with the focus.
  last.requestFocus();
  for (; last != scope; last = last.enclosingScope!) {
    last.unfocus();
  }
  scope.requestScopeFocus();
}

/// The control in [scope] that had the focus last, or a scope that has no such control.
FocusNode lastFocused(FocusScopeNode scope) {
  FocusNode last = scope;
  for (var next = scope.focusedChild; next != null; next = next is FocusScopeNode ? next.focusedChild : null) {
    last = next;
  }
  return last;
}

/// True when [node] can have the focus, and no parent hides its widget. An `Offstage` with no `Visibility` hides the widget, but
/// it does not keep the focus out.
bool isFocusable(FocusNode node) {
  final context = node.context;
  if (context == null || !context.mounted || !node.canRequestFocus) return false;
  return !isOffstage(context);
}

/// True when an `Offstage` hides the widget of [context].
bool isOffstage(BuildContext context) {
  for (var box = context.findRenderObject(); box != null; box = box.parent) {
    if (box is RenderOffstage && box.offstage) return true;
  }
  return false;
}

/// Each key that is down does nothing more until the user releases it. Call it when the focus goes to a control that the user did
/// not select: the key then does not operate this control.
void ignoreHeldKeys() {
  final held = HardwareKeyboard.instance.logicalKeysPressed;
  late final OnKeyEventCallback handler;
  handler = (event) {
    if (!held.contains(event.logicalKey)) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    FocusManager.instance.removeEarlyKeyEventHandler(handler);
    return KeyEventResult.ignored;
  };
  if (held.isNotEmpty) FocusManager.instance.addEarlyKeyEventHandler(handler);
}

/// The first node of [order] after [from] that [accepts] permits, else the last one before it, or null.
FocusNode? nearestNode(List<FocusNode> order, FocusNode from, bool Function(FocusNode node) accepts) {
  final index = order.indexOf(from);
  if (index < 0) return null;
  return order.skip(index + 1).where(accepts).firstOrNull ?? order.take(index).where(accepts).lastOrNull;
}

/// The nodes in the reading order: from the top to the bottom, and from the start side to the end side. A control in a row that
/// a lazy list keeps out of its view has no place, thus it is not in the result.
List<FocusNode> readingOrder(Iterable<FocusNode> nodes) {
  final list = nodes.where((node) => hasPlace(node.context?.findRenderObject())).toList();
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

  /// The focus nodes of the homes around [context], from the nearest one to the page.
  static List<FocusNode> allOf(BuildContext context) {
    final homes = <FocusNode>[];
    context.visitAncestorElements((element) {
      if (element case StatefulElement(state: final _FocusHomeState home)) homes.add(home._focus);
      return true;
    });
    return homes;
  }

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
