import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'sheet_engine.dart';

/// The scroll of the content of a sheet. The engine of the sheet decides if a drag moves the sheet or scrolls the content,
/// thus the scroll view has no drag of its own.
class SheetScrollController extends ScrollController {
  /// Makes the controller for the sheet of [engine].
  SheetScrollController(this.engine);

  /// The engine of the sheet.
  final SheetEngine engine;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      SheetScrollPosition(
        engine: engine,
        physics: physics,
        context: _NoDrag(context, engine),
        oldPosition: oldPosition,
      );

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    engine.content = position as SheetScrollPosition;
  }

  @override
  void detach(ScrollPosition position) {
    if (identical(engine.content, position)) engine.content = null;
    super.detach(position);
  }

  /// The height of all the content, or null before the layout.
  double? get naturalExtent {
    if (positions.length != 1 || !position.hasContentDimensions || !position.hasViewportDimension) return null;
    final hidden = position.maxScrollExtent - position.minScrollExtent;
    if (hidden > 0) return hidden + position.viewportDimension;
    // A list that is shorter than its space takes all the space.
    final view = _viewportIn(position.context.notificationContext?.findRenderObject());
    if (view == null) return position.viewportDimension;
    var extent = 0.0;
    for (var sliver = view.firstChild; sliver != null; sliver = view.childAfter(sliver)) {
      extent += sliver.geometry?.scrollExtent ?? 0;
    }
    return math.min(extent, position.viewportDimension);
  }

  static RenderViewportBase? _viewportIn(RenderObject? object) {
    if (object == null || object is RenderViewportBase) return object as RenderViewportBase?;
    RenderViewportBase? found;
    object.visitChildren((child) => found ??= _viewportIn(child));
    return found;
  }
}

/// The scroll position of the content of a sheet.
class SheetScrollPosition extends ScrollPositionWithSingleContext implements SheetContent {
  /// Makes the position.
  SheetScrollPosition({required this.engine, required super.physics, required super.context, super.oldPosition});

  /// The engine of the sheet.
  final SheetEngine engine;

  @override
  double get scrolled => hasPixels && hasContentDimensions ? pixels - minScrollExtent : 0;

  @override
  bool get canScroll => hasContentDimensions && maxScrollExtent > minScrollExtent;

  @override
  double scrollBy(double distance) {
    if (!canScroll) return 0;
    if (activity is! _SheetScroll) beginActivity(_SheetScroll(this));
    final before = pixels;
    // The content stops at its top, and the rest of the movement goes to the sheet.
    if (distance < 0 && pixels <= maxScrollExtent) {
      updateUserScrollDirection(ScrollDirection.forward);
      setPixels(math.max(minScrollExtent, pixels + distance));
      return pixels - before;
    }
    // At the end of the content, the physics of the platform operate.
    applyUserOffset(-distance);
    return distance;
  }

  @override
  void sideChanged() {
    if (hasContentDimensions) context.setCanDrag(canScroll);
  }

  @override
  void stopFling() {
    if (activity?.isScrolling ?? false) goIdle();
  }

  @override
  void letGo(double velocity) {
    if (activity is _SheetScroll) goBallistic(velocity);
  }

  /// The content also stops at its top after a fling, and it does not move the sheet.
  @override
  double applyBoundaryConditions(double value) {
    if (!engine.isSide && value < minScrollExtent) return value - math.min(pixels, minScrollExtent);
    return super.applyBoundaryConditions(value);
  }

  @override
  void didOverscrollBy(double value) {
    if (value > 0 || engine.isSide) super.didOverscrollBy(value);
  }

  @override
  void pointerScroll(double delta) {
    if (!engine.wheel(delta)) super.pointerScroll(delta);
  }

  /// When the space becomes smaller, for example above the keyboard, the last item stays in view.
  @override
  bool correctForNewDimensions(ScrollMetrics oldPosition, ScrollMetrics newPosition) {
    // The old position has the pixels of the last layout, not of the last scroll.
    final wasAtEnd = oldPosition.maxScrollExtent > 0 && pixels >= oldPosition.maxScrollExtent - 1;
    if (wasAtEnd && newPosition.viewportDimension < oldPosition.viewportDimension) {
      if ((pixels - newPosition.maxScrollExtent).abs() < 0.01) return true;
      correctPixels(newPosition.maxScrollExtent);
      return false;
    }
    return super.correctForNewDimensions(oldPosition, newPosition);
  }
}

class _SheetScroll extends ScrollActivity {
  _SheetScroll(super.delegate);

  @override
  bool get isScrolling => true;

  @override
  bool get shouldIgnorePointer => true;

  @override
  double get velocity => 0;
}

/// The place of the scroll view. In a bottom sheet it has no drag. In a side sheet, the content scrolls by itself.
class _NoDrag implements ScrollContext {
  _NoDrag(this.context, this.engine);

  final ScrollContext context;
  final SheetEngine engine;

  // A new position takes the place of the old one only in the same context.
  @override
  bool operator ==(Object other) => other is _NoDrag && other.context == context;

  @override
  int get hashCode => context.hashCode;

  @override
  void setCanDrag(bool value) => context.setCanDrag(engine.isSide && value);

  @override
  BuildContext? get notificationContext => context.notificationContext;

  @override
  BuildContext get storageContext => context.storageContext;

  @override
  TickerProvider get vsync => context.vsync;

  @override
  AxisDirection get axisDirection => context.axisDirection;

  @override
  double get devicePixelRatio => context.devicePixelRatio;

  @override
  void setIgnorePointer(bool value) => context.setIgnorePointer(value);

  @override
  void setSemanticsActions(Set<SemanticsAction> actions) => context.setSemanticsActions(actions);

  @override
  void saveOffset(double offset) => context.saveOffset(offset);
}
