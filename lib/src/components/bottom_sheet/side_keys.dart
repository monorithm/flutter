import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/tab_order.dart';

/// The keys of a side sheet and of the page next to it.
///
/// Each of the two has its own focus scope. Tab goes from the last control of the one to the first control of the other one.
/// Escape closes the sheet, also when the page has the focus.
final class SideKeys {
  /// Makes the keys for the scope of [page] and the scope of [sheet].
  SideKeys({required this.page, required this.sheet, required this.isActive, required this.onEscape});

  /// Gives the scope of the full page next to the sheet. In an app shell, each destination has one more scope in it.
  final FocusScopeNode? Function() page;

  /// Gives the scope of the sheet.
  final FocusScopeNode? Function() sheet;

  /// False while a different route is above the sheet.
  final bool Function() isActive;

  /// Closes the sheet.
  final VoidCallback onEscape;

  bool _isOn = false;

  /// Starts to listen.
  void start() {
    if (_isOn) return;
    _isOn = true;
    FocusManager.instance
      ..addEarlyKeyEventHandler(_beforeControls)
      ..addLateKeyEventHandler(_afterControls);
  }

  /// Stops to listen.
  void stop() {
    if (!_isOn) return;
    _isOn = false;
    FocusManager.instance
      ..removeEarlyKeyEventHandler(_beforeControls)
      ..removeLateKeyEventHandler(_afterControls);
  }

  /// A page starts again after its last control. While its last control gets Tab, it does not: then the key comes to
  /// [_afterControls]. A control that uses Tab itself, for example a list in a text editor, gets the key as before.
  KeyEventResult _beforeControls(KeyEvent event) {
    final focused = FocusManager.instance.primaryFocus;
    final scope = focused?.nearestScope;
    if (focused == null || scope == null || !_isTab(event) || !isActive()) return KeyEventResult.ignored;
    final page = this.page();
    if (_isIn(page, focused) && _isAtEdge(page!, focused, isLast: !HardwareKeyboard.instance.isShiftPressed)) {
      final before = scope.traversalEdgeBehavior;
      scope.traversalEdgeBehavior = TraversalEdgeBehavior.stop;
      scheduleMicrotask(() => scope.traversalEdgeBehavior = before);
    }
    return KeyEventResult.ignored;
  }

  // Only a key that no control used comes here.
  KeyEventResult _afterControls(KeyEvent event) {
    if (event is KeyUpEvent || !isActive()) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus;
    final page = this.page(), sheet = this.sheet();
    final isInPage = _isIn(page, focused);
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || !isInPage) return KeyEventResult.ignored;
      onEscape();
      return KeyEventResult.handled;
    }
    if (!_isTab(event) || !(isInPage || _isIn(sheet, focused))) return KeyEventResult.ignored;
    final (here, there) = isInPage ? (page, sheet) : (sheet, page);
    final isLast = HardwareKeyboard.instance.isShiftPressed;
    final next = _edge(there, isLast: isLast) ?? _edge(here, isLast: isLast);
    if (next == null) return KeyEventResult.ignored;
    _goTo(next);
    return KeyEventResult.handled;
  }

  static bool _isTab(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    return event is! KeyUpEvent &&
        event.logicalKey == LogicalKeyboardKey.tab &&
        !keys.isControlPressed &&
        !keys.isAltPressed &&
        !keys.isMetaPressed;
  }

  static bool _isIn(FocusScopeNode? scope, FocusNode? node) =>
      scope != null && node != null && (node == scope || node.ancestors.contains(scope));

  /// True when no control of [page] comes after [focused], or before it with [isLast] false.
  static bool _isAtEdge(FocusScopeNode page, FocusNode focused, {required bool isLast}) {
    final edge = _edge(page, isLast: isLast);
    // The page itself has the focus: it is before its first control.
    final isBefore = !isLast && focused.skipTraversal && focused.nearestScope == page;
    return edge == null || edge == focused || isBefore;
  }

  /// The first or the last control of [area] in the Tab sequence, or null with no control.
  static FocusNode? _edge(FocusScopeNode? area, {required bool isLast}) {
    if (area?.context == null) return null;
    for (var scope = area!; ;) {
      final policy = FocusTraversalGroup.maybeOfNode(scope) ?? ReadingOrderTraversalPolicy();
      final node = isLast
          ? policy.findLastFocus(scope, ignoreCurrentFocus: true)
          : policy.findFirstFocus(scope, ignoreCurrentFocus: true);
      if (node is! FocusScopeNode) return node;
      if (node == scope) break;
      scope = node;
    }
    // The part at the edge has no control, for example a destination with only a text.
    final controls = readingOrder(area.traversalDescendants.where((node) => node is! FocusScopeNode).toSet());
    return isLast ? controls.lastOrNull : controls.firstOrNull;
  }

  /// Gives the focus to [node]. As with each Tab, the scopes that lose the focus forget their last control. Else Tab comes back
  /// to that control, and it does not go to the ones before it.
  static void _goTo(FocusNode node) {
    final around = {...node.ancestors};
    var last = FocusManager.instance.primaryFocus;
    while (last != null && last.enclosingScope != null && !around.contains(last.enclosingScope)) {
      last.unfocus();
      last = last.enclosingScope;
    }
    showFocused(node);
  }
}
