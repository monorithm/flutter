import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';
import 'motion.dart';

/// For a field that stays in view when the on-screen keyboard opens, or when the window has a new size.
///
/// An iPhone tells that the window changed also when it did not, for example while the user scrolls with the focus in a text. A
/// field that follows each message pulls the page back, and the user cannot get to the end of the page.
mixin KeptInView<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  Size _window = Size.zero;
  double _keyboard = 0;

  /// The keyboard is higher now, or the window has a new size. The field comes into view if it has the focus.
  @protected
  void keepInView();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readWindow();
  }

  @override
  void didChangeMetrics() {
    if (_readWindow()) keepInView();
  }

  /// Brings the field into view when it gets the focus.
  ///
  /// Flutter scrolls to the caret at the end of the same frame. It does not know the label, the message, and the bars at the
  /// bottom edge, thus the field can stay behind the keyboard. This scroll starts after it, and only the last one continues.
  @protected
  void bringFocusIntoView() => WidgetsBinding.instance
    ..addPostFrameCallback(
      (_) => scheduleMicrotask(() {
        if (mounted) unawaited(bringIntoView(context));
      }),
    )
    ..ensureVisualUpdate();

  /// Keeps the size of the window and of the keyboard. True: the page has less space than before, or a new size.
  bool _readWindow() {
    final view = View.of(context);
    final hasChange = view.physicalSize != _window || view.viewInsets.bottom > _keyboard;
    _window = view.physicalSize;
    _keyboard = view.viewInsets.bottom;
    return hasChange;
  }
}

/// Scrolls the page until the widget of [context] shows between the top edge and the bars at the bottom edge.
///
/// The widget can be in a list with its own height in the page. Then the list scrolls, and each scroll view around it also
/// scrolls, as far as it is necessary. With [onlyNearest], only the list scrolls, for example to a selected option while the
/// user reads a different part of the page.
///
/// A widget that shows already does not move, unless [alignment] is set: 0.5 brings it to the middle of the nearest scroll view.
/// A widget that is higher than the free space shows its top edge. With [animate] false, the page goes there at once, for
/// example in each frame in which the on-screen keyboard opens.
Future<void> bringIntoView(
  BuildContext context, {
  double? alignment,
  double margin = 16,
  bool animate = true,
  bool onlyNearest = false,
}) async {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return;
  var place = context;
  var target = box;
  var part = Offset.zero & box.size;
  var align = alignment;
  final motions = <Future<void>>[];
  for (
    var scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    scrollable != null;
    scrollable = Scrollable.maybeOf(place, axis: Axis.vertical)
  ) {
    final view = scrollable.context.findRenderObject()! as RenderBox;
    final viewport = _viewportOf(target, view);
    final position = scrollable.position;
    if (viewport == null || !position.hasPixels || !position.hasContentDimensions) break;
    // The offsets come from the layout and not from the place on the screen. Thus a second call in the same frame gives the
    // same place, and a header that stays at the top edge does not cover the widget.
    final leading = viewport.getOffsetToReveal(target, 0, rect: part).offset;
    final trailing = viewport.getOffsetToReveal(target, 1, rect: part).offset;
    final height = view.size.height;
    final isReversed = axisDirectionIsReversed(position.axisDirection);
    final top = isReversed ? position.pixels - trailing : leading - position.pixels;
    final bottom = height + (isReversed ? position.pixels - leading : trailing - position.pixels);
    final free = height - BottomEdge.coveredOf(place, view);
    final move = align != null
        ? (top + bottom) / 2 - free * align
        : _wayInto(free, top: top, bottom: bottom, height: part.height, margin: margin);
    // A list that starts at the bottom edge has its positions in the opposite direction.
    final along = isReversed ? -move : move;
    final to = (position.pixels + along).clamp(position.minScrollExtent, position.maxScrollExtent);
    final by = to - position.pixels;
    if (by.abs() >= 1) motions.add(_scrollTo(position, to, animate ? context : null));
    if (onlyNearest) break;
    // The next scroll view shows the part of the widget that shows in this one. The space of a header that stays at the edge is
    // only in one of the two distances.
    final start = isReversed ? top + by : bottom - part.height - by;
    part = Rect.fromLTRB(0, start.clamp(0, height), view.size.width, (start + part.height).clamp(0, height));
    target = view;
    place = scrollable.context;
    align = null;
  }
  await Future.wait(motions);
}

/// The outermost viewport between [target] and [view], because a horizontal list can be between them. Null when the target is
/// not in the view, for example in a list of options, which is in a layer above the page.
RenderAbstractViewport? _viewportOf(RenderObject target, RenderObject view) {
  RenderAbstractViewport? viewport;
  for (RenderObject? node = target; node != view; node = node.parent) {
    if (node == null) return null;
    if (node case final RenderAbstractViewport found) viewport = found;
  }
  return viewport;
}

/// The distance that a widget from [top] to [bottom] goes up, until it shows with its [margin] in the [free] height.
double _wayInto(
  double free, {
  required double top,
  required double bottom,
  required double height,
  required double margin,
}) {
  if (height + 2 * margin > free) {
    // The user can be at the end of a high field, thus a field whose top edge is above the view stays.
    return top <= margin && bottom > margin ? 0 : top - margin;
  }
  if (top < margin) return top - margin;
  if (bottom > free - margin) return bottom - free + margin;
  return 0;
}

/// Scrolls with a motion for the tokens of [context], or at once with null.
Future<void> _scrollTo(ScrollPosition position, double to, BuildContext? context) async {
  if (context == null || reducedMotionOf(context)) return position.jumpTo(to);
  await position.animateTo(
    to,
    duration: travelTime(context.mono, to - position.pixels),
    curve: context.mono.easing.easeInOut,
  );
}
