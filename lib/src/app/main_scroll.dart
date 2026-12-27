import 'package:flutter/widgets.dart';

/// The position of the main scroll view in the page of [context]: the one of the [PrimaryScrollController], else the largest
/// vertical one that the user sees in the page. Null when nothing in the page can scroll.
///
/// On a computer, a list with no controller has a position of its own, as in each Flutter app. Thus a page can have two lists
/// next to each other, or a list in each tab.
ScrollPosition? mainScrollOf(BuildContext context) {
  final primary = PrimaryScrollController.maybeOf(context)?.positions ?? const [];
  if (primary.length == 1 && canScroll(primary.single)) return primary.single;
  ScrollPosition? result;
  var largest = 0.0;
  void visit(Element element) {
    if (element.widget case Offstage(offstage: true) || Visibility(visible: false)) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      final view = element.state as ScrollableState;
      final position = view.position;
      if (position.axis == Axis.vertical && canScroll(position)) {
        // The page also has the lists of a tab or a destination that does not show.
        final size = Visibility.of(view.context) && TickerMode.valuesOf(view.context).enabled
            ? view.context.size ?? Size.zero
            : Size.zero;
        if (size.width * size.height > largest) {
          largest = size.width * size.height;
          result = position;
        }
        return;
      }
    }
    element.visitChildElements(visit);
  }

  context.visitChildElements(visit);
  return result;
}

/// True when the user can scroll the view of [position].
bool canScroll(ScrollPosition position) =>
    position.hasContentDimensions &&
    position.maxScrollExtent > position.minScrollExtent &&
    position.physics.shouldAcceptUserOffset(position);
