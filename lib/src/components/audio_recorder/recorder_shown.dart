import 'package:flutter/widgets.dart';

import '../../base/dismiss.dart';
import '../../base/visible_part.dart';
import '../bottom_sheet/sheet_focus.dart';
import '../bottom_sheet/shows.dart';

/// True when the user sees the recorder of [context]. The microphone is on only then.
///
/// - The app is visible. Below a question of the system it is visible too: its state is then `inactive`.
/// - No page, dialog, or modal sheet is above the page.
/// - No part around the recorder hides it: a tab that is not the selected one, an `Offstage`, or a scroll view.
bool isRecorderShown(BuildContext context) {
  final app = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
  if (app != AppLifecycleState.resumed && app != AppLifecycleState.inactive) return false;
  if (!TickerMode.valuesOf(context).enabled || !showsOnScreen(context) || isRecorderCovered(context)) return false;
  final box = context.findRenderObject();
  return box is RenderBox && !visiblePartOf(box).isEmpty;
}

/// True when a page, a dialog, or a modal sheet is above the page of [context], in its navigator or in a navigator around it.
///
/// The user continues to see and to operate a page next to a side sheet, and a page with an open menu. With [evenMenu], an open
/// menu also counts, because it has the focus.
bool isRecorderCovered(BuildContext context, {bool evenMenu = false}) {
  for (BuildContext? place = context; place != null;) {
    final page = ModalRoute.of(place);
    if (page == null) return false;
    if (evenMenu && page is HoldsBack && page.isCurrent && !page.isTop) return true;
    Route<Object?>? above;
    page.navigator?.popUntil((top) {
      above = top;
      return true;
    });
    while (above != null && above != page) {
      above = switch (above) {
        FocusSurface(:final pageBeside) => pageBeside,
        final route? when !evenMenu => BackGuard.routeBelow(route),
        _ => null,
      };
    }
    if (above == null) return true;
    place = page.navigator?.context;
  }
  return false;
}
