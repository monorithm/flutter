import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'kept_focus.dart';
import 'last_input.dart';

/// Gives the focus to a different control when [child] goes away with the focus. The app removes [child] when it wants, and
/// does nothing more.
///
/// - After a key, the focus goes to the next control of the page that [accepts] permits, else to the previous one. A key that
///   the user still holds down does nothing to this control.
/// - After a press, and with no such control, it goes to the nearest [FocusHome] that is still there. It never goes to a text
///   field, because this opens the keyboard of a phone.
/// - When the app or an `autofocus` gives the focus to a different place, this place keeps it.
///
/// With one [FocusAfter] in another one, the outer one decides when the two go away together.
class FocusAfter extends StatefulWidget {
  /// Watches [child].
  const FocusAfter({super.key, this.accepts, required this.child});

  /// The controls that can get the focus after a key. Null permits each control of the page.
  final bool Function(FocusNode node)? accepts;

  /// The part that can go away.
  final Widget child;

  @override
  State<FocusAfter> createState() => _FocusAfterState();
}

class _FocusAfterState extends State<FocusAfter> {
  /// The control that lost its place, while its replacement is not known.
  static FocusNode? _leaving;

  /// The controls in the reading order, from the time when the focus came in. A scroll does not change it.
  List<FocusNode> _order = const [];
  FocusNode? _focused;
  List<FocusNode> _homes = const [];

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
    _later();
  }

  @override
  void didUpdateWidget(FocusAfter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_focused != null) _later();
  }

  // After the frame, each control has its place.
  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _onFocus();
  });

  void _onFocus() {
    final focused = FocusManager.instance.primaryFocus;
    _focused = focused != null && _isHere(focused) ? focused : null;
    if (_focused == null) return;
    _order = readingOrder({...?focused!.nearestScope?.traversalDescendants, focused});
    _homes = _homesAround;
  }

  /// The parts around, from the nearest one to the page.
  List<FocusNode> get _homesAround {
    final homes = <FocusNode>[];
    var inner = context;
    context.visitAncestorElements((element) {
      if (element.widget is FocusHome) homes.add(FocusHome.maybeOf(inner)!);
      inner = element;
      return true;
    });
    return homes;
  }

  bool _isHere(FocusNode node) {
    final place = node.context;
    if (place == null || !place.mounted) return false;
    var isHere = false;
    place.visitAncestorElements((element) => !(isHere = element == context));
    return isHere;
  }

  @override
  void deactivate() {
    final focused = _focused;
    if (focused != null && focused.hasPrimaryFocus && _leaving != focused) _leave(focused);
    super.deactivate();
  }

  void _leave(FocusNode focused) {
    final scope = focused.nearestScope;
    if (scope == null) return;
    final byKey = LastInput.isKey;
    if (byKey) _ignoreRepeats();
    _leaving = focused;
    // Else Flutter gives the focus to the control that had it before, for example to a text field.
    focused.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _leaving = null;
      // The manager of the focus gives the focus to an `autofocus` in a microtask, thus this one comes after it.
      scheduleMicrotask(() => _give(focused, scope, byKey: byKey));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _give(FocusNode focused, FocusScopeNode scope, {required bool byKey}) {
    if (scope.focusedChild != null || !_isThere(scope)) return;
    // A global key moved the part to a different place.
    if (mounted) return focused.requestFocus();
    final target = byKey ? _next(focused) : null;
    if (target != null) return FocusTraversalPolicy.defaultTraversalRequestFocusCallback(target);
    _homes.where(_isThere).firstOrNull?.requestFocus();
  }

  static bool _isThere(FocusNode node) => node.canRequestFocus && (node.context?.mounted ?? false);

  FocusNode? _next(FocusNode focused) {
    final from = _order.indexOf(focused);
    bool fits(FocusNode node) => node != focused && _isThere(node) && (widget.accepts?.call(node) ?? true);
    return _order.skip(from + 1).where(fits).firstOrNull ?? _order.take(from).where(fits).lastOrNull;
  }

  /// A key that is down does nothing more until the user releases it.
  static void _ignoreRepeats() {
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

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
