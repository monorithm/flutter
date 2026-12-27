import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../base/whole_number.dart';
import '../../theme/mono_theme.dart';

/// Cards in columns, with a gap of 16 px. The cards of a row have the same height.
///
/// The cards are in one column from a text size of 160 %, and also when the value of a stat card is wider than its column. Their
/// sequence does not change, and each card keeps its state.
///
/// Give the number of [columns], or give [minWidth]: the grid then selects the number from its own width.
///
/// ```dart
/// MonoCardGrid(minWidth: 220, children: cards)
/// ```
class MonoCardGrid extends StatelessWidget {
  /// Puts [children] in columns.
  const MonoCardGrid({super.key, this.columns, this.minWidth, required this.children})
    : assert(columns == null || columns > 0, 'A grid has one column or more'),
      assert(minWidth == null || minWidth > 0, 'The smallest width of a card is more than 0');

  /// The number of columns. With [minWidth], it is the largest number, and null gives no limit. With no [minWidth], null gives
  /// 2 columns.
  final int? columns;

  /// The smallest width of a card. The grid has as many columns as its own width has space for, thus it is also correct next to
  /// an open side sheet. With no [columns], it has no more columns than cards. In a place that is narrower than this width, it
  /// has one column.
  final double? minWidth;

  /// The cards.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Columns(
    columns: isLargeText(context) ? 1 : columns ?? (minWidth == null ? 2 : math.max(1, children.length)),
    minWidth: minWidth ?? 0,
    gap: context.mono.space.x4,
    direction: Directionality.of(context),
    children: children,
  );
}

class _Columns extends MultiChildRenderObjectWidget {
  const _Columns({
    required this.columns,
    required this.minWidth,
    required this.gap,
    required this.direction,
    required super.children,
  });

  final int columns;
  final double minWidth;
  final double gap;
  final TextDirection direction;

  @override
  _RenderColumns createRenderObject(BuildContext context) => _RenderColumns(columns, minWidth, gap, direction);

  @override
  void updateRenderObject(BuildContext context, _RenderColumns renderObject) =>
      renderObject.update(columns, minWidth, gap, direction);
}

class _ColumnsParentData extends ContainerBoxParentData<RenderBox> {}

/// Each card is a direct child for each number of columns. Thus a card keeps its state when the user turns the phone.
class _RenderColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ColumnsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ColumnsParentData> {
  _RenderColumns(this._columns, this._minWidth, this._gap, this._direction);

  int _columns;
  double _minWidth;
  double _gap;
  TextDirection _direction;

  void update(int columns, double minWidth, double gap, TextDirection direction) {
    if (columns == _columns && minWidth == _minWidth && gap == _gap && direction == _direction) return;
    _columns = columns;
    _minWidth = minWidth;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ColumnsParentData) child.parentData = _ColumnsParentData();
  }

  /// The number of columns that have the smallest width in [width].
  int _columnsIn(double width) {
    if (_minWidth == 0 || width.isInfinite) return _columns;
    final fit = (width + _gap + precisionErrorTolerance) ~/ (_minWidth + _gap);
    return fit.clamp(1, _columns);
  }

  double _widthOf(double width, int columns) => math.max(0, (width - _gap * (columns - 1)) / columns);

  /// The height of all rows. [heightOf] gives the height of a card, and [onRow] gets each row with its top and its height.
  double _rows(
    int columns,
    double Function(RenderBox card) heightOf, [
    void Function(List<RenderBox> row, double top, double height)? onRow,
  ]) {
    final cards = getChildrenAsList();
    var top = 0.0;
    for (var first = 0; first < cards.length; first += columns) {
      final row = cards.sublist(first, math.min(first + columns, cards.length));
      final height = row.map(heightOf).fold(0.0, math.max);
      if (first > 0) top += _gap;
      onRow?.call(row, top, height);
      top += height;
    }
    return top;
  }

  double _place(double width, int columns) {
    final side = _widthOf(width, columns);
    double layOut(RenderBox card, double height) {
      // Not a tight size: a card that becomes higher must tell it to the grid.
      card.layout(BoxConstraints(minWidth: side, maxWidth: side, minHeight: height), parentUsesSize: true);
      return card.size.height;
    }

    return _rows(columns, (card) => layOut(card, 0), (row, top, height) {
      for (final (index, card) in row.indexed) {
        if (card.size.height < height) layOut(card, height);
        final start = index * (side + _gap);
        (card.parentData! as _ColumnsParentData).offset = Offset(
          _direction == TextDirection.ltr ? start : width - start - side,
          top,
        );
      }
    });
  }

  /// True when a number in the cards is wider than its place.
  bool get _cutsNumber {
    var found = false;
    void visit(RenderObject child) {
      if (found) return;
      if (child is RenderWholeNumber) {
        found = !child.fits;
      } else {
        child.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return found;
  }

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'A MonoCardGrid needs a width, for example from an Expanded in a Row');
    final width = constraints.maxWidth;
    final columns = _columnsIn(width);
    var height = _place(width, columns);
    if (columns > 1 && _cutsNumber) height = _place(width, 1);
    size = constraints.constrain(Size(width, height));
  }

  // Only the layout itself knows the space of a number. Thus these methods do not look at the numbers.

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final columns = _columnsIn(constraints.maxWidth);
    final card = BoxConstraints.tightFor(width: _widthOf(constraints.maxWidth, columns));
    return constraints.constrain(
      Size(constraints.maxWidth, _rows(columns, (child) => child.getDryLayout(card).height)),
    );
  }

  double _intrinsicWidth(int columns, double Function(RenderBox card) widthOf) =>
      getChildrenAsList().map(widthOf).fold(0.0, math.max) * columns + _gap * (columns - 1);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth(_minWidth == 0 ? _columns : 1, (card) => card.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth(_columns, (card) => math.max(_minWidth, card.getMaxIntrinsicWidth(double.infinity)));

  double _intrinsicHeight(double width) {
    final columns = _columnsIn(width);
    return _rows(columns, (card) => card.getMaxIntrinsicHeight(_widthOf(width, columns)));
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
