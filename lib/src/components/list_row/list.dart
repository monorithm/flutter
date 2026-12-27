import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'list_row.dart';
import 'list_scope.dart';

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
/// Plain rows have no line and no gap between them, and they go from edge to edge of the list. Rows with an outline that are
/// direct children have a gap of 8 px.
///
/// This list builds all its rows. For many rows, put [MonoListRow]s in a `ListView.builder` or a `SliverList`.
class MonoList extends StatelessWidget {
  /// Makes a list of [children].
  const MonoList({super.key, required this.label, required this.children});

  /// The name of the list for a screen reader.
  final String label;

  /// The rows.
  final List<Widget> children;

  static bool _hasOutline(Widget row) => row is MonoListRow && row.variant == MonoListRowVariant.outline;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.list,
    label: label,
    child: FocusHome(
      child: FirstNewRow(
        child: ListScope(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, row) in children.indexed)
                Padding(
                  key: row.key == null ? null : ValueKey(row.key),
                  padding: EdgeInsets.only(
                    top: index > 0 && _hasOutline(row) ? ListRowGeometry(context.mono).listGap : 0,
                  ),
                  child: Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.listItem, child: row),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
