import 'package:flutter/widgets.dart';

import 'breadcrumb.dart';

/// The last level of the breadcrumb that is the [child] of an app bar: the page that the bar names. Null with no breadcrumb.
String? pathEndOf(Widget? child) => switch (child) {
  MonoBreadcrumb(:final items) when items.isNotEmpty => items.last.label,
  _ => null,
};
