import 'package:flutter/widgets.dart';

/// True when the user sees the widget of [context]: no part around it hides it, for example an `Offstage`, or a tab that is not
/// the selected one.
bool showsOnScreen(BuildContext context) {
  if (!Visibility.of(context)) return false;
  var child = context.findRenderObject();
  for (var parent = child?.parent; parent != null; parent = parent.parent) {
    if (!parent.paintsChild(child!)) return false;
    child = parent;
  }
  return child != null;
}
