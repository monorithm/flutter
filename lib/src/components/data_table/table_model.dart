import 'dart:math' as math;

import '../../l10n/formats.dart';
import '../../l10n/text_match.dart';
import 'data_table_column.dart';
import 'data_table_view.dart';

/// The status column that gives the chips of the filter: the first one.
MonoDataTableColumn<T>? statusColumnOf<T>(List<MonoDataTableColumn<T>> columns) =>
    columns.where((column) => column.type == TableValueType.status).firstOrNull;

/// The columns that the user can hide. The first column identifies the row, thus it always shows.
List<MonoDataTableColumn<T>> optionalColumns<T>(List<MonoDataTableColumn<T>> columns) => [
  for (final column in columns.skip(1))
    if (column.optional) column,
];

/// The place of a column in the tablet layout.
MonoDataTableTabletPlace tabletPlaceOf<T>(List<MonoDataTableColumn<T>> columns, MonoDataTableColumn<T> column) =>
    column == columns.first ? MonoDataTableTabletPlace.column : column.tabletPlace ?? MonoDataTableTabletPlace.column;

/// The place of each column in an item of the list layout.
Map<MonoDataTablePlace, List<MonoDataTableColumn<T>>> listPlaces<T>(
  List<MonoDataTableColumn<T>> all,
  List<MonoDataTableColumn<T>> shown,
) {
  final amount = shown.skip(1).where((column) => column.type == TableValueType.amount).firstOrNull;
  final places = {for (final place in MonoDataTablePlace.values) place: <MonoDataTableColumn<T>>[]};
  for (final column in shown) {
    final place =
        column.place ??
        (column == all.first
            ? MonoDataTablePlace.title
            : column.type == TableValueType.status
            ? MonoDataTablePlace.status
            : column == amount
            ? MonoDataTablePlace.value
            : MonoDataTablePlace.detail);
    places[place]!.add(column);
  }
  return places;
}

/// [view] with only correct values: the app can keep a view, and the columns can change after that.
MonoDataTableView cleanView<T>(MonoDataTableView view, List<MonoDataTableColumn<T>> columns, List<int> pageSizes) {
  final sort = view.sort;
  final statuses = statusColumnOf(columns)?.statuses ?? const [];
  return MonoDataTableView(
    search: view.search,
    status: statuses.any((status) => status.value == view.status) ? view.status : null,
    sort: columns.any((column) => column.id == sort?.column && column.sortable) ? sort : null,
    page: math.max(1, view.page),
    pageSize: pageSizes.contains(view.pageSize) ? view.pageSize : pageSizes.first,
    hidden: view.hidden,
  );
}

/// The rows that have [query] in one of their texts. The query comes from [searchForm].
List<T> searchRows<T>(List<T> rows, List<MonoDataTableColumn<T>> columns, String query) {
  if (query.isEmpty) return rows;
  final texts = [
    for (final column in columns)
      if (column.type == TableValueType.text && column.searchable) column.value!,
  ];
  return [
    for (final row in rows)
      if (texts.any((text) => searchForm(text(row) as String? ?? '').contains(query))) row,
  ];
}

/// The count of the rows of each status.
Map<String, int> countRows<T>(List<T> rows, MonoDataTableColumn<T>? column) {
  final counts = <String, int>{};
  for (final row in rows) {
    if (column?.value!(row) case final String status) counts.update(status, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts;
}

/// The rows in the sequence of [sort]. Rows with the same value keep their sequence, and a row with no value comes last in the
/// two directions.
List<T> sortRows<T>(List<T> rows, List<MonoDataTableColumn<T>> columns, MonoDataTableSort? sort, MonoFormats formats) {
  final column = columns.where((column) => column.id == sort?.column).firstOrNull;
  if (sort == null || column == null) return rows;
  final sign = sort.direction == MonoDataTableDirection.ascending ? 1 : -1;
  final places = {for (final (index, status) in column.statuses.indexed) status.value: index};
  Object? valueOf(T row) {
    final value = column.value!(row);
    return switch (column.type) {
      TableValueType.status => places[value],
      TableValueType.text when value == '' => null,
      _ => value,
    };
  }

  int compare(Object a, Object b) => switch ((a, b)) {
    // Two currencies have no common size: each currency is a group, and the amounts sort in it.
    (final MonoDataTableAmount a, final MonoDataTableAmount b) when a.currency != b.currency => a.currency.compareTo(
      b.currency,
    ),
    (final MonoDataTableAmount a, final MonoDataTableAmount b) => a.minor.compareTo(b.minor) * sign,
    (final String a, final String b) => formats.compare(a, b, numeric: true) * sign,
    (final DateTime a, final DateTime b) => a.compareTo(b) * sign,
    (final num a, final num b) => a.compareTo(b) * sign,
    _ => 0,
  };

  final keyed = [for (final (index, row) in rows.indexed) (index: index, row: row, value: valueOf(row))];
  keyed.sort((a, b) {
    final order = switch ((a.value, b.value)) {
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
      (final Object first, final Object second) => compare(first, second),
    };
    return order != 0 ? order : a.index - b.index;
  });
  return [for (final item in keyed) item.row];
}

/// The number of pages for [total] rows.
int pageCountOf(int total, int pageSize) => math.max(1, (total / pageSize).ceil());

/// The sort after a press on the header of [column]: down first, then up.
MonoDataTableSort nextSort(MonoDataTableSort? sort, String column) => MonoDataTableSort(
  column,
  sort == MonoDataTableSort(column) ? MonoDataTableDirection.ascending : MonoDataTableDirection.descending,
);

/// The ids from the last changed row to this row, in the sequence of the page.
List<String> rangeOf(List<String> ids, String? anchor, String id) {
  final from = anchor == null ? -1 : ids.indexOf(anchor);
  final to = ids.indexOf(id);
  return from < 0 || to < 0 ? [id] : ids.sublist(math.min(from, to), math.max(from, to) + 1);
}
