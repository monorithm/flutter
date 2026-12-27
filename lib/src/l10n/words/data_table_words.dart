import 'common_words.dart';

/// The words of the data table.
mixin DataTableWords on CommonWords {
  /// The name of the search field.
  /// The same as [commonSearch].
  String get dataTableSearch => commonSearch;

  /// The chip of all the rows.
  /// The same as [commonAll].
  String get dataTableAll => commonAll;

  /// The menu of the columns.
  /// English: `Columns`.
  String get dataTableColumns => 'Columns';

  /// The menu of the sort in the list layout.
  /// English: `Sort`.
  String get dataTableSort => 'Sort';

  /// The direction from the smallest value to the largest value.
  /// English: `ascending`.
  String get dataTableAscending => 'ascending';

  /// The direction from the largest value to the smallest value.
  /// English: `descending`.
  String get dataTableDescending => 'descending';

  /// An item of the menu of the sort. The default gives "Total, descending".
  String dataTableSortOption(String column, String direction) => '$column, $direction';

  /// The caption of the table. The default gives "Sorted by Total, descending".
  String dataTableSortedBy(String column, String direction) => 'Sorted by $column, $direction';

  /// The button that starts the selection in the list layout.
  /// English: `Select`.
  String get dataTableSelect => 'Select';

  /// The same button while the selection is on: it ends the selection.
  /// The same as [commonDone].
  String get dataTableDone => commonDone;

  /// The name of the checkbox of the page.
  /// English: `Select all rows on this page`.
  String get dataTableSelectPage => 'Select all rows on this page';

  /// The name of the checkbox of a row. The default gives "Select order 1048".
  String dataTableSelectRow(String row) => 'Select $row';

  /// The number of the selected rows.
  /// English: `$count selected`.
  String dataTableSelectedCount(String count, int amount) => '$count selected';

  /// The action that ends the selection of each row.
  /// English: `Clear selection`.
  String get dataTableClearSelection => 'Clear selection';

  /// The name of the bar with the actions for the selected rows.
  /// English: `Bulk actions`.
  String get dataTableBulkActions => 'Bulk actions';

  /// The menu of the actions that have no space in the bar.
  /// English: `More actions`.
  String get dataTableMoreActions => 'More actions';

  /// The header of the column of the actions.
  /// English: `Actions`.
  String get dataTableActions => 'Actions';

  /// The menu of a row. The default gives "Actions for order 1048".
  String dataTableRowActions(String row) => 'Actions for $row';

  /// The rows that show, and the number of all the rows.
  /// English: `$from\u2013$to of $total`.
  String dataTableRange(String from, String to, String total) => '$from\u2013$to of $total';

  /// The range of a table with no rows.
  /// English: `No results`.
  String get dataTableNoResults => 'No results';

  /// The number of the rows on a page.
  /// English: `Rows per page: $count`.
  String dataTableRowsPerPage(String count) => 'Rows per page: $count';

  /// The position of the page.
  /// English: `Page $page of $pages`.
  String dataTablePage(String page, String pages) => 'Page $page of $pages';

  /// The action that shows the page before.
  /// English: `Previous page`.
  String get dataTablePreviousPage => 'Previous page';

  /// The action that shows the page after.
  /// English: `Next page`.
  String get dataTableNextPage => 'Next page';

  /// The cause of the disabled action on the first page.
  /// English: `This is the first page`.
  String get dataTableFirstPageReason => 'This is the first page';

  /// The cause of the disabled action on the last page.
  /// English: `This is the last page`.
  String get dataTableLastPageReason => 'This is the last page';

  /// The action that gets more rows in the list layout.
  /// The same as [commonLoadMore].
  String get dataTableLoadMore => commonLoadMore;

  /// The activity while the rows load.
  /// The same as [commonLoading].
  String get dataTableLoading => commonLoading;

  /// A cell with no value.
  /// The same as [commonNoValue].
  String get dataTableNoValue => commonNoValue;

  /// The text between the name and the value of a detail in the list layout. The space keeps the two on one line.
  /// English: `:\u00a0`.
  String get dataTableSeparator => ':\u00a0';

  /// The title when no row matches the filters.
  /// English: `No rows match the filters`.
  String get dataTableNoResultTitle => 'No rows match the filters';

  /// The next step when no row matches the filters.
  /// English: `Change the search or the status.`
  String get dataTableNoResultText => 'Change the search or the status.';

  /// The action that shows each row again.
  /// English: `Remove the filters`.
  String get dataTableRemoveFilters => 'Remove the filters';

  /// The problem when the rows do not load.
  /// English: `Cannot load the rows`.
  String get dataTableErrorTitle => 'Cannot load the rows';

  /// The next step when the rows do not load.
  /// English: `Examine the connection, and try again.`
  String get dataTableErrorText => 'Examine the connection, and try again.';

  /// The action that loads the rows again.
  /// The same as [commonRetry].
  String get dataTableRetry => commonRetry;
}
