import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The boxes of a code in one row, from left to right in each direction of the layout. The text of the system is below the
/// box of the next digit, thus its menu opens at that box.
///
/// On a narrow screen, the boxes get narrower, then the gaps. A box is narrower than [minBoxWidth] only when the code has too
/// many digits for the screen. All boxes have the same size.
class CodeRow extends MultiChildRenderObjectWidget {
  /// Puts [entry] below the box at [position] of [boxes].
  CodeRow({
    super.key,
    required this.position,
    required this.boxWidth,
    required this.minBoxWidth,
    required this.gap,
    required this.minGap,
    required Widget entry,
    required List<Widget> boxes,
  }) : super(children: [entry, ...boxes]);

  /// The box that gets the next digit.
  final int position;

  /// The width of a box, when there is sufficient space.
  final double boxWidth;

  /// The width of a target.
  final double minBoxWidth;

  /// The gap between two boxes, when there is sufficient space.
  final double gap;

  /// The smallest gap.
  final double minGap;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderCodeRow()..take(this);

  @override
  void updateRenderObject(BuildContext context, RenderCodeRow renderObject) => renderObject.take(this);
}

class _CodeParentData extends ContainerBoxParentData<RenderBox> {}

/// The layout of a [CodeRow].
class RenderCodeRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CodeParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CodeParentData> {
  ({int position, double boxWidth, double minBoxWidth, double gap, double minGap})? _look;

  /// Takes the properties of [row].
  void take(CodeRow row) {
    final look = (
      position: row.position,
      boxWidth: row.boxWidth,
      minBoxWidth: row.minBoxWidth,
      gap: row.gap,
      minGap: row.minGap,
    );
    if (look == _look) return;
    _look = look;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CodeParentData) child.parentData = _CodeParentData();
  }

  /// The number of the boxes.
  int get _count => childCount - 1;

  /// The width of a box, and the gap, in [space].
  (double, double) _widthsIn(double space) {
    final (position: _, :boxWidth, :minBoxWidth, :gap, :minGap) = _look!;
    double widthWith(double gap) => (space - (_count - 1) * gap) / _count;
    final wide = math.min(boxWidth, widthWith(gap));
    if (wide >= minBoxWidth) return (wide, gap);
    final less = (space - _count * minBoxWidth) / (_count - 1);
    return less >= minGap ? (minBoxWidth, less) : (math.max(0, widthWith(minGap)), minGap);
  }

  double _heightOf(double width) {
    var height = 0.0;
    for (var box = childAfter(firstChild!); box != null; box = childAfter(box)) {
      height = math.max(height, box.getMaxIntrinsicHeight(width));
    }
    return height;
  }

  Size _sizeOf(double width, double gap) => Size(_count * width + (_count - 1) * gap, _heightOf(width));

  @override
  void performLayout() {
    final (width, gap) = _widthsIn(constraints.maxWidth);
    final Size(:height) = size = constraints.constrain(_sizeOf(width, gap));
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(BoxConstraints.tightFor(width: width, height: height));
      // The first child is the text of the system.
      final place = child == firstChild ? _look!.position : index++;
      (child.parentData! as _CodeParentData).offset = Offset(place * (width + gap), 0);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (width, gap) = _widthsIn(constraints.maxWidth);
    return constraints.constrain(_sizeOf(width, gap));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _count * _look!.minBoxWidth + (_count - 1) * _look!.minGap;

  @override
  double computeMaxIntrinsicWidth(double height) => _count * _look!.boxWidth + (_count - 1) * _look!.gap;

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightOf(_widthsIn(width).$1);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      childAfter(firstChild!)?.getDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final (width, _) = _widthsIn(constraints.maxWidth);
    final height = constraints.constrainHeight(_heightOf(width));
    return childAfter(firstChild!)?.getDryBaseline(BoxConstraints.tightFor(width: width, height: height), baseline);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
