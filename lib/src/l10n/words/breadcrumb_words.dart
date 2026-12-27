import 'common_words.dart';

/// The words of the breadcrumb.
mixin BreadcrumbWords on CommonWords {
  /// The name of the breadcrumb.
  /// English: `Breadcrumb`.
  String get breadcrumbLabel => 'Breadcrumb';

  /// The state of the last level.
  /// English: `Current page`.
  String get breadcrumbCurrent => 'Current page';
}
