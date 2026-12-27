import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/motion.dart';

/// The motion of a tile: its distance from its place in the grid.
///
/// The grid changes the distance when the place changes, thus the tile stays where it is on the screen and then goes to its
/// new place. During a drag, the tile follows the pointer.
class TileMotion extends ChangeNotifier {
  /// Makes the motion of one tile.
  TileMotion(this._vsync);

  final TickerProvider _vsync;
  AnimationController? _x;
  AnimationController? _y;
  Offset _held = Offset.zero;
  bool _follows = false;
  bool _isWaiting = false;
  bool _isGone = false;

  /// The spring for the next motion.
  SpringDescription? spring;

  /// False: the tile goes to its place at once, for reduced motion.
  bool animates = true;

  /// Called when the tile is at its place.
  VoidCallback? onEnd;

  /// The distance now.
  Offset get shift => _x == null ? _held : Offset(_x!.value, _y!.value);

  /// The tile follows the pointer: it paints at this distance from its place.
  void follow(Offset shift) {
    _stop();
    _follows = true;
    _held = shift;
    notifyListeners();
  }

  /// The pointer went away: the tile goes to its place.
  void release(SpringDescription spring) {
    _follows = false;
    this.spring = spring;
    _go();
  }

  /// The place of the tile changed by [distance]. The grid calls it during its layout.
  void _placeChanged(Offset distance) {
    final now = shift + distance;
    _stop();
    _held = now;
    if (_follows || _isWaiting) return;
    if (!animates) {
      _held = Offset.zero;
      return;
    }
    // A motion cannot start during the layout.
    _isWaiting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isWaiting = false;
      if (!_isGone && !_follows) _go();
    });
  }

  void _go() {
    final spring = this.spring;
    if (!animates || spring == null || shift == Offset.zero) {
      _stop();
      _held = Offset.zero;
      notifyListeners();
      onEnd?.call();
      return;
    }
    final from = shift;
    _stop();
    AnimationController make(double value) =>
        AnimationController.unbounded(vsync: _vsync, value: value, animationBehavior: AnimationBehavior.preserve)
          ..addListener(notifyListeners);
    final x = _x = make(from.dx);
    final y = _y = make(from.dy);
    Future.wait([springTo(x, 0, spring, precision: 0.5), springTo(y, 0, spring, precision: 0.5)]).then((_) {
      if (_x != x) return;
      _stop();
      _held = Offset.zero;
      onEnd?.call();
    });
  }

  void _stop() {
    _held = shift;
    _x?.dispose();
    _y?.dispose();
    _x = _y = null;
  }

  @override
  void dispose() {
    _isGone = true;
    _stop();
    super.dispose();
  }
}

/// The tiles of the files: as many columns as there is space for, from the start side.
///
/// Each tile has the width [tile], or more with a larger text. It is a square, and it is higher only when its text needs more
/// space. Then all the tiles of its row have the same height. Each child is an [UploadCell].
class UploadGrid extends MultiChildRenderObjectWidget {
  /// Makes the grid.
  const UploadGrid({
    super.key,
    required this.tile,
    required this.gap,
    this.scale = 1,
    this.overhang = 0,
    this.revision = 0,
    required super.children,
  });

  /// The width of a tile with a text of the usual size.
  final double tile;

  /// The scale of the text.
  final double scale;

  /// The space between two tiles.
  final double gap;

  /// The part of a child that is out of its tile at the top and at the end side: the target of a control at the edge.
  final double overhang;

  /// A new number gives each tile its new place with no motion, for example after new files.
  final int revision;

  @override
  RenderUploadGrid createRenderObject(BuildContext context) =>
      RenderUploadGrid(tile, gap, scale, overhang, revision, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderUploadGrid renderObject) =>
      renderObject.update(tile, gap, scale, overhang, revision, Directionality.of(context));
}

class _CellData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [UploadGrid].
class RenderUploadGrid extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _CellData>, RenderBoxContainerDefaultsMixin<RenderBox, _CellData> {
  /// Makes the grid.
  RenderUploadGrid(this._tile, this._gap, this._scale, this._overhang, this._revision, this._direction);

  double _tile;
  double _gap;
  double _scale;
  double _overhang;
  int _revision;
  TextDirection _direction;
  (double, double, double, double, int, TextDirection)? _last;

