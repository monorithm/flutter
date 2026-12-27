import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The width of one column of a [TableGrid].
@immutable
class GridColumn {
  /// The content sets the width. A column that [wraps] can get less than its content needs, and with [limited] at most 40
  /// percent of the box while the table scrolls.
  const GridColumn({this.width, this.wraps = false, this.limited = false, this.grows = false}) : isFixed = false;

  /// A width that gets no part of the free space, for example the column of the checkboxes.
  const GridColumn.fixed(double this.width) : wraps = false, limited = false, grows = false, isFixed = true;

  /// The width from the app, or null.
  final double? width;

  /// True: the [width] is the smallest width. A longer content makes the column wider, or a longer word when it [wraps].
  final bool grows;

  /// True for a content that can have more than one line.
  final bool wraps;

  /// True for the identifier: it never covers the other columns.
  final bool limited;

  /// True: the column keeps its [width].
  final bool isFixed;

  @override
  bool operator ==(Object other) =>
      other is GridColumn &&
      other.width == width &&
      other.wraps == wraps &&
      other.limited == limited &&
      other.grows == grows &&
      other.isFixed == isFixed;

  @override
  int get hashCode => Object.hash(width, wraps, limited, grows, isFixed);
}

/// The constraints of a row: the width of the box, and the width of each column.
///
/// A widget around a row with no layout of its own, for example [MouseRegion], gives them to the row with no change.
class RowConstraints extends BoxConstraints {
  /// Makes the constraints.
  const RowConstraints({required double width, required this.columns}) : super(minWidth: width, maxWidth: width);

  /// The width of each column.
  final List<double> columns;

  @override
  bool operator ==(Object other) => other is RowConstraints && super == other && listEquals(other.columns, columns);

  @override
  int get hashCode => Object.hash(super.hashCode, Object.hashAll(columns));
}

/// The box of the rows. It scrolls in the two directions, the first row stays at the top, and the first columns of each row
/// stay at the start side.
///
/// Each child is a [GridRow], a [GridRows], or a widget with one of them that does not change the constraints.
class TableGrid extends MultiChildRenderObjectWidget {
  /// Makes the box, in the viewport builder of a [TwoDimensionalScrollable].
  const TableGrid({
    super.key,
    required this.vertical,
    required this.horizontal,
    required this.columns,
    required this.maxHeight,
    required this.revealGap,
    required this.label,
    required this.focused,
    required List<Widget> rows,
  }) : super(children: rows);

  /// The scroll position from the top.
  final ViewportOffset vertical;

  /// The scroll position from the start side.
  final ViewportOffset horizontal;

  /// The columns.
  final List<GridColumn> columns;

  /// The largest height of the box.
  final double maxHeight;

  /// The space between the header and a control that gets the focus.
  final double revealGap;

  /// The name for a screen reader.
  final String label;

  /// True while the box has the focus.
  final bool focused;

  @override
  RenderTableGrid createRenderObject(BuildContext context) => RenderTableGrid(
    vertical: vertical,
    horizontal: horizontal,
    columns: columns,
    maxHeight: maxHeight,
    revealGap: revealGap,
    label: label,
    focused: focused,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderTableGrid renderObject) => renderObject
    ..vertical = vertical
    ..horizontal = horizontal
    ..columns = columns
    ..maxHeight = maxHeight
    ..revealGap = revealGap
    ..label = label
    ..focused = focused
    ..direction = Directionality.of(context);
}

class _GridParentData extends ContainerBoxParentData<RenderBox> {}

