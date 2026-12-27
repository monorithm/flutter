import 'package:flutter/widgets.dart';

/// True when the user sees the page of [context]: no page is above it, in its navigator and in each navigator around it.
bool isPageShown(BuildContext context) {
  if (!Visibility.of(context) || !TickerMode.valuesOf(context).enabled) return false;
  for (BuildContext? place = context; place != null; place = place.findAncestorStateOfType<NavigatorState>()?.context) {
    if (ModalRoute.isCurrentOf(place) == false) return false;
  }
  return true;
}
