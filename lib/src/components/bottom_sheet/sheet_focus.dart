import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';

/// The place of the focus before a sheet opens. After the close, the focus goes back to it.
final class FocusOrigin {
  FocusOrigin._(this._nodes, this._home);

  /// Reads the focus now. [opener] is the place that opens the sheet.
  factory FocusOrigin.of(BuildContext opener) {
    final focused = FocusManager.instance.primaryFocus;
    final home = FocusHome.maybeOf(opener);
    if (focused == null || focused is FocusScopeNode) return FocusOrigin._(const [], home);
    final order = readingOrder(focused.nearestScope?.traversalDescendants ?? const []);
    final index = order.indexOf(focused);
    if (index < 0) return FocusOrigin._([focused], home);
    return FocusOrigin._([focused, ...order.skip(index + 1), ...order.take(index).toList().reversed], home);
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
