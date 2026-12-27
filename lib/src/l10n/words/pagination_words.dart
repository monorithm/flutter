import 'common_words.dart';

/// The words of the pagination.
mixin PaginationWords on CommonWords {
  /// The name of the pagination.
  String get paginationLabel => 'Pagination';

  /// The name of a page.
  String paginationPage(String page) => 'Page $page';

  /// The action that shows the page before.
  String get paginationPreviousPage => 'Previous page';

  /// The action that shows the page after.
  String get paginationNextPage => 'Next page';

  /// The number of the items that show and of all the items.
  String paginationCount(String shown, String total) => '$shown of $total';

  /// The number of the items that show, when the number of all the items is not known.
  String paginationShown(String shown) => '$shown shown';

  /// The action that adds items at the end of the list.
  String get paginationLoadMore => commonLoadMore;

  /// The activity while the items load.
  String get paginationLoading => commonLoading;
}