/// The render object of [TableGrid].
class RenderTableGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridParentData>
    implements RenderAbstractViewport {
  /// Makes the render object.
  RenderTableGrid({
    required this._vertical,
    required this._horizontal,
    required this._columns,
    required this._maxHeight,
    required this.revealGap,
    required this._label,
    required this._focused,
    required this._direction,
  });

  /// See [TableGrid.revealGap].
  double revealGap;

  /// See [TableGrid.vertical].
  ViewportOffset get vertical => _vertical;
  ViewportOffset _vertical;
  set vertical(ViewportOffset value) {
    if (value == _vertical) return;
    if (attached) _vertical.removeListener(_onScroll);
    _vertical = value;
    if (attached) _vertical.addListener(_onScroll);
    markNeedsLayout();
  }

  /// See [TableGrid.horizontal].
  ViewportOffset get horizontal => _horizontal;
  ViewportOffset _horizontal;
  set horizontal(ViewportOffset value) {
    if (value == _horizontal) return;
    _horizontal = value;
    markNeedsLayout();
  }

  /// See [TableGrid.columns].
  List<GridColumn> get columns => _columns;
  List<GridColumn> _columns;
  set columns(List<GridColumn> value) {
    if (listEquals(value, _columns)) return;
    _columns = value;
    markNeedsLayout();
  }

  /// See [TableGrid.maxHeight].
  double get maxHeight => _maxHeight;
  double _maxHeight;
  set maxHeight(double value) {
    if (value == _maxHeight) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  /// See [TableGrid.label].
  String get label => _label;
  String _label;
  set label(String value) {
    if (value == _label) return;
    _label = value;
    markNeedsSemanticsUpdate();
  }

  /// See [TableGrid.focused].
  bool get focused => _focused;
  bool _focused;
  set focused(bool value) {
    if (value == _focused) return;
    _focused = value;
    markNeedsSemanticsUpdate();
  }

  /// The direction of the layout.
  TextDirection get direction => _direction;
  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  void _onScroll() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _vertical.addListener(_onScroll);
  }

  @override
  void detach() {
    _vertical.removeListener(_onScroll);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridParentData) child.parentData = _GridParentData();
  }

  @override
  bool get isRepaintBoundary => true;

  Iterable<RenderBox> get _rows sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  /// The row in a child, or null for a [GridRows].
  static RenderGridRow? _rowIn(RenderBox child) {
    RenderObject? box = child;
    while (box is RenderProxyBox && box is! RenderGridRow) {
      box = box.child;
    }
    return box is RenderGridRow ? box : null;
  }

  /// The widths for a box of [width]: each column as wide as its content, and then the free space in proportion to it. With too
  /// little space, the columns that wrap become smaller. When that is not sufficient, the table scrolls.
  List<double> _widths(double width) {
    final most = [for (final column in _columns) column.width ?? 0.0];
    final least = [...most];
    for (final child in _rows) {
      final row = _rowIn(child);
      if (row == null) continue;
      for (final (index, cell) in row.cells.indexed) {
        final column = _columns[index];
        if (column.width != null && !column.grows) continue;
        final needed = column.width != null && column.wraps
            ? cell.getMinIntrinsicWidth(double.infinity)
            : cell.getMaxIntrinsicWidth(double.infinity);
        most[index] = math.max(most[index], needed);
        if (column.wraps && !column.limited) {
          least[index] = math.max(least[index], cell.getMinIntrinsicWidth(double.infinity));
        }
      }
    }
    for (final (index, column) in _columns.indexed) {
      if (column.limited) {
        least[index] = math.min(most[index], width * 0.4);
      } else if (column.grows || (!column.wraps && column.width == null)) {
        least[index] = most[index];
      }
    }
    double sum(Iterable<double> widths) => widths.fold(0, (sum, width) => sum + width);
    final free = width - sum(most);
    if (!free.isFinite) return most;
    if (free >= 0) {
      final flexible = sum([
        for (final (index, column) in _columns.indexed)
          if (!column.isFixed) most[index],
      ]);
      if (flexible == 0) return most;
      return [
        for (final (index, column) in _columns.indexed)
          column.isFixed ? most[index] : most[index] * (1 + free / flexible),
      ];
    }
    final spare = width - sum(least);
    if (spare <= 0) return least;
    final need = sum(most) - sum(least);
    return [for (final (index, most) in most.indexed) least[index] + (most - least[index]) * spare / need];
  }

  /// The height of the header, which covers the first rows.
  double get _headerHeight => firstChild?.size.height ?? 0;

  double _contentHeight = 0;
  double _contentWidth = 0;

  double get _maxVertical => math.max(0, _contentHeight - size.height);
  double get _maxHorizontal => math.max(0, _contentWidth - size.width);

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _widths(double.infinity).fold(0, (sum, width) => sum + width);

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _layout(constraints, ChildLayoutHelper.dryLayoutChild).$1;

  (Size, double, double) _layout(BoxConstraints constraints, ChildLayouter layoutChild) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : computeMaxIntrinsicWidth(double.infinity);
    final widths = _widths(width);
    final row = RowConstraints(width: width, columns: widths);
    var height = 0.0;
    for (final child in _rows) {
      height += layoutChild(child, row).height;
    }
    final size = constraints.constrain(Size(width, math.min(height, _maxHeight)));
    return (size, height, widths.fold(0.0, (sum, width) => sum + width));
  }

  @override
  void performLayout() {
    final (size, height, width) = _layout(constraints, ChildLayoutHelper.layoutChild);
    this.size = size;
    _contentHeight = height;
    // A sum of parts can be a little more than the box.
    _contentWidth = width - size.width < 0.5 ? size.width : width;
    var y = 0.0;
    for (final child in _rows) {
      (child.parentData! as _GridParentData).offset = Offset(0, y);
      y += child.size.height;
    }
    for (final (offset, viewport, extent) in [
      (_vertical, size.height, _maxVertical),
      (_horizontal, size.width, _maxHorizontal),
    ]) {
      if (offset.hasPixels && offset.pixels > extent) offset.correctBy(extent - offset.pixels);
      offset
        ..applyViewportDimension(viewport)
        ..applyContentDimensions(0, extent);
    }
  }

  double get _scrolledDown => _vertical.hasPixels ? _vertical.pixels : 0;

  /// The place of a row now. The header stays at the top.
  Offset _placeOf(RenderBox child) =>
      child == firstChild ? Offset.zero : (child.parentData! as _GridParentData).offset - Offset(0, _scrolledDown);

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, (context, offset) {
      final header = firstChild;
      if (header == null) return;
      for (var child = childAfter(header); child != null; child = childAfter(child)) {
        final place = _placeOf(child);
        if (place.dy >= size.height) break;
        if (place.dy + child.size.height > 0) context.paintChild(child, offset + place);
      }
      context.paintChild(header, offset);
    }, oldLayer: _clip.layer);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _rows) {
      final place = _placeOf(child);
      if (!(place & child.size).contains(position)) continue;
      return result.addWithPaintOffset(
        offset: place,
        position: position,
        hitTest: (result, position) => child.hitTest(result, position: position),
      );
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final place = _placeOf(child);
    transform.translateByDouble(place.dx, place.dy, 0, 1);
  }

  @override
  Rect describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..role = SemanticsRole.table
      ..label = _label
      ..isFocused = _focused
      ..textDirection = _direction;
  }

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    // The way from the target to this box: the row, and the cell in it.
    RenderObject child = target;
    RenderGridRow? row;
    RenderObject? cell;
    while (child.parent != this) {
      final parent = child.parent!;
      if (parent is RenderGridRow) (row, cell) = (parent, child);
      child = parent;
    }
    final now = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    final isVertical = (axis ?? Axis.vertical) == Axis.vertical;
    final position = isVertical ? _vertical : _horizontal;
    final isPinned = isVertical ? child == firstChild : row == null || row.isPinned(cell! as RenderBox);
    // A part that stays in its place is always in view.
    if (isPinned) return RevealedOffset(offset: position.pixels, rect: now);
    final isLtr = _direction == TextDirection.ltr;
    final (covered, view) = isVertical
        ? (_headerHeight + revealGap, size.height)
        : (row!.pinnedWidth + revealGap, size.width);
    final (start, extent) = isVertical
        ? (now.top, now.height)
        : (isLtr ? now.left : size.width - now.right, now.width); // ignore-rule: the sides of a scroll position
    final offset = position.pixels + start - covered - (view - covered - extent) * alignment;
    final move = position.pixels - offset;
    return RevealedOffset(
      offset: offset,
      rect: now.shift(isVertical ? Offset(0, move) : Offset(isLtr ? move : -move, 0)),
    );
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    var shown = rect;
    if (descendant != null) {
      for (final (axis, position) in [(Axis.horizontal, _horizontal), (Axis.vertical, _vertical)]) {
        final leading = getOffsetToReveal(descendant, 0, rect: rect, axis: axis);
        final trailing = getOffsetToReveal(descendant, 1, rect: rect, axis: axis);
        final target = RevealedOffset.clampOffset(
          leadingEdgeOffset: leading,
          trailingEdgeOffset: trailing,
          currentOffset: position.pixels,
        );
        if (target != null) position.moveTo(target.offset, duration: duration, curve: curve);
      }
      shown = MatrixUtils.transformRect(descendant.getTransformTo(this), rect ?? descendant.paintBounds);
    }
    super.showOnScreen(rect: shown, duration: duration, curve: curve);
  }
}

