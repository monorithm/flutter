import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A text with a number that never breaks. In a place that is narrower than its longest word, the text becomes smaller.
///
/// Flutter breaks a word that is too long at any character, and "18,420." on one line is a different amount.
class WholeNumber extends SingleChildRenderObjectWidget {
  /// Keeps the numbers of [child] in one piece.
  const WholeNumber({super.key, this.caretSpace = 0, required Widget super.child});

  /// The space that an editable text keeps next to its longest word. A text with no caret has none.
  final double caretSpace;

  @override
  RenderWholeNumber createRenderObject(BuildContext context) => RenderWholeNumber(caretSpace);

  @override
  void updateRenderObject(BuildContext context, RenderWholeNumber renderObject) => renderObject.caretSpace = caretSpace;
}

/// The render object of a [WholeNumber].
class RenderWholeNumber extends RenderProxyBox {
  /// Makes the render object.
  RenderWholeNumber([this._caretSpace = 0]);

  double _caretSpace;
  double _scale = 1;

  /// The space that an editable text keeps next to its longest word.
  set caretSpace(double space) {
    if (space == _caretSpace) return;
    _caretSpace = space;
    markNeedsLayout();
  }

  /// True when the text has its full size. A grid of cards reads it after the layout.
  bool get fits => _scale == 1;

  BoxConstraints _inner(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth || child == null) return constraints;
    // One pixel is for the part of a pixel in the width of a word.
    final word = (child!.getMinIntrinsicWidth(double.infinity) + _caretSpace).ceilToDouble();
    return word <= constraints.maxWidth
        ? constraints
        : BoxConstraints(maxWidth: word, maxHeight: constraints.maxHeight);
  }

  static double _scaleOf(Size inner, BoxConstraints constraints) =>
      inner.width <= constraints.maxWidth ? 1 : constraints.maxWidth / inner.width;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    _scale = _scaleOf(child.size, constraints);
    size = constraints.constrain(child.size * _scale);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final inner = child.getDryLayout(_inner(constraints));
    return constraints.constrain(inner * _scaleOf(inner, constraints));
  }

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final inner = _inner(constraints);
    final line = child?.getDryBaseline(inner, baseline);
    return line == null ? null : line * _scaleOf(child!.getDryLayout(inner), constraints);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = child?.getDistanceToActualBaseline(baseline);
    return line == null ? null : line * _scale;
  }

  double _heightFor(double width) => getDryLayout(BoxConstraints(maxWidth: math.max(0, width))).height;

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  Matrix4 get _transform => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(
    transform: _transform,
    position: position,
    hitTest: (result, position) => super.hitTestChildren(result, position: position),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (fits) {
      layer = null;
      super.paint(context, offset);
    } else {
      layer = context.pushTransform(
        needsCompositing,
        offset,
        _transform,
        super.paint,
        oldLayer: layer as TransformLayer?,
      );
    }
  }
}
