import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../menu/menu.dart';

/// The layout of a `MonoDataTable`.
enum MonoDataTableLayout {
  /// A table with all its columns.
  table,

  /// The table with the most important columns, from the tablet place of each column.
  tablet,

  /// One item for each row, for a phone.
  list,
}

/// The state of the rows of a `MonoDataTable`.
enum MonoDataTableState {
  /// The rows are current.
  ready,

  /// The rows load: shapes show in their place.
  loading,

  /// The load failed: a message shows in place of the rows.
  error,
}

/// The direction of a sort.
enum MonoDataTableDirection {
  /// The smallest value comes first.
  ascending,

  /// The largest value comes first.
  descending,
}

/// The sort of a `MonoDataTable`.
@immutable
class MonoDataTableSort {
  /// Makes a sort by [column].
  const MonoDataTableSort(this.column, [this.direction = MonoDataTableDirection.descending]);

  /// The id of the column.
  final String column;

  /// The direction.
  final MonoDataTableDirection direction;

  @override
  bool operator ==(Object other) =>
      other is MonoDataTableSort && other.column == column && other.direction == direction;

  @override
  int get hashCode => Object.hash(column, direction);
}

/// What the user sees of a `MonoDataTable`: the search, the status, the sort, the page, and the hidden columns.
///
/// The app can keep it for the next visit, with `onViewChanged`.
@immutable
class MonoDataTableView {
  /// Makes a view.
  const MonoDataTableView({
    this.search = '',
    this.status,
    this.sort,
    this.page = 1,
    this.pageSize,
    this.hidden = const {},
  });

  /// The text of the search.
  final String search;

  /// The status that applies, or null for all the rows.
  final String? status;

  /// The sort, or null for the sequence of the app.
  final MonoDataTableSort? sort;

  /// The first page is 1. In the list layout, it is the number of pages that show.
  final int page;

  /// The number of rows on a page. Null is the first one of the page sizes of the table.
  final int? pageSize;

  /// The ids of the optional columns that do not show.
  final Set<String> hidden;

  @override
  bool operator ==(Object other) =>
      other is MonoDataTableView &&
      other.search == search &&
      other.status == status &&
      other.sort == sort &&
      other.page == page &&
      other.pageSize == pageSize &&
      setEquals(other.hidden, hidden);

  @override
  int get hashCode => Object.hash(search, status, sort, page, pageSize, Object.hashAllUnordered(hidden));
}

/// The data of the server, when the server does the search, the filter, the sort, and the pages.
@immutable
class MonoDataTableRemote {
  /// Tells the numbers of the server.
  const MonoDataTableRemote({required this.total, this.counts, this.allCount});

  /// The count of all the rows that match the view.
  final int total;

  /// The count of the rows of each status in the result of the search. Null: the chips show no count.
  final Map<String, int>? counts;

  /// The count of the rows of all the statuses in the result of the search.
  final int? allCount;
}

/// An action on the selected rows of a `MonoDataTable`.
@immutable
class MonoDataTableBulkAction {
  /// Makes an action.
  const MonoDataTableBulkAction({required this.label, this.icon, this.destructive = false, required this.onSelected});

  /// The action, as a verb: "Export selected".
  final String label;

  /// An icon at the start side of the label.
  final Widget? icon;

  /// True for an action that removes data.
  final bool destructive;

  /// Gets the ids of the selected rows.
  final ValueChanged<Set<String>> onSelected;
}

/// The actions of one row of a `MonoDataTable`, in a menu at its end side.
@immutable
class MonoDataTableRowActions {
  /// Makes the actions, from [items] or from [groups].
  const MonoDataTableRowActions({this.items = const [], this.groups = const [], this.destructive});

  /// The actions.
  final List<MonoMenuItem> items;

  /// The actions in groups. They replace [items].
  final List<MonoMenuSection> groups;

  /// The action that removes data. It is the last one.
  final MonoMenuItem? destructive;
}

/// The message in place of the rows: why there are none, and the next step.
@immutable
class MonoDataTableMessage {
  /// Makes a message.
  const MonoDataTableMessage({required this.title, this.text, this.icon, this.actionLabel, this.onAction});

  /// The title: "Your orders show here".
  final String title;

  /// One line of text.
  final String? text;

  /// An icon above the title.
  final Widget? icon;

  /// The next step, as a verb: "Add an order".
  final String? actionLabel;

  /// Called for a press on the action.
  final VoidCallback? onAction;
}
