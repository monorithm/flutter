import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/group_name.dart';
import 'list_frame.dart';
import 'list_item.dart';
import 'row_sliver.dart';

/// Two rows or more, as the items of a list with a name.
///
/// ```dart
/// MonoList(
///   label: 'Orders to send',
///   children: [
///     for (final order in orders)
///       MonoListRow.link(key: ValueKey(order.id), title: order.name, onPressed: () => open(order)),
///   ],
/// )
/// ```
///
/// Give each row a key. When the row with the focus goes away after a key, the next row or the previous one gets the focus.
/// After a press, the list gets it.
///
/// Plain rows have no line and no gap between them, and they go from edge to edge of the list. Rows with an outline have a gap
/// of 8 px, also when each one is in a widget of the app.
///
/// This list builds all its rows. For many rows, use [MonoList.builder], or [MonoSliverList] in a `CustomScrollView`.
class MonoList extends StatelessWidget {
  /// Makes a list of [children].
  const MonoList({super.key, required this.label, this.flush = false, required this.children});

  /// Makes a scroll view with a list that builds only the rows near its view.
  ///
  /// ```dart
  /// MonoList.builder(
  ///   label: 'Orders',
  ///   itemCount: orders.length,
  ///   idOf: (index) => orders[index].id,
  ///   itemBuilder: (context, index) => OrderRow(orders[index]),
  /// )
  /// ```
  ///
  /// [idOf] gives a value that only this item has, for example the number of an order. With it, a row keeps its focus and its
  /// state when the app adds, removes, or moves items. The row needs no key.
  ///
  /// [controller] and [padding] are for the scroll view. With no [padding], the content stays out of the safe areas at the top
  /// and at the bottom.
  const factory MonoList.builder({
    Key? key,
    required String label,
    required int itemCount,
    required Object Function(int index) idOf,
    required IndexedWidgetBuilder itemBuilder,
    bool flush,
    ScrollController? controller,
    EdgeInsetsGeometry? padding,
  }) = _LazyList;

  /// The name of the list for a screen reader.
  final String label;

  /// True puts the content of each plain row at the edge of the list, thus it is in line with a heading above it. The fill of a
  /// press and the focus ring go out of the list by 16 px, or by the space that is there.
  final bool flush;

  /// The rows.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListFrame(
    flush: flush,
    child: ListName(
      label,
      builder: (context, name) => Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.list,
        label: name,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, row) in children.indexed)
              ListItem(key: row.key == null ? null : ValueKey(row.key), isFirst: index == 0, child: row),
          ],
        ),
      ),
    ),
  );
}

class _LazyList extends MonoList {
  const _LazyList({
    super.key,
    required super.label,
    required this.itemCount,
    required this.idOf,
    required this.itemBuilder,
    super.flush,
    this.controller,
    this.padding,
  }) : super(children: const []);

  final int itemCount;
  final Object Function(int index) idOf;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final list = MonoSliverList(label: label, itemCount: itemCount, idOf: idOf, itemBuilder: itemBuilder, flush: flush);
    final padding = this.padding;
    return CustomScrollView(
      controller: controller,
      slivers: [if (padding == null) SliverSafeArea(sliver: list) else SliverPadding(padding: padding, sliver: list)],
    );
  }
}

/// The list of [MonoList.builder] for a `CustomScrollView`, for example below a heading that scrolls too.
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     const SliverToBoxAdapter(child: MonoHeading('Orders', level: 1)),
///     MonoSliverList(
///       label: 'Orders',
///       itemCount: orders.length,
///       idOf: (index) => orders[index].id,
///       itemBuilder: (context, index) => OrderRow(orders[index]),
///     ),
///   ],
/// )
/// ```
class MonoSliverList extends StatefulWidget {
  /// Makes a list of [itemCount] rows.
  const MonoSliverList({
    super.key,
    required this.label,
    required this.itemCount,
    required this.idOf,
    required this.itemBuilder,
    this.flush = false,
  });

  /// The name of the list for a screen reader.
  final String label;

  /// The number of rows.
  final int itemCount;

  /// A value that only this item has, for example the number of an order.
  final Object Function(int index) idOf;

  /// Makes the row of an item.
  final IndexedWidgetBuilder itemBuilder;

  /// True puts the content of each plain row at the edge of the list, as [MonoList.flush] does it.
  final bool flush;

  @override
  State<MonoSliverList> createState() => _MonoSliverListState();
}

class _MonoSliverListState extends State<MonoSliverList> {
  /// The places of the items whose rows the list built since the last change.
  Map<Object, int> _built = {};

  @override
  Widget build(BuildContext context) {
    final MonoSliverList(:itemCount, :idOf, :itemBuilder) = widget;
    final before = _built;
    final built = _built = {};
    late final places = {for (var index = 0; index < itemCount; index++) idOf(index): index};
    int? find(Object id) {
      final index = before[id];
      // After most changes, a row is at its place. Then the list does not read the ids of all items.
      return index != null && index < itemCount && idOf(index) == id ? index : places[id];
    }

    return ListFrame(
      flush: widget.flush,
      isNew: () => itemCount > 0 && before.isNotEmpty && !before.keys.any(places.containsKey),
      child: ListName(
        widget.label,
        builder: (context, name) => SliverSemantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.list,
          label: name,
          sliver: RowSliver(
            delegate: SliverChildBuilderDelegate(
              childCount: itemCount,
              // Each index would be a node between the list and its item.
              addSemanticIndexes: false,
              findChildIndexCallback: (key) => find((key as ValueKey<Object>).value),
              (context, index) {
                final id = idOf(index);
                final place = built.putIfAbsent(id, () => index);
                assert(
                  place == index,
                  'Two items of the list have the id $id. Give each item a value that only it has.',
                );
                return ListItem(key: ValueKey(id), isFirst: index == 0, child: itemBuilder(context, index));
              },
            ),
          ),
        ),
      ),
    );
  }
}
