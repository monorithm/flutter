import 'package:flutter/widgets.dart';

/// Tells a page that stays in the tree if the user is at it, for example the content of a main destination.
class KeptPage extends InheritedWidget {
  /// Tells it to the widgets of [child].
  const KeptPage({super.key, required this.isCurrent, required super.child});

  /// True when the user is at this page.
  final bool isCurrent;

  @override
  bool updateShouldNotify(KeptPage oldWidget) => isCurrent != oldWidget.isCurrent;
}

/// True when the user left the page of [context], although the page stays in the tree: they are at a different destination, or a
/// parent hides the full navigator. It is false for a page that hides only the part with [context].
bool isPageLeft(BuildContext context) {
  if (context.dependOnInheritedWidgetOfExactType<KeptPage>()?.isCurrent == false) return true;
  final page = ModalRoute.of(context)?.subtreeContext;
  return page != null && !Visibility.of(page);
}

/// True when the user sees the page of [context]: no page is above it, in its navigator and in each navigator around it.
bool isPageShown(BuildContext context) {
  if (!Visibility.of(context) || !TickerMode.valuesOf(context).enabled) return false;
  for (BuildContext? place = context; place != null; place = place.findAncestorStateOfType<NavigatorState>()?.context) {
    if (ModalRoute.isCurrentOf(place) == false) return false;
  }
  return true;
}
