import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'kept_focus.dart';

/// Gives the focus to a different control when [child] goes away with the focus. The app removes [child] when it wants, and
/// does nothing more.
///
/// - With a keyboard or a screen reader, the focus goes to the next control of the page that [accepts] permits, else to the
///   previous one. A key that the user still holds down does nothing to this control.
/// - After a press, and with no such control, it goes to the nearest [FocusHome] that is still there. It never goes to a text
///   field, because this opens the keyboard of a phone.
/// - When the app or an `autofocus` gives the focus to a different place, this place keeps it.
/// - When a different page is open above, that page keeps the focus. The new control gets it when the page closes.
/// - The page scrolls to the new control only when the user can see the place of the old one.
///
/// In a lazy list, the row with the focus stays while the user scrolls away from it.
///
/// With one [FocusAfter] in another one, the outer one decides when the two go away together.
class FocusAfter extends StatefulWidget {
  /// Watches [child].
  const FocusAfter({super.key, this.accepts, this.home, required this.child});

  /// The controls that can get the focus. Null permits each control of the page.
  final bool Function(FocusNode node)? accepts;

  /// The place that gets the focus in place of a [FocusHome], for example the rows of a table for a control of its toolbar.
  final FocusNode? home;

  /// The part that can go away.
  final Widget child;

  @override
  State<FocusAfter> createState() => _FocusAfterState();
}

class _FocusAfterState extends State<FocusAfter> with AutomaticKeepAliveClientMixin {
  /// The control that lost its place, while its replacement is not known.
  static FocusNode? _leaving;

  /// The controls in the reading order, from the time when the focus came in, or from the last key.
  List<FocusNode> _order = const [];
  FocusNode? _focused;
  List<FocusNode> _homes = const [];
  List<_Place> _places = const [];

  @override
  bool get wantKeepAlive => _focused != null;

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
    final primary = FocusManager.instance.primaryFocus;
    // Below an open page, the control does not have the focus, but it gets it back.
    final isCovered = _focused != null && primary != _focused && _isNextOfItsScope(_focused!);
    if (isCovered) return;
    final (before, last) = (_focused, _order);
    _focused = primary != null && _isHere(primary) ? primary : null;
    updateKeepAlive();
    HardwareKeyboard.instance.removeHandler(_onKey);
    final focused = _focused;
    if (focused == null) return;
    HardwareKeyboard.instance.addHandler(_onKey);
    _order = readingOrder({...?focused.nearestScope?.traversalDescendants, focused});
    _homes = FocusHome.allOf(context);
    _places = _Place.around(focused);
    if (_order.contains(focused)) return;
    // In a row that a lazy list keeps out of its view, the control has no place. Its last sequence stays, and the controls that
    // show come after it. A control that gets the focus there comes into view in the next frame.
    _order = {...last.where(_isThere), focused, ..._order}.toList();
    if (focused != before) _later();
  }

  /// Takes the order again before a key can remove the control, because a lazy list makes new rows after a scroll. While the
  /// list keeps the row of the control out of its view, the last sequence stays.
  bool _onKey(KeyEvent event) {
    final focused = _focused;
    if (event is! KeyDownEvent || focused == null || !focused.hasPrimaryFocus) return false;
    final order = readingOrder({...?focused.nearestScope?.traversalDescendants, focused});
    if (!order.contains(focused)) return false;
    _order = order;
    _places = _Place.around(focused);
    return false;
  }

  /// True for a control whose page does not have the focus now.
  static bool _isNextOfItsScope(FocusNode node) {
    final scope = node.enclosingScope;
    return scope != null && !scope.hasFocus && scope.focusedChild == node;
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
    if (focused != null && _leaving != focused && (focused.hasPrimaryFocus || _isNextOfItsScope(focused))) {
      _leave(focused);
    }
    super.deactivate();
  }

  void _leave(FocusNode focused) {
    final scope = focused.nearestScope;
    if (scope == null) return;
    final toControl = goesByControls;
    final isCovered = !focused.hasPrimaryFocus;
    if (toControl && !isCovered) ignoreHeldKeys();
    _leaving = focused;
    // Else Flutter gives the focus to the control that had it before, for example to a text field.
    focused.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _leaving = null;
      // The manager of the focus gives the focus to an `autofocus` in a microtask, thus this one comes after it.
      scheduleMicrotask(() => _give(focused, scope, toControl: toControl, isCovered: isCovered));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _give(FocusNode focused, FocusScopeNode scope, {required bool toControl, required bool isCovered}) {
    // Below an open page, the scope has the control that had the focus before.
    // The scope can still have the control that lost the focus.
    if (!_isThere(scope) || (isCovered ? scope.hasFocus : (scope.focusedChild ?? focused) != focused)) return;
    final above = isCovered ? FocusManager.instance.primaryFocus : null;
    // A global key moved the part to a different place, or a different part has the same node now.
    final stays = mounted || _isThere(focused);
    final next = stays
        ? focused
        : toControl
        ? _next(focused)
        : null;
    if (next != null && !stays && !isCovered && _places.every((place) => place.shows)) {
      next.requestFocus();
      // The function of Flutter for a traversal always moves the control to the edge at the end.
      for (final edge in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        unawaited(Scrollable.ensureVisible(next.context!, alignmentPolicy: edge));
      }
      return;
    }
    (next ?? [?widget.home, ..._homes].where(_isThere).firstOrNull)?.requestFocus();
    // The open page keeps the focus. The two requests are in one step, thus no control gets a change.
    above?.requestFocus();
  }

  static bool _isThere(FocusNode node) => node.canRequestFocus && (node.context?.mounted ?? false);

  FocusNode? _next(FocusNode focused) =>
      nearestNode(_order, focused, (node) => node != focused && _isThere(node) && (widget.accepts?.call(node) ?? true));

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// The place of a control in the content of a scroll view. The control is out of the tree when it goes away, thus the place
/// comes from an earlier frame.
@immutable
final class _Place {
  const _Place(this._position, this._leading, this._trailing);

  final ScrollPosition _position;

  /// The offsets of the scroll view that bring the control to its two edges.
  final double _leading;
  final double _trailing;

  /// True when a part of the control is in the scroll view.
  bool get shows {
    final size = _position.viewportDimension;
    return _position.pixels < _trailing + size && _position.pixels > _leading - size;
  }

  /// False for a row that a lazy list keeps, and that moved out of the window: the list has no place for it.
  static bool _isPlaced(RenderObject child, RenderAbstractViewport viewport) {
    for (var part = child; part != viewport; part = part.parent!) {
      if (part.parent case final RenderSliver sliver when sliver.childScrollOffset(part) == null) return false;
    }
    return true;
  }

  /// The places in each scroll view around [node].
  static List<_Place> around(FocusNode node) {
    final places = <_Place>[];
    var context = node.context!;
    for (var area = Scrollable.maybeOf(context); area != null; area = Scrollable.maybeOf(context)) {
      final box = context.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(box);
      final position = area.position;
      if (box is RenderBox && box.hasSize && viewport != null && position.hasContentDimensions) {
        places.add(
          _isPlaced(box, viewport)
              ? _Place(position, viewport.getOffsetToReveal(box, 0).offset, viewport.getOffsetToReveal(box, 1).offset)
              : _Place(position, double.infinity, double.infinity),
        );
      }
      context = area.context;
    }
    return places;
  }
}