/// A row of a [TableGrid]: its cells, its fill, and its line.
class GridRow extends MultiChildRenderObjectWidget {
  /// Makes a row.
  const GridRow({
    super.key,
    required this.horizontal,
    required this.pinned,
    required this.minHeight,
    required this.ground,
    required this.fill,
    required this.line,
    required this.edge,
    required this.lineWidth,
    required List<Widget> cells,
  }) : super(children: cells);

  /// The scroll position from the start side.
  final ViewportOffset horizontal;

  /// The number of cells that stay at the start side.
  final int pinned;

  /// The smallest height.
  final double minHeight;

  /// The opaque color below [fill].
  final Color ground;

  /// The color of the state.
  final Color fill;

  /// The color of the line at the bottom, or null for no line.
  final Color? line;

  /// The color of the line at the end of the cells that stay, while the table is scrolled.
  final Color edge;

  /// The width of a line.
  final double lineWidth;

  @override
  RenderGridRow createRenderObject(BuildContext context) => RenderGridRow(
    horizontal: horizontal,
    pinned: pinned,
    minHeight: minHeight,
    look: (ground: ground, fill: fill, line: line, edge: edge, lineWidth: lineWidth),
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderGridRow renderObject) => renderObject
    ..horizontal = horizontal
    ..pinned = pinned
    ..minHeight = minHeight
    ..look = (ground: ground, fill: fill, line: line, edge: edge, lineWidth: lineWidth)
    ..direction = Directionality.of(context);
}

