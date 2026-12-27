import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'prose_look.dart';

/// The two children of a [ProseLine].
enum ProseSlot {
  /// The number of the item.
  number,

  /// The text or the list.
  text,
}

/// A part of a list after its indent: the text of an item with its number, or the list of the second level.
///
/// The indent takes only a part of the width. A number that is wider than its space is then above the text.
class ProseLine extends SlottedMultiChildRenderObjectWidget<ProseSlot, RenderBox> {
  /// Puts [child] after [indent].
  const ProseLine({super.key, required this.indent, this.gap = 0, this.number, required this.child});

  /// The space at the start side, when the width is sufficient.
  final double indent;

  /// The space between the number and the text.
  final double gap;

  /// The number of the item.
  final Widget? number;

  /// The text or the list.
  final Widget child;

  @override
  Iterable<ProseSlot> get slots => ProseSlot.values;

  @override
  Widget? childForSlot(ProseSlot slot) => slot == ProseSlot.number ? number : child;

  @override
  SlottedContainerRenderObjectMixin<ProseSlot, RenderBox> createRenderObject(BuildContext context) =>
      _RenderProseLine(indent, gap, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, SlottedContainerRenderObjectMixin<ProseSlot, RenderBox> renderObject) =>
      (renderObject as _RenderProseLine).update(indent, gap, Directionality.of(context));
}

typedef _Places = ({Size size, Offset number, Offset text});

class _RenderProseLine extends RenderBox with SlottedContainerRenderObjectMixin<ProseSlot, RenderBox> {
  _RenderProseLine(this._indent, this._gap, this._direction);

  double _indent;
  double _gap;
  TextDirection _direction;

  void update(double indent, double gap, TextDirection direction) {
    if (indent == _indent && gap == _gap && direction == _direction) return;
    _indent = indent;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  RenderBox? get _number => childForSlot(ProseSlot.number);
  RenderBox get _text => childForSlot(ProseSlot.text)!;

  _Places _places(double maxWidth, ChildLayouter layout) {
    final start = ProseLook.indentIn(maxWidth, _indent);
    final number = _number == null ? Size.zero : layout(_number!, BoxConstraints(maxWidth: maxWidth));
    final space = math.max<double>(0, maxWidth - start);
    final text = layout(_text, BoxConstraints(minWidth: space.isFinite ? space : 0, maxWidth: space));
    final top = start < _indent && number.width + _gap > start ? number.height : 0.0;
    final width = maxWidth.isFinite ? maxWidth : start + text.width;
    final x = top > 0 ? 0.0 : math.max<double>(0, start - _gap - number.width);
    final isLtr = _direction == TextDirection.ltr;
    return (
      size: Size(width, math.max(top + text.height, number.height)),
      number: Offset(isLtr ? x : width - x - number.width, 0),
      text: Offset(isLtr ? start : 0, top),
    );
  }

  static void _put(RenderBox child, Offset offset) => (child.parentData! as BoxParentData).offset = offset;

  @override
  void performLayout() {
    final (:size, :number, :text) = _places(constraints.maxWidth, ChildLayoutHelper.layoutChild);
    if (_number case final child?) _put(child, number);
    _put(_text, text);
    this.size = constraints.constrain(size);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(_places(constraints.maxWidth, ChildLayoutHelper.dryLayoutChild).size);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final places = _places(constraints.maxWidth, ChildLayoutHelper.dryLayoutChild);
    final space = math.max<double>(0, constraints.maxWidth - ProseLook.indentIn(constraints.maxWidth, _indent));
    final own = _text.getDryBaseline(BoxConstraints(minWidth: space.isFinite ? space : 0, maxWidth: space), baseline);
    return own == null ? null : places.text.dy + own;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final own = _text.getDistanceToActualBaseline(baseline);
    return own == null ? null : (_text.parentData! as BoxParentData).offset.dy + own;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _indent + _text.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => _indent + _text.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _places(width, ChildLayoutHelper.dryLayoutChild).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children) {
      final isHit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, place) => child.hitTest(result, position: place),
      );
      if (isHit) return true;
    }
    return false;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('indent', _indent));
  }
}