  /// Sets the properties.
  void update(double tile, double gap, double scale, double overhang, int revision, TextDirection direction) {
    if ((_tile, _gap, _scale, _overhang, _revision, _direction) == (tile, gap, scale, overhang, revision, direction)) {
      return;
    }
    _revision = revision;
    _tile = tile;
    _gap = gap;
    _scale = scale;
    _overhang = overhang;
    _direction = direction;
    markNeedsLayout();
  }

  /// The places of the children in the last layout.
  List<Offset> get slots => [for (final child in getChildrenAsList()) (child.parentData! as _CellData).offset];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CellData) child.parentData = _CellData();
  }

  /// The width of a tile. With a larger text, a tile is larger too, and two tiles have space next to each other.
  double _tileIn(double width) {
    final half = width.isFinite ? (width - _gap) / 2 : double.infinity;
    return math.min(math.max(_tile, math.min(_tile * _scale, half)).floorToDouble(), width);
  }

  int _columnsIn(double width, double tile) =>
      width.isFinite ? math.max(1, (width + _gap + 0.01) ~/ (tile + _gap)) : childCount;

  /// The layout: the size, and the place of each child.
  (Size, List<Offset>) _place(BoxConstraints constraints, Size Function(RenderBox child, BoxConstraints box) measure) {
    final children = getChildrenAsList();
    final tile = _tileIn(constraints.maxWidth);
    final columns = math.max(1, _columnsIn(constraints.maxWidth, tile));
    final width = tile + _overhang;
    final full = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : math.min(columns, children.length) * (tile + _gap) - _gap;
    final places = <Offset>[];
    var top = 0.0;
    for (var start = 0; start < children.length; start += columns) {
      final row = children.sublist(start, math.min(start + columns, children.length));
      BoxConstraints box(double height) => BoxConstraints(minWidth: width, maxWidth: width, minHeight: height);
      final heights = [for (final child in row) measure(child, box(width)).height];
      final height = heights.reduce(math.max);
      for (final (i, child) in row.indexed) {
        if (heights[i] < height) measure(child, box(height));
        final x = i * (tile + _gap);
        // The part out of the tile is at the end side.
        final left = _direction == TextDirection.ltr ? x : full - x - tile - _overhang;
        places.add(Offset(left, top - _overhang));
      }
      top += height - _overhang + _gap;
    }
    return (constraints.constrain(Size(full, math.max(0, top - _gap))), places);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _place(constraints, (child, box) => child.getDryLayout(box)).$1;

  @override
  double computeMinIntrinsicWidth(double height) => _tile;

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(0, childCount * (_tileIn(double.infinity) + _gap) - _gap);

  @override
  double computeMinIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  void performLayout() {
    final (size, places) = _place(constraints, (child, box) {
      child.layout(box, parentUsesSize: true);
      return child.size;
    });
    this.size = size;
    // A new size of the window or a new file changes the places. This is not a new sequence, thus nothing moves.
    final now = (constraints.maxWidth, _tile, _gap, _scale, _revision, _direction);
    final isSame = _last == now;
    _last = now;
    for (final (i, child) in getChildrenAsList().indexed) {
      final data = child.parentData! as _CellData;
      if (child is _RenderCell) child._placedAt(places[i], glides: isSame);
      data.offset = places[i];
    }
  }

  /// The tile that the user moves is above the other ones.
  List<RenderBox> get _fromBelow {
    final children = getChildrenAsList();
    return [
      for (final child in children)
        if (child is! _RenderCell || !child.isOnTop) child,
      for (final child in children)
        if (child is _RenderCell && child.isOnTop) child,
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _fromBelow) {
      context.paintChild(child, offset + (child.parentData! as _CellData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _fromBelow.reversed) {
      final isHit = result.addWithPaintOffset(
        offset: (child.parentData! as _CellData).offset,
        position: position,
        hitTest: (result, place) => child.hitTest(result, position: place),
      );
      if (isHit) return true;
    }
    return false;
  }

  // A part of the first row is above the grid.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (super.hitTest(result, position: position)) return true;
    if (!(Offset(0, -_overhang) & size + Offset(0, _overhang)).inflate(_overhang).contains(position)) return false;
    return hitTestChildren(result, position: position);
  }
}

/// A child of an [UploadGrid]. With a [motion], it moves to a new place.
class UploadCell extends SingleChildRenderObjectWidget {
  /// Makes the cell of one tile.
  const UploadCell({super.key, this.motion, this.isOnTop = false, required super.child});

  /// The motion.
  final TileMotion? motion;

  /// True for the tile that the user moves: it is above the other ones.
  final bool isOnTop;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCell(motion, isOnTop: isOnTop);

  @override
  void updateRenderObject(BuildContext context, covariant RenderProxyBox renderObject) =>
      (renderObject as _RenderCell).update(motion, isOnTop: isOnTop);
}

class _RenderCell extends RenderProxyBox {
  _RenderCell(this._motion, {required this.isOnTop});

  TileMotion? _motion;
  bool isOnTop;
  Offset? _slot;

  void update(TileMotion? motion, {required bool isOnTop}) {
    if (this.isOnTop != isOnTop) {
      this.isOnTop = isOnTop;
      parent?.markNeedsPaint();
    }
    if (_motion == motion) return;
    if (attached) _motion?.removeListener(_moved);
    _motion = motion;
    if (attached) motion?.addListener(_moved);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion?.addListener(_moved);
  }

  @override
  void detach() {
    _motion?.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void _placedAt(Offset slot, {required bool glides}) {
    final old = _slot;
    _slot = slot;
    if (!glides || old == null || old == slot) return;
    _motion?._placeChanged(old - slot);
  }

  Offset get _shift => _motion?.shift ?? Offset.zero;

  @override
  void paint(PaintingContext context, Offset offset) => super.paint(context, offset + _shift);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: _shift,
    position: position,
    hitTest: (result, place) => super.hitTest(result, position: place),
  );

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final shift = _shift;
    transform.translateByDouble(shift.dx, shift.dy, 0, 1);
    super.applyPaintTransform(child, transform);
  }
}

