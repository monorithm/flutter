import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// The scroll of the pages in one direction.
///
/// A scroll view for two directions ends the scroll of a finger each time that its content gets a different size. Here this is
/// usual: a zoom moves, or a page that comes near gets its height. Thus the scroll view learns only one time that the user can
/// scroll it.
///
/// Such a scroll view also takes the movement of a finger for a direction with no scroll. Here the pages do not move to the side
/// at 100 %.
class DocumentScroll extends ScrollController {
  /// Makes the controller.
  DocumentScroll({super.debugLabel});

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      super.createScrollPosition(_Fits(parent: physics), _Once(context), oldPosition);
}

/// The scroll of the platform, but pages that fit in a direction do not move in it.
class _Fits extends ScrollPhysics {
  const _Fits({super.parent});

  static bool _fits(ScrollMetrics position) =>
      position.minScrollExtent == position.maxScrollExtent && position.pixels == position.minScrollExtent;

  @override
  _Fits applyTo(ScrollPhysics? ancestor) => _Fits(parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      _fits(position) ? 0 : super.applyPhysicsToUserOffset(position, offset);

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) =>
      _fits(position) ? null : super.createBallisticSimulation(position, velocity);
}

/// The scroll view, with one call of [setCanDrag].
class _Once implements ScrollContext {
  _Once(this._view);

  final ScrollContext _view;
  bool _canDrag = false;

  @override
  void setCanDrag(bool value) {
    if (!value || _canDrag) return;
    _canDrag = true;
    _view.setCanDrag(true);
  }

  @override
  BuildContext? get notificationContext => _view.notificationContext;

  @override
  BuildContext get storageContext => _view.storageContext;

  @override
  TickerProvider get vsync => _view.vsync;

  @override
  AxisDirection get axisDirection => _view.axisDirection;

  @override
  double get devicePixelRatio => _view.devicePixelRatio;

  @override
  void setIgnorePointer(bool value) => _view.setIgnorePointer(value);

  @override
  void setSemanticsActions(Set<SemanticsAction> actions) => _view.setSemanticsActions(actions);

  @override
  void saveOffset(double offset) => _view.saveOffset(offset);
}
