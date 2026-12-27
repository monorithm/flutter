import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/last_input.dart';
import '../../base/tab_order.dart';
import 'shows.dart';

/// A route above a page that gives the focus back when it closes.
abstract interface class FocusSurface {
  /// The place of the focus before the route opened.
  FocusOrigin get focusOrigin;

  /// The route below, when the user can continue to operate it, as next to a side sheet. Else null.
  Route<Object?>? get pageBeside;
}

/// The place of the focus before a surface opens. After the close, the focus goes back to it.
final class FocusOrigin {
  FocusOrigin._(this._nodes, this._page, this._homes, {this._isInList = false});

  /// Reads the focus now. [opener] is the place that opens the surface.
  ///
  /// When an other surface closes at the same time, its controls are about to go away. The new surface then gives the focus
  /// back to the origin of the first one.
  factory FocusOrigin.of(BuildContext opener) {
    var focused = _control(FocusManager.instance.primaryFocus);
    final closing = focused == null ? null : _closingAround(focused.context!);
    if (closing case FocusSurface(:final focusOrigin)) return focusOrigin;
    final page = FocusScope.of(opener, createDependency: false);
    if (closing != null) focused = _lastIn(page);
    focused = _controlOf(opener, focused);
    final homes = FocusHome.allOf(opener);
    if (focused == null) return FocusOrigin._(const [], page, homes);
    final order = readingOrder({...?focused.nearestScope?.traversalDescendants, focused});
    final index = order.indexOf(focused);
    return FocusOrigin._(
      [focused, ...order.skip(index + 1), ...order.take(index).toList().reversed],
      page,
      homes,
      isInList: focused.nearestScope != page,
    );
  }

  /// The control that opens the surface. A press with a finger gives it no focus: then it is the only control in [opener], or
  /// the control around it. When a different surface is above the page of [opener], it is the control with the focus.
  static FocusNode? _controlOf(BuildContext opener, FocusNode? focused) {
    if (focused != null && (LastInput.isKey || _isIn(opener, focused.context!))) return focused;
    if (!_isOnTop(opener)) return focused;
    final scope = FocusScope.of(opener, createDependency: false);
    final controls = scope.traversalDescendants.where((node) => _isIn(opener, node.context!)).take(2).toList();
    if (controls.length == 1) return controls.single;
    final around = _control(Focus.maybeOf(opener, createDependency: false));
    return around != null && around.canRequestFocus ? around : focused;
  }

  /// The control that had the focus last in [scope].
  static FocusNode? _lastIn(FocusScopeNode scope) {
    var node = scope.focusedChild;
    while (node is FocusScopeNode) {
      node = node.focusedChild;
    }
    return _control(node);
  }

  /// [node] when it is a control in the tree, else null.
  static FocusNode? _control(FocusNode? node) => node is FocusScopeNode || !_isInTree(node) ? null : node;

  static bool _isInTree(FocusNode? node) => node?.context?.mounted ?? false;

  static bool _isIn(BuildContext area, BuildContext place) {
    var isIn = false;
    place.visitAncestorElements((element) {
      isIn = element == area;
      return !isIn;
    });
    return isIn;
  }

  /// The control that had the focus, then the next ones, then the previous ones.
  final List<FocusNode> _nodes;

  /// The page or the surface of the place that opened the surface.
  final FocusScopeNode _page;

  /// The parts of the page around this place, from the nearest one to the page.
  final List<FocusNode> _homes;

  /// True when the control is in the list of a field. This list is not a route, and it can close after the open of the surface.
  /// Its field is then the last control of the page that had the focus.
  final bool _isInList;

  /// The control that has the focus again.
  FocusNode? _given;

  /// The place of the control in the window, or null when no control is known.
  Rect? get place => _isInTree(_nodes.firstOrNull) ? _nodes.first.rect : null;

  /// Gives the focus back: to the control, else to the next item, the previous item, or the part of the page around it. After a
  /// press with a pointer, this part comes before the two items, see [goesByControls]. Each of them must show, with no other
  /// surface above it.
  ///
  /// Call it in the `didPop` of the route, with no frame between: then the app can move the focus after the close. When the
  /// control goes away later, for example after the answer of a server, the next one gets the focus.
  void restore() {
    if (_nodes.isEmpty) return;
    final [control, ...others] = _nodes;
    final toControl = goesByControls;
    final node = [
      control,
      if (_isInList) ?_lastIn(_page),
      if (!toControl) ..._homes.where((home) => home.ancestors.contains(_page)),
      ...others,
      ..._homes,
    ].where(_isThere).firstOrNull;
    if (node == null) return;
    if (_homes.contains(node)) {
      // Flutter can have given the focus to a control in it that had the focus before, for example to a text field.
      node.requestFocus();
    } else if (!node.hasFocus) {
      toControl ? showFocused(node) : node.requestFocus();
    }
    if (_given == null) FocusManager.instance.addListener(_focusMoved);
    _given = node;
  }

  void _focusMoved() {
    final node = _given;
    if (node == null || node.hasFocus) return;
    _given = null;
    FocusManager.instance.removeListener(_focusMoved);
    // The user or the app moves the focus from a control that stays.
    if (!_isInTree(node)) restore();
  }

  static bool _isThere(FocusNode node) =>
      _isInTree(node) &&
      node.canRequestFocus &&
      showsOnScreen(node.context!, evenFaded: true) &&
      _isOnTop(node.context!);

  /// True when the user can operate the page of [place]: only a side sheet can be above it, in each navigator around it.
  static bool _isOnTop(BuildContext place) => _routesAround(place).every((route) {
    var above = _topOf(route);
    while (above != null && above != route) {
      above = above is FocusSurface ? (above as FocusSurface).pageBeside : null;
    }
    return above != null;
  });

  static Route<Object?>? _topOf(Route<Object?> route) {
    Route<Object?>? top;
    route.navigator?.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  /// The outer route around [place] that closes now, or null.
  static Route<Object?>? _closingAround(BuildContext place) =>
      _routesAround(place).where((route) => !route.isActive).lastOrNull;

  /// The routes around [place], from the inner navigator to the outer one.
  static Iterable<Route<Object?>> _routesAround(BuildContext place) sync* {
    for (BuildContext? at = place; at != null;) {
      final route = ModalRoute.of(at);
      if (route == null) return;
      yield route;
      at = route.navigator?.context;
    }
  }
}
