import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/last_input.dart';

/// The place of the focus before a sheet opens. After the close, the focus goes back to it.
final class FocusOrigin {
  FocusOrigin._(this._nodes, this._home);

  /// Reads the focus now. [opener] is the place that opens the sheet.
  factory FocusOrigin.of(BuildContext opener) {
    final focused = _controlOf(opener);
    final home = FocusHome.maybeOf(opener);
    if (focused == null || focused is FocusScopeNode) return FocusOrigin._(const [], home);
    final order = readingOrder({...?focused.nearestScope?.traversalDescendants, focused});
    final index = order.indexOf(focused);
    return FocusOrigin._([focused, ...order.skip(index + 1), ...order.take(index).toList().reversed], home);
  }

  /// The control that opens the sheet. A press with a finger gives it no focus: then it is the only control in [opener], or
  /// the control around it.
  static FocusNode? _controlOf(BuildContext opener) {
    final primary = FocusManager.instance.primaryFocus;
    final focused = primary is FocusScopeNode ? null : primary;
    if (focused != null && (LastInput.isKey || _isIn(opener, focused.context))) return focused;
    final scope = FocusScope.of(opener, createDependency: false);
    final controls = scope.traversalDescendants.where((node) => _isIn(opener, node.context)).take(2).toList();
    if (controls.length == 1) return controls.single;
    final around = Focus.maybeOf(opener, createDependency: false);
    return around != null && around is! FocusScopeNode && around.canRequestFocus ? around : focused;
  }

  static bool _isIn(BuildContext area, BuildContext? place) {
    if (place == null) return false;
    var isIn = false;
    place.visitAncestorElements((element) {
      isIn = element == area;
      return !isIn;
    });
    return isIn;
  }

  /// The control that had the focus, then the next ones, then the previous ones.
  final List<FocusNode> _nodes;
  final FocusNode? _home;

  /// Gives the focus back: to the control, else to the next item, the previous item, or the part of the page around it.
  void restore() {
    if (_nodes.isEmpty) return;
    if (_isThere(_nodes.first)) {
      if (!_nodes.first.hasFocus) _nodes.first.requestFocus();
      return;
    }
    final next = _nodes.where(_isThere).firstOrNull ?? _home;
    if (next != null && next.context != null) next.requestFocus();
  }

  static bool _isThere(FocusNode node) => (node.context?.mounted ?? false) && node.canRequestFocus;
}
