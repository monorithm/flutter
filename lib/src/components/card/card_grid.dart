import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../base/whole_number.dart';
import '../../theme/mono_theme.dart';

/// Cards in columns, with a gap of 16 px. The cards of a row have the same height.
///
/// The cards are in one column from a text size of 160 %, and also when the value of a stat card is wider than its column. Their
/// sequence does not change, and each card keeps its state.
class MonoCardGrid extends StatelessWidget {
  /// Puts [children] in [columns].
  const MonoCardGrid({super.key, this.columns = 2, required this.children})
    : assert(columns > 0, 'A grid has one column or more');

  /// The number of columns. Select it from the width of the window.
  final int columns;

  /// The cards.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Columns(
    columns: isLargeText(context) ? 1 : columns,
    gap: context.mono.space.x4,
    direction: Directionality.of(context),
    children: children,
  );
}

class _Columns extends MultiChildRenderObjectWidget {
  const _Columns({required this.columns, required this.gap, required this.direction, required super.children});

  final int columns;
  final double gap;
  final TextDirection direction;

  @override
  _RenderColumns createRenderObject(BuildContext context) => _RenderColumns(columns, gap, direction);

  @override
  void updateRenderObject(BuildContext context, _RenderColumns renderObject) =>
      renderObject.update(columns, gap, direction);
}

class _ColumnsParentData extends ContainerBoxParentData<RenderBox> {}

/// Each card is a direct child for each number of columns. Thus a card keeps its state when the user turns the phone.
class _RenderColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ColumnsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ColumnsParentData> {
  _RenderColumns(this._columns, this._gap, this._direction);

  int _columns;
  double _gap;
  TextDirection _direction;

  void update(int columns, double gap, TextDirection direction) {
    if (columns == _columns && gap == _gap && direction == _direction) return;
    _columns = columns;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ColumnsParentData) child.parentData = _ColumnsParentData();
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
    var height = _place(width, _columns);
    if (_columns > 1 && _cutsNumber) height = _place(width, 1);
    size = constraints.constrain(Size(width, height));
  }

  // Only the layout itself knows the space of a number. Thus these methods use the number of columns of the app.

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final card = BoxConstraints.tightFor(width: _widthOf(constraints.maxWidth, _columns));
    return constraints.constrain(
      Size(constraints.maxWidth, _rows(_columns, (child) => child.getDryLayout(card).height)),
    );
  }

  double _intrinsicWidth(double Function(RenderBox card) widthOf) =>
      getChildrenAsList().map(widthOf).fold(0.0, math.max) * _columns + _gap * (_columns - 1);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth((card) => card.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth((card) => card.getMaxIntrinsicWidth(double.infinity));

  double _intrinsicHeight(double width) =>
      _rows(_columns, (card) => card.getMaxIntrinsicHeight(_widthOf(width, _columns)));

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
