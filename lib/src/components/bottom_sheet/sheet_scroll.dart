import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'sheet_engine.dart';
import 'shows.dart';

/// The scroll of the content of a sheet. The engine of the sheet decides if a drag moves the sheet or scrolls the content,
/// thus the scroll view has no drag of its own.
///
/// The content can have more than one list, for example one for each tab. Then the list below the finger scrolls.
class SheetScrollController extends ScrollController implements SheetContent {
  /// Makes the controller for the sheet of [engine].
  SheetScrollController(this.engine);

  /// The engine of the sheet.
  final SheetEngine engine;

  /// The place of the list below the last finger.
  ScrollContext? _touched;

  Iterable<SheetScrollPosition> get _lists => positions.cast();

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
    engine.content = this;
  }

  @override
  void detach(ScrollPosition position) {
    super.detach(position);
    if (positions.isEmpty && identical(engine.content, this)) engine.content = null;
  }

  /// The list that scrolls: the list of the last touch, else the first one that shows.
  SheetScrollPosition? get list {
    if (positions.length < 2) return _lists.firstOrNull;
    final shown = _lists.where((list) => list.shows).toList();
    return shown.where((list) => list.context == _touched).firstOrNull ?? shown.firstOrNull;
  }

  /// The list around [place], else the list that scrolls.
  SheetScrollPosition? listAround(BuildContext place) {
    var around = place.findAncestorStateOfType<ScrollableState>();
    while (around != null && !positions.contains(around.position)) {
      around = around.context.findAncestorStateOfType<ScrollableState>();
    }
    return around == null ? list : around.position as SheetScrollPosition;
  }

  /// A finger goes down on [parts]. From now, the list below it scrolls, and a fling of this list stops.
  void touch(Set<Object> parts) {
    _touched = _lists.where((list) => parts.contains(list.place?.findRenderObject())).firstOrNull?.context;
    list?.stopFling();
  }

  /// The height that the content needs for all its items, less the height that it has. It is negative for a list that is
  /// shorter than its space, and null before the layout.
  double? get missing {
    double? most;
    for (final list in _lists) {
      final missing = positions.length < 2 || list.shows ? list.missing : null;
      if (missing != null) most = math.max(most ?? missing, missing);
    }
    return most;
  }

  // The content of the engine.

  @override
  double get scrolled => list?.scrolled ?? 0;

  @override
  double scrollBy(double distance) => list?.scrollBy(distance) ?? 0;

  @override
  void sideChanged() {
    for (final list in _lists) {
      list.sideChanged();
    }
  }

  @override
  void letGo(double velocity) {
    for (final list in _lists) {
      list.letGo(velocity);
    }
  }
}

/// The scroll position of the content of a sheet.
class SheetScrollPosition extends ScrollPositionWithSingleContext {
  /// Makes the position.
  SheetScrollPosition({required this.engine, required super.physics, required super.context, super.oldPosition});

  /// The engine of the sheet.
  final SheetEngine engine;

  /// The place of the scroll view in the tree.
  BuildContext? get place => context.notificationContext;

  /// True when no part around the list hides it.
  bool get shows {
    final place = this.place;
    return place != null && showsOnScreen(place);
  }

  /// The distance from the top of the content.
  double get scrolled => hasPixels && hasContentDimensions ? pixels - minScrollExtent : 0;

  /// True when the content is longer than its space.
  bool get canScroll => hasContentDimensions && maxScrollExtent > minScrollExtent;

  /// See [SheetScrollController.missing].
  double? get missing {
    if (!hasContentDimensions || !hasViewportDimension) return null;
    if (canScroll) return maxScrollExtent - minScrollExtent;
    // A list that is shorter than its space takes all the space.
    final view = _viewportIn(place?.findRenderObject());
    if (view == null) return 0;
    var extent = 0.0;
    for (var sliver = view.firstChild; sliver != null; sliver = view.childAfter(sliver)) {
      extent += sliver.geometry?.scrollExtent ?? 0;
    }
    return math.min(0, extent - viewportDimension);
  }

  static RenderViewportBase? _viewportIn(RenderObject? object) {
    if (object == null || object is RenderViewportBase) return object as RenderViewportBase?;
    RenderViewportBase? found;
    object.visitChildren((child) => found ??= _viewportIn(child));
    return found;
  }

  /// The last value of [missing] for a list that does not scroll.
  double? _missing;

  /// Flutter tells of a new height only when the list scrolls. The sheet also becomes lower with a list that shows all its items.
  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final isDone = super.applyContentDimensions(minScrollExtent, maxScrollExtent);
    final now = canScroll ? null : missing;
    if (now != null && now != _missing) {
      scheduleMicrotask(() {
        final place = this.place;
        if (place == null || !place.mounted) return;
        ScrollMetricsNotification(metrics: copyWith(), context: place).dispatch(place);
      });
    }
    _missing = now;
    return isDone;
  }

  /// Scrolls by [distance]. See [SheetContent.scrollBy].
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

  /// See [SheetContent.sideChanged].
  void sideChanged() {
    if (hasContentDimensions) context.setCanDrag(canScroll);
  }

  /// Stops a fling.
  void stopFling() {
    if (activity?.isScrolling ?? false) goIdle();
  }

  /// See [SheetContent.letGo].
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
