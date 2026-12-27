import 'common_words.dart';

/// The words of the breadcrumb.
mixin BreadcrumbWords on CommonWords {
  /// The name of the breadcrumb.
  String get breadcrumbLabel => 'Breadcrumb';

  /// The state of the last level.
  String get breadcrumbCurrent => 'Current page';
}
