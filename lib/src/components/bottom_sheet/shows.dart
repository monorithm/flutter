import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// True when the user sees the widget of [context]: no part around it hides it, for example an `Offstage`, or a tab that is not
/// the selected one.
///
/// With [evenFaded], a part with the opacity 0 does not hide it. Such a control can show when it gets the focus.
bool showsOnScreen(BuildContext context, {bool evenFaded = false}) {
  if (!Visibility.of(context)) return false;
  var child = context.findRenderObject();
  for (var parent = child?.parent; parent != null; parent = parent.parent) {
    final isFaded = evenFaded && (parent is RenderOpacity || parent is RenderAnimatedOpacityMixin);
    if (!isFaded && !parent.paintsChild(child!)) return false;
    child = parent;
  }
  return child != null;
}
