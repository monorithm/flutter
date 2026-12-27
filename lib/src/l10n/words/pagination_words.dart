import 'common_words.dart';

/// The words of the pagination.
mixin PaginationWords on CommonWords {
  /// The name of the pagination.
  /// English: `Pagination`.
  String get paginationLabel => 'Pagination';

  /// The name of a page.
  /// English: `Page $page`.
  String paginationPage(String page) => 'Page $page';

  /// The action that shows the page before.
  /// English: `Previous page`.
  String get paginationPreviousPage => 'Previous page';

  /// The action that shows the page after.
  /// English: `Next page`.
  String get paginationNextPage => 'Next page';

  /// The number of the items that show and of all the items.
  /// English: `$shown of $total`.
  String paginationCount(String shown, String total) => '$shown of $total';

  /// The number of the items that show, when the number of all the items is not known.
  /// English: `$shown shown`.
  String paginationShown(String shown) => '$shown shown';

  /// The action that adds items at the end of the list.
  /// The same as [commonLoadMore].
  String get paginationLoadMore => commonLoadMore;

  /// The activity while the items load.
  /// The same as [commonLoading].
  String get paginationLoading => commonLoading;
}
