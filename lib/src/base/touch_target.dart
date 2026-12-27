import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';

/// Makes the target of a control as large as the minimum target of the density, and does not change its look.
///
/// The target takes space in the layout, because a widget gets no press outside the box of its parent. A parent that must
/// show a smaller gap makes its own padding smaller.
class TouchTarget extends StatelessWidget {
  /// Puts [child] in the center of a target.
  const TouchTarget({super.key, this.size, this.alignment = Alignment.center, required this.child});

  /// The minimum target. The default is `size.targetMin` on each axis.
  final Size? size;

  /// The place of the control in its target.
  final AlignmentGeometry alignment;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) => _Target(
    minimum: size ?? Size.square(context.mono.size.targetMin),
    alignment: alignment.resolve(Directionality.maybeOf(context)),
    child: child,
  );
}

class _Target extends SingleChildRenderObjectWidget {
  const _Target({required this.minimum, required this.alignment, super.child});

  final Size minimum;
  final Alignment alignment;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTarget(minimum, alignment);

  @override
  void updateRenderObject(BuildContext context, _RenderTarget renderObject) => renderObject
    ..minimum = minimum
    ..alignment = alignment;
}

class _RenderTarget extends RenderShiftedBox {
  _RenderTarget(this._minimum, this._alignment) : super(null);

  Size _minimum;
  set minimum(Size value) {
    if (_minimum == value) return;
    _minimum = value;
    markNeedsLayout();
  }

  Alignment _alignment;
  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  // The control keeps its own size. A width from the parent, for example of a stretched column, goes to the control.
  BoxConstraints _inner(BoxConstraints constraints) => BoxConstraints(
    minWidth: constraints.hasTightWidth ? constraints.minWidth : 0,
    maxWidth: constraints.maxWidth,
    maxHeight: constraints.maxHeight,
  );

  Size _outer(BoxConstraints constraints, Size child) =>
      constraints.constrain(Size(math.max(child.width, _minimum.width), math.max(child.height, _minimum.height)));

  @override
  double computeMinIntrinsicWidth(double height) => math.max(super.computeMinIntrinsicWidth(height), _minimum.width);

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(super.computeMaxIntrinsicWidth(height), _minimum.width);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(super.computeMinIntrinsicHeight(width), _minimum.height);

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(super.computeMaxIntrinsicHeight(width), _minimum.height);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _outer(constraints, child?.getDryLayout(_inner(constraints)) ?? Size.zero);

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final child = this.child;
    if (child == null) return null;
    final inner = _inner(constraints);
    final own = child.getDryBaseline(inner, baseline);
    if (own == null) return null;
    final size = child.getDryLayout(inner);
    return own + _alignment.alongOffset(_outer(constraints, size) - size as Offset).dy;
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(_minimum);
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    size = _outer(constraints, child.size);
    (child.parentData! as BoxParentData).offset = _alignment.alongOffset(size - child.size as Offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (super.hitTest(result, position: position)) return true;
    final child = this.child;
    if (child == null || child.size.isEmpty) return false;
    // A press next to the control goes to the nearest point of the control.
    final offset = (child.parentData! as BoxParentData).offset;
    final near = Offset(
      (position.dx - offset.dx).clamp(0, child.size.width - 0.01),
      (position.dy - offset.dy).clamp(0, child.size.height - 0.01),
    );
    return result.addWithRawTransform(
      transform: Matrix4.translationValues(near.dx - position.dx, near.dy - position.dy, 0),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
