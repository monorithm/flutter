import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../base/last_input.dart';

/// Tells a row the list that it is in. The focus of a row that goes away stays in this list.
class ListScope extends InheritedWidget {
  /// Makes the scope of one list.
  const ListScope({super.key, this.out, required super.child});

  /// The space that the plain rows take at the two sides of a list with `flush`. Null: the list is not flush.
  final EdgeInsetsDirectional? out;

  /// The [out] of the nearest list.
  static EdgeInsetsDirectional? outOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ListScope>()?.out;

  /// The list around [context], or null.
  static InheritedElement? of(BuildContext context) => context.getElementForInheritedWidgetOfExactType<ListScope>();

  @override
  bool updateShouldNotify(ListScope oldWidget) => out != oldWidget.out;
}

/// Gives the focus of the list to its first row, when each row is new after a key.
///
/// The list gets the focus only when no row is left from the time before the change. After a press with a pointer, the list
/// keeps it, because the next Space would press a row.
class FirstNewRow extends StatefulWidget {
  /// Watches the focus of the nearest [FocusHome].
  const FirstNewRow({super.key, required this.child});

  /// The rows.
  final Widget child;

  @override
  State<FirstNewRow> createState() => _FirstNewRowState();
}

class _FirstNewRowState extends State<FirstNewRow> {
  FocusNode? _home;

  @override
  void initState() {
    super.initState();
    LastInput.instance.hold();
    _home = FocusHome.maybeOf(context)?..addListener(_onFocus);
  }

  void _onFocus() {
    final home = _home!;
    if (!home.hasPrimaryFocus || !LastInput.isKey) return;
    final first = readingOrder(home.traversalDescendants).firstOrNull;
    if (first != null) FocusTraversalPolicy.defaultTraversalRequestFocusCallback(first);
  }

  @override
  void dispose() {
    _home?.removeListener(_onFocus);
    LastInput.instance.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
