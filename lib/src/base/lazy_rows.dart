import 'dart:async';

import 'package:flutter/widgets.dart';

import 'in_view.dart';

/// The rows of a list that builds only the rows near its view, and the scroll to one of them.
///
/// Give [scroll] to the list and [keyOf] to each row.
class LazyRows {
  /// The scroll position of the list.
  final ScrollController scroll = ScrollController();

  final Map<int, GlobalKey> _keys = {};

  /// The key of the row [index].
  GlobalKey keyOf(int index) => _keys.putIfAbsent(index, GlobalKey.new);

  /// Forgets the rows from [count].
  void setCount(int count) => _keys.removeWhere((index, _) => index >= count);

  /// Ends the scroll position.
  void dispose() => scroll.dispose();

  /// Shows the row [index] with a space of [margin] around it. A row that shows already does not move. The first row also
  /// shows what is above it, for example the name of its group.
  void show(int index, {required double margin}) => _show(index, margin, 6);

  void _show(int index, double margin, int tries) {
    if (!scroll.hasClients) return;
    final position = scroll.position;
    if (index == 0) return position.jumpTo(position.minScrollExtent);
    final row = _keys[index]?.currentContext;
    if (row != null) {
      unawaited(bringIntoView(row, margin: margin, animate: false));
      return;
    }
    // The row is not there. The next frame shows the rows at the place that the heights of the others give.
    final built = [
      for (final MapEntry(:key, :value) in _keys.entries)
        if (value.currentContext?.findRenderObject() case final RenderBox box when box.hasSize) (key, box),
    ];
    if (built.isEmpty || tries == 0) return;
    final (near, box) = built.reduce((a, b) => (a.$1 - index).abs() <= (b.$1 - index).abs() ? a : b);
    final height = built.fold<double>(0, (sum, one) => sum + one.$2.size.height) / built.length;
    final view = position.context.storageContext.findRenderObject()! as RenderBox;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy + position.pixels + (index - near) * height;
    position.jumpTo((top - view.size.height / 2).clamp(position.minScrollExtent, position.maxScrollExtent));
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _show(index, margin, tries - 1))
      ..ensureVisualUpdate();
  }
}
