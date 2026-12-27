import 'package:flutter/widgets.dart';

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
