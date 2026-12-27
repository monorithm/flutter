import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The chips of the values, and then the text on the same line. The text gets the rest of the line. With less than [minWidth],
/// it goes to the next line.
class ChipFlow extends MultiChildRenderObjectWidget {
  /// Makes the lines from [chips] and [entry].
  ChipFlow({
    super.key,
    required List<Widget> chips,
    required Widget entry,
    required this.gap,
    required this.minWidth,
    required this.lineHeight,
    required this.edge,
  }) : super(children: [...chips, entry]);

  /// The space before a chip. Two times this space is between two chips.
  final double gap;

  /// The smallest width of the text.
  final double minWidth;

  /// The smallest height of a line.
  final double lineHeight;

  /// The line of the box above the first line and below the last one. A chip has this height more than its line at its two
  /// sides, thus its target can go over the line of the box.
  final double edge;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderChipFlow(gap, minWidth, lineHeight, edge, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderChipFlow).set(
    gap: gap,
    minWidth: minWidth,
    lineHeight: lineHeight,
    edge: edge,
    direction: Directionality.of(context),
  );
}

class _FlowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderChipFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FlowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FlowParentData> {
  _RenderChipFlow(this._gap, this._minWidth, this._lineHeight, this._edge, this._direction);

  double _gap;
  double _minWidth;
  double _lineHeight;
  double _edge;
  TextDirection _direction;

  void set({
    required double gap,
    required double minWidth,
    required double lineHeight,
    required double edge,
    required TextDirection direction,
  }) {
    final next = (gap, minWidth, lineHeight, edge, direction);
    if (next == (_gap, _minWidth, _lineHeight, _edge, _direction)) return;
    _gap = gap;
    _minWidth = minWidth;
    _lineHeight = lineHeight;
    _edge = edge;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FlowParentData) child.parentData = _FlowParentData();
  }

  Size _layout(BoxConstraints constraints, ChildLayouter layoutChild, {bool places = false}) {
    final width = constraints.maxWidth;
    assert(width.isFinite, 'The field needs a width.');
    var y = _edge;
    var x = 0.0;
    var height = _lineHeight;
    final line = <(RenderBox, Size, double)>[];
    void endLine() {
      if (places) {
        for (final (child, size, start) in line) {
          (child.parentData! as _FlowParentData).offset = Offset(
            _direction == TextDirection.ltr ? start : width - start - size.width,
            y + (height - size.height) / 2,
          );
        }
      }
      y += height;
      line.clear();
      x = 0;
      height = _lineHeight;
    }

    for (var child = firstChild; child != lastChild; child = childAfter(child)) {
      final size = layoutChild(child!, BoxConstraints(maxWidth: math.max(0, width - _gap)));
      final before = line.isEmpty ? _gap : 2 * _gap;
      if (line.isNotEmpty && x + before + size.width > width) endLine();
      final start = x + (line.isEmpty ? _gap : 2 * _gap);
      line.add((child, size, start));
      x = start + size.width;
      height = math.max(height, size.height - 2 * _edge);
    }
    final before = line.isEmpty ? 0.0 : _gap;
    if (line.isNotEmpty && _minWidth > 0 && width - x - before < _minWidth) endLine();
    final start = line.isEmpty ? 0.0 : x + _gap;
    final size = layoutChild(lastChild!, BoxConstraints.tightFor(width: math.max(0, width - start)));
    line.add((lastChild!, size, start));
    height = math.max(height, size.height);
    endLine();
    return constraints.constrain(Size(width, y + _edge));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _minWidth;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getChildrenAsList().fold(0, (width, child) => width + 2 * _gap + child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void performLayout() => size = _layout(constraints, ChildLayoutHelper.layoutChild, places: true);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