/// The colors of a row.
typedef GridRowLook = ({Color ground, Color fill, Color? line, Color edge, double lineWidth});

/// The render object of [GridRow].
class RenderGridRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridParentData> {
  /// Makes the render object.
  RenderGridRow({
    required this._horizontal,
    required this._pinned,
    required this._minHeight,
    required this._look,
    required this._direction,
  });

  /// See [GridRow.horizontal].
  ViewportOffset get horizontal => _horizontal;
  ViewportOffset _horizontal;
  set horizontal(ViewportOffset value) {
    if (value == _horizontal) return;
    if (attached) _horizontal.removeListener(_onScroll);
    _horizontal = value;
    if (attached) _horizontal.addListener(_onScroll);
    _onScroll();
  }

  /// See [GridRow.pinned].
  int get pinned => _pinned;
  int _pinned;
  set pinned(int value) {
    if (value == _pinned) return;
    _pinned = value;
    markNeedsLayout();
  }

  /// See [GridRow.minHeight].
  double get minHeight => _minHeight;
  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  /// The colors.
  GridRowLook get look => _look;
  GridRowLook _look;
  set look(GridRowLook value) {
    if (value == _look) return;
    _look = value;
    markNeedsPaint();
  }

  /// The direction of the layout.
  TextDirection get direction => _direction;
  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  void _onScroll() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _horizontal.addListener(_onScroll);
  }

  @override
  void detach() {
    _horizontal.removeListener(_onScroll);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridParentData) child.parentData = _GridParentData();
  }

  /// The cells, from the start side.
  Iterable<RenderBox> get cells sync* {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      yield child;
    }
  }

  /// True for a cell that stays at the start side.
  bool isPinned(RenderBox cell) => cells.take(_pinned).contains(cell);

  /// The width of the cells that stay at the start side.
  double get pinnedWidth => (constraints as RowConstraints).columns.take(_pinned).fold(0, (sum, width) => sum + width);

  double _heightOf(RowConstraints constraints, ChildLayouter layoutChild) {
    var height = _minHeight;
    for (final (index, cell) in cells.indexed) {
      height = math.max(height, layoutChild(cell, BoxConstraints.tightFor(width: constraints.columns[index])).height);
    }
    return height;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      Size(constraints.maxWidth, _heightOf(constraints as RowConstraints, ChildLayoutHelper.dryLayoutChild));

  @override
  void performLayout() {
    final constraints = this.constraints as RowConstraints;
    final height = _heightOf(constraints, ChildLayoutHelper.layoutChild);
    size = Size(constraints.maxWidth, height);
    final isLtr = _direction == TextDirection.ltr;
    var start = 0.0;
    for (final (index, cell) in cells.indexed) {
      final width = constraints.columns[index];
      (cell.parentData! as _GridParentData).offset = Offset(
        isLtr ? start : size.width - start - width,
        (height - cell.size.height) / 2,
      );
      start += width;
    }
  }

  double get _scrolled => _horizontal.hasPixels ? _horizontal.pixels : 0;

  Offset _placeOf(RenderBox cell, {required bool isPinned}) {
    final offset = (cell.parentData! as _GridParentData).offset;
    return isPinned ? offset : offset - Offset(_direction == TextDirection.ltr ? _scrolled : -_scrolled, 0);
  }

  /// The place of the cells that stay.
  Rect get _pinnedArea {
    final width = pinnedWidth;
    return Rect.fromLTWH(_direction == TextDirection.ltr ? 0 : size.width - width, 0, width, size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final (:ground, :fill, :line, :edge, :lineWidth) = _look;
    final color = Paint()..color = Color.alphaBlend(fill, ground);
    canvas.drawRect(offset & size, color);
    for (final cell in cells.skip(_pinned)) {
      final place = _placeOf(cell, isPinned: false);
      if (place.dx < size.width && place.dx + cell.size.width > 0) context.paintChild(cell, offset + place);
    }
    final area = _pinnedArea;
    if (_scrolled > 0) context.canvas.drawRect(area.shift(offset), color);
    for (final cell in cells.take(_pinned)) {
      context.paintChild(cell, offset + _placeOf(cell, isPinned: true));
    }
    if (_scrolled > 0) {
      final x = _direction == TextDirection.ltr
          ? area.right - lineWidth
          : area.left; // ignore-rule: the end of the area
      context.canvas.drawRect(Rect.fromLTWH(x, 0, lineWidth, size.height).shift(offset), Paint()..color = edge);
    }
    if (line != null) {
      final rect = Rect.fromLTWH(0, size.height - lineWidth, size.width, lineWidth);
      context.canvas.drawRect(rect.shift(offset), Paint()..color = line);
    }
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final isPinned = _pinnedArea.contains(position);
    for (final cell in isPinned ? cells.take(_pinned) : cells.skip(_pinned)) {
      final hit = result.addWithPaintOffset(
        offset: _placeOf(cell, isPinned: isPinned),
        position: position,
        hitTest: (result, position) => cell.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final place = _placeOf(child, isPinned: isPinned(child));
    transform.translateByDouble(place.dx, place.dy, 0, 1);
  }
}

/// Rows of a [TableGrid] that are one child, for example the shapes of the rows that load.
class GridRows extends MultiChildRenderObjectWidget {
  /// Makes the part.
  const GridRows({super.key, required List<Widget> rows}) : super(children: rows);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGridRows();
}

class _RenderGridRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridParentData) child.parentData = _GridParentData();
  }

  double _layout(BoxConstraints constraints, ChildLayouter layoutChild, [void Function(RenderBox, double)? place]) {
    var y = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final size = layoutChild(child, constraints);
      place?.call(child, y);
      y += size.height;
    }
    return y;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      Size(constraints.maxWidth, _layout(constraints, ChildLayoutHelper.dryLayoutChild));

  @override
  void performLayout() => size = Size(
    constraints.maxWidth,
    _layout(
      constraints,
      ChildLayoutHelper.layoutChild,
      (child, y) => (child.parentData! as _GridParentData).offset = Offset(0, y),
    ),
  );

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
