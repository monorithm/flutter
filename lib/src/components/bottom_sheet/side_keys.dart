import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The keys of a side sheet and of the page next to it.
///
/// Each of the two has its own focus scope. Tab goes from the last control of the one to the first control of the other one.
/// Escape closes the sheet, also when the page has the focus.
final class SideKeys {
  /// Makes the keys for the scope [page] and the scope of [sheet].
  SideKeys({required this.page, required this.sheet, required this.isActive, required this.onEscape});

  /// The scope of the page that opened the sheet.
  final FocusScopeNode page;

  /// Gives the scope of the sheet.
  final FocusScopeNode? Function() sheet;

  /// False while a different route is above the sheet.
  final bool Function() isActive;

  /// Closes the sheet.
  final VoidCallback onEscape;

  TraversalEdgeBehavior? _before;

  /// Starts to listen, or listens again after a change.
  void start() {
    if (_before == null) {
      _before = page.traversalEdgeBehavior;
      FocusManager.instance.addLateKeyEventHandler(_onKey);
    }
    page.traversalEdgeBehavior = TraversalEdgeBehavior.stop;
  }

  /// Stops to listen.
  void stop() {
    if (_before case final before?) {
      page.traversalEdgeBehavior = before;
      _before = null;
      FocusManager.instance.removeLateKeyEventHandler(_onKey);
    }
  }

  // Only a key that no control used comes here.
  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent || !isActive()) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus;
    final isInPage = _isIn(page, focused);
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || !isInPage) return KeyEventResult.ignored;
      onEscape();
      return KeyEventResult.handled;
    }
    final keys = HardwareKeyboard.instance;
    if (event.logicalKey != LogicalKeyboardKey.tab ||
        keys.isControlPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed ||
        !(isInPage || _isIn(sheet(), focused))) {
      return KeyEventResult.ignored;
    }
    final here = isInPage ? page : sheet();
    final there = isInPage ? sheet() : page;
    final next = _edge(there, first: !keys.isShiftPressed) ?? _edge(here, first: !keys.isShiftPressed);
    if (next == null) return KeyEventResult.ignored;
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(next);
    return KeyEventResult.handled;
  }

  static bool _isIn(FocusScopeNode? scope, FocusNode? node) =>
      scope != null && node != null && (node == scope || node.ancestors.contains(scope));

  static FocusNode? _edge(FocusScopeNode? scope, {required bool first}) {
    if (scope?.context == null) return null;
    final policy = FocusTraversalGroup.maybeOfNode(scope!) ?? ReadingOrderTraversalPolicy();
    final node = first
        ? policy.findFirstFocus(scope, ignoreCurrentFocus: true)
        : policy.findLastFocus(scope, ignoreCurrentFocus: true);
    return node == scope ? null : node;
  }
}
