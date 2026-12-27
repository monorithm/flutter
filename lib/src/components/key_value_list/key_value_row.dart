import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A key and its value on one line. Their first lines have the same baseline.
///
/// The key has half of the width or less. Next to a text, the key keeps its width, and the text wraps. Next to a number, the
/// number keeps its width, and the key wraps.
class KeyValueRow extends SlottedMultiChildRenderObjectWidget<KeyValuePart, RenderBox> {
  /// Puts [value] at the end side of the line of [label].
  const KeyValueRow({super.key, required this.label, required this.value, required this.gap, this.isNumber = false});

  /// The key.
  final Widget label;

  /// The value.
  final Widget value;

  /// The horizontal gap.
  final double gap;

  /// True: the value stays on one line.
  final bool isNumber;

  @override
  Iterable<KeyValuePart> get slots => KeyValuePart.values;

  @override
  Widget childForSlot(KeyValuePart slot) => switch (slot) {
    KeyValuePart.label => label,
    KeyValuePart.value => value,
  };

  @override
  RenderKeyValueRow createRenderObject(BuildContext context) =>
      RenderKeyValueRow(gap: gap, isNumber: isNumber, direction: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderKeyValueRow renderObject) => renderObject
    ..gap = gap
    ..isNumber = isNumber
    ..direction = Directionality.of(context);
}

/// The two parts of a [KeyValueRow].
enum KeyValuePart {
  /// The key.
  label,

  /// The value.
  value,
}

typedef _Layout = ({Size size, Size label, Size value, double labelTop, double valueTop});

/// The layout of a [KeyValueRow].
class RenderKeyValueRow extends RenderBox with SlottedContainerRenderObjectMixin<KeyValuePart, RenderBox> {
  /// Makes the layout.
  RenderKeyValueRow({required this._gap, required this._isNumber, required this._direction});

  // A text can wrap when it gets only its exact width, because the widths of its letters are not whole numbers.
  static const double _slack = 1;

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  bool _isNumber;
  set isNumber(bool value) {
    if (value == _isNumber) return;
    _isNumber = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _label => childForSlot(KeyValuePart.label)!;
  RenderBox get _value => childForSlot(KeyValuePart.value)!;

  @override
  Iterable<RenderBox> get children => [?childForSlot(KeyValuePart.label), ?childForSlot(KeyValuePart.value)];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  _Layout _arrange(
    double width,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
    double? Function(RenderBox child, BoxConstraints constraints) baseline,
  ) {
    final wish = _label.getMaxIntrinsicWidth(double.infinity) + _slack;
    var labelWidth = math.min(wish, width / 2);
    var valueWidth = math.max<double>(0, width - _gap - labelWidth);
    if (_isNumber && width.isFinite) {
      final number = _value.getMaxIntrinsicWidth(double.infinity) + _slack;
      final rest = width - _gap - number;
      if (rest >= math.min(labelWidth, width / 4)) {
        labelWidth = math.min(labelWidth, rest);
        valueWidth = number;
      } else {
        // A very long number leaves a part of the line for the key, and only then it wraps. No text covers the other one.
        labelWidth = math.min(labelWidth, width / 4);
        valueWidth = math.max(0, width - _gap - labelWidth);
      }
    }
    final labelLimits = BoxConstraints(maxWidth: labelWidth);
    final valueLimits = BoxConstraints(maxWidth: valueWidth);
    final label = measure(_label, labelLimits);
    final value = measure(_value, valueLimits);
    final labelLine = baseline(_label, labelLimits) ?? label.height;
    final valueLine = baseline(_value, valueLimits) ?? value.height;
    final line = math.max(labelLine, valueLine);
    final (labelTop, valueTop) = (line - labelLine, line - valueLine);
    return (
      size: Size(
        width.isFinite ? width : label.width + _gap + value.width,
        math.max(labelTop + label.height, valueTop + value.height),
      ),
      label: label,
      value: value,
      labelTop: labelTop,
      valueTop: valueTop,
    );
  }

  _Layout _dry(double width) => _arrange(
    width,
    (child, constraints) => child.getDryLayout(constraints),
    (child, constraints) => child.getDryBaseline(constraints, TextBaseline.alphabetic),
  );

  @override
  void performLayout() {
    final layout = _arrange(
      constraints.maxWidth,
      (child, constraints) => (child..layout(constraints, parentUsesSize: true)).size,
      (child, _) => child.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true),
    );
    size = constraints.constrain(layout.size);
    final isLtr = _direction == TextDirection.ltr;
    (_label.parentData! as BoxParentData).offset = Offset(isLtr ? 0 : size.width - layout.label.width, layout.labelTop);
    (_value.parentData! as BoxParentData).offset = Offset(isLtr ? size.width - layout.value.width : 0, layout.valueTop);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(_dry(constraints.maxWidth).size);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = _label.getDistanceToActualBaseline(baseline);
    return line == null ? null : line + (_label.parentData! as BoxParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final layout = _dry(constraints.maxWidth);
    final line = _label.getDryBaseline(BoxConstraints(maxWidth: layout.label.width), baseline);
    return line == null ? null : line + layout.labelTop;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _gap + 2 * math.max(_label.getMinIntrinsicWidth(double.infinity), _value.getMinIntrinsicWidth(double.infinity));

  // The key has only half of the width, thus a long key needs two times its width.
  @override
  double computeMaxIntrinsicWidth(double height) {
    final label = _label.getMaxIntrinsicWidth(double.infinity) + _slack;
    return math.max(2 * label, label + _gap + _value.getMaxIntrinsicWidth(double.infinity) + _slack);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _dry(width).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _dry(width).size.height;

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
        hitTest: (result, position) => child.hitTest(result, position: position),
      );
      if (isHit) return true;
    }
    return false;
  }
}
