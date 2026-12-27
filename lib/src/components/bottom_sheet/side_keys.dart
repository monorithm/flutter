import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/tab_order.dart';
import '../../base/tab_steps.dart';
import '../../base/written_text.dart';

/// The keys of a side sheet and of the page next to it.
///
/// Each of the two has its own focus scope. Tab goes from the last control of the one to the first control of the other one.
/// Escape closes the sheet, also when the page has the focus.
///
/// The keys come here from the actions in the page and in the sheet, see [SideActions] and [step]. A page of a different route can
/// have no such actions. Its keys come here after its controls.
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

  /// The open side sheets of all windows.
  static final List<SideKeys> _open = [];

  /// The keys for the control with the focus: it is in the top side sheet of a window, or in the page next to it. Else null.
  static SideKeys? get _ofFocus {
    final focused = FocusManager.instance.primaryFocus;
    return _open
        .where((keys) => keys.isActive() && (_isIn(keys.page(), focused) || _isIn(keys.sheet(), focused)))
        .lastOrNull;
  }

  /// True while the user holds a key.
  bool _isHeld = false;

  /// Starts to listen.
  void start() {
    if (_open.contains(this)) return;
    _open.add(this);
    FocusManager.instance
      ..addEarlyKeyEventHandler(_beforeControls)
      ..addLateKeyEventHandler(_afterControls);
  }

  /// Stops to listen.
  void stop() {
    if (!_open.remove(this)) return;
    FocusManager.instance
      ..removeEarlyKeyEventHandler(_beforeControls)
      ..removeLateKeyEventHandler(_afterControls);
  }

  /// A step of Tab in the page or in the sheet, for a [TabSteps] around it.
  static bool step({required bool isForward, required bool Function() goOn}) {
    final keys = _ofFocus;
    keys?._stopAtEdge(isForward: isForward);
    return goOn() || (keys?._cross(isForward: isForward) ?? false);
  }

  /// Escape in the page. A key that the user holds closed a different surface.
  static void escape() {
    final keys = _ofFocus;
    if (keys != null && !keys._isHeld && !WrittenText.isForMethod) keys.onEscape();
  }

  KeyEventResult _beforeControls(KeyEvent event) {
    _isHeld = event is KeyRepeatEvent;
    if (_isTab(event) && isActive()) _stopAtEdge(isForward: !HardwareKeyboard.instance.isShiftPressed);
    return KeyEventResult.ignored;
  }

  /// A page starts again after its last control. For a step from its last control, it does not: the focus then goes to the sheet.
  /// A control that uses Tab itself, for example a list in a text editor, gets the key as before.
  void _stopAtEdge({required bool isForward}) {
    final focused = FocusManager.instance.primaryFocus;
    final scope = focused?.nearestScope;
    final page = this.page();
    if (focused == null || scope == null || !_isIn(page, focused)) return;
    if (!_isAtEdge(page!, focused, isLast: isForward)) return;
    final before = scope.traversalEdgeBehavior;
    if (before == TraversalEdgeBehavior.stop) return;
    scope.traversalEdgeBehavior = TraversalEdgeBehavior.stop;
    scheduleMicrotask(() => scope.traversalEdgeBehavior = before);
  }

  /// Moves the focus from the page to the sheet, or back, or to the other end of the same one. False: no control is there.
  bool _cross({required bool isForward}) {
    final focused = FocusManager.instance.primaryFocus;
    final page = this.page(), sheet = this.sheet();
    final (here, there) = _isIn(page, focused) ? (page, sheet) : (sheet, page);
    if (!_isIn(here, focused)) return false;
    final next = _edge(there, isLast: !isForward) ?? _edge(here, isLast: !isForward);
    if (next == null) return false;
    _goTo(next, from: [focused, _lastFocused(there)]);
    return true;
  }

  /// Gets the keys that no control used. On macOS, it also gets each key of a text field, before the input method.
  KeyEventResult _afterControls(KeyEvent event) {
    if (event is KeyUpEvent || !isActive() || WrittenText.isForMethod) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus;
    final text = WrittenText.of(focused);
    final page = this.page(), isInPage = _isIn(page, focused);
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      // The key comes back as an intent when a surface around the text uses it.
      final isUsed =
          text != null && (Actions.maybeFind<DismissIntent>(text.context)?.isEnabled(const DismissIntent()) ?? false);
      if (event is! KeyDownEvent || !isInPage || isUsed) return KeyEventResult.ignored;
      onEscape();
      return KeyEventResult.handled;
    }
    if (!_isTab(event)) return KeyEventResult.ignored;
    final isForward = !HardwareKeyboard.instance.isShiftPressed;
    final here = isInPage ? page : sheet();
    // The input method gives the key back, and the focus then goes to the next control of the same part.
    if (text != null && here != null && !_isAtEdge(here, focused!, isLast: isForward)) return KeyEventResult.ignored;
    return _cross(isForward: isForward) ? KeyEventResult.handled : KeyEventResult.ignored;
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

  /// The control that gets the focus when [area] gets it, or [area] itself.
  static FocusNode? _lastFocused(FocusScopeNode? area) {
    FocusNode? last = area;
    for (var next = area?.focusedChild; next != null; next = next is FocusScopeNode ? next.focusedChild : null) {
      last = next;
    }
    return last;
  }

  /// Gives the focus to [node]. As with each Tab, the scopes of the controls [from] forget these controls. Else Tab comes back to
  /// such a control, and it does not go to the ones before it.
  static void _goTo(FocusNode node, {required List<FocusNode?> from}) {
    final around = {...node.ancestors};
    for (var last in from) {
      // A scope forgets only a control with the focus. The last call below decides where the focus goes.
      last?.requestFocus();
      for (; last?.enclosingScope != null && !around.contains(last!.enclosingScope); last = last.enclosingScope) {
        last.unfocus();
      }
    }
    showFocused(node);
  }
}

/// The actions of a page next to a side sheet. Tab goes to the sheet, and Escape closes it.
///
/// A text field uses each Escape and gives it to the nearest action, thus the key does not come to [SideKeys] by itself.
class SideActions extends StatelessWidget {
  /// Puts the actions around the page [child].
  const SideActions({super.key, required this.isOn, required this.child});

  /// True while a side sheet is open. Else Escape goes to the surface around the page.
  final bool isOn;

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context) => TabSteps(
    onStep: isOn ? SideKeys.step : null,
    child: Actions(
      actions: {if (isOn) DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => SideKeys.escape())},
      child: child,
    ),
  );
}