/// Puts [child] in the middle of the height, but not in the space of [top] and of [bottom]. With too little space, it is
/// higher. With [atBottom], the child is above the space of [bottom].
class CenterBetween extends SingleChildRenderObjectWidget {
  /// Makes the place.
  const CenterBetween({
    super.key,
    this.top = 0,
    this.bottom = 0,
    this.below = 0,
    this.atBottom = false,
    required super.child,
  });

  /// The space above that stays free.
  final double top;

  /// The space below that stays free.
  final double bottom;

  /// The part at the bottom of the child that does not show, for example the target of a button. It does not count for the
  /// middle.
  final double below;

  /// True puts the child at the bottom.
  final bool atBottom;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCenterBetween(top, bottom, below, atBottom: atBottom);

  @override
  void updateRenderObject(BuildContext context, covariant RenderShiftedBox renderObject) =>
      (renderObject as _RenderCenterBetween).update(top, bottom, below, atBottom: atBottom);
}

class _RenderCenterBetween extends RenderShiftedBox {
  _RenderCenterBetween(this._top, this._bottom, this._below, {required this._atBottom}) : super(null);

  double _top;
  double _bottom;
  double _below;
  bool _atBottom;

  void update(double top, double bottom, double below, {required bool atBottom}) {
    if (_top == top && _bottom == bottom && _below == below && _atBottom == atBottom) return;
    _top = top;
    _bottom = bottom;
    _below = below;
    _atBottom = atBottom;
    markNeedsLayout();
  }

  Size _outer(BoxConstraints constraints, Size child) =>
      constraints.constrain(Size(constraints.maxWidth, child.height + _top + _bottom));

  BoxConstraints _inner(BoxConstraints constraints) => BoxConstraints.tightFor(width: constraints.maxWidth);

  @override
  double computeMinIntrinsicHeight(double width) => super.computeMinIntrinsicHeight(width) + _top + _bottom;

  @override
  double computeMaxIntrinsicHeight(double width) => super.computeMaxIntrinsicHeight(width) + _top + _bottom;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _outer(constraints, child?.getDryLayout(_inner(constraints)) ?? Size.zero);

  @override
  void performLayout() {
    final child = this.child!..layout(_inner(constraints), parentUsesSize: true);
    size = _outer(constraints, child.size);
    final last = size.height - _bottom - child.size.height;
    final middle = (size.height - child.size.height + _below) / 2;
    final y = _atBottom ? last : math.max(_top, math.min(middle, last));
    (child.parentData! as BoxParentData).offset = Offset(0, y);
  }
}
