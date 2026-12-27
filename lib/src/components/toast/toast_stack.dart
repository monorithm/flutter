import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The toasts above each other, the last one at the bottom. A toast that goes out keeps its place, and the others close up.
///
/// The layout knows the new places immediately. The toasts then move to them with [mover], only as a paint.
class ToastStack extends MultiChildRenderObjectWidget {
  /// Puts [children] above each other. Each one is a [ToastSlot].
  const ToastStack({
    super.key,
    required this.gap,
    required this.lift,
    required this.mover,
    required this.curve,
    required this.moves,
    required super.children,
  });

  /// The gap between two toasts.
  final double gap;

  /// The free space below the last toast.
  final double lift;

  /// The controller of the move. The layout starts it.
  final AnimationController mover;

  /// The curve of the move.
  final Curve curve;

  /// False with reduced motion: the toasts are at their new places immediately.
  final bool moves;

  @override
  RenderToastStack createRenderObject(BuildContext context) =>
      RenderToastStack(gap: gap, lift: lift, mover: mover, curve: curve, moves: moves);

  @override
  void updateRenderObject(BuildContext context, RenderToastStack renderObject) => renderObject
    ..gap = gap
    ..lift = lift
    ..mover = mover
    ..curve = curve
    ..moves = moves;
}

/// One toast of a [ToastStack].
class ToastSlot extends ParentDataWidget<ToastSlotData> {
  /// Puts [child] in the stack.
  const ToastSlot({super.key, required this.leaves, required super.child});

  /// True: the toast goes out, and it needs no space.
  final bool leaves;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as ToastSlotData;
    if (data.leaves == leaves) return;
    data.leaves = leaves;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => ToastStack;
}

/// The place of a toast: the distance from the bottom of the stack to the bottom of the toast.
class ToastSlotData extends ContainerBoxParentData<RenderBox> {
  /// True: the toast goes out.
  bool leaves = false;
  double? _to;
  double _from = 0;
}

/// The layout of a [ToastStack].
class RenderToastStack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ToastSlotData>,
        RenderBoxContainerDefaultsMixin<RenderBox, ToastSlotData> {
  /// Makes the layout.
  RenderToastStack({
    required this._gap,
    required this._lift,
    required this._mover,
    required this._curve,
    required this.moves,
  });

  double _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  double _lift;
  set lift(double value) {
    if (_lift == value) return;
    _lift = value;
    markNeedsLayout();
  }

  AnimationController _mover;
  set mover(AnimationController value) {
    if (_mover == value) return;
    if (attached) {
      _mover.removeListener(_moved);
      value.addListener(_moved);
    }
    _mover = value;
  }

  Curve _curve;
  set curve(Curve value) => _curve = value;

  /// False with reduced motion.
  bool moves;

  bool _waits = false;

  void _moved() {
    _place();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _mover.addListener(_moved);
  }

  @override
  void detach() {
    _mover.removeListener(_moved);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ToastSlotData) child.parentData = ToastSlotData();
  }

  double _now(ToastSlotData data) {
    final progress = _waits
        ? 0.0
        : _mover.isAnimating
        ? _curve.transform(_mover.value)
        : 1.0;
    return data._from + (data._to! - data._from) * progress;
  }

  void _place() {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as ToastSlotData;
      data.offset = Offset(0, size.height - _now(data) - child.size.height);
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  double _heightFor(double Function(RenderBox child) heightOf) {
    var height = _lift;
    var count = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if ((child.parentData! as ToastSlotData).leaves) continue;
      height += heightOf(child);
      count++;
    }
    return height + math.max(0, count - 1) * _gap;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor((child) => child.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(Size(constraints.maxWidth, _heightFor((child) => child.getDryLayout(inner).height)));
  }

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    final to = <ToastSlotData, double>{};
    var bottom = _lift;
    var changes = false;
    var isEmpty = true;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      child.layout(inner, parentUsesSize: true);
      final data = child.parentData! as ToastSlotData;
      if (data.leaves && data._to != null) {
        to[data] = _now(data);
        continue;
      }
      isEmpty = false;
      to[data] = bottom;
      changes = changes || data._to != null && data._to != bottom;
      bottom += child.size.height + _gap;
    }
    if (changes) {
      to.forEach((data, value) {
        data
          .._from = moves && data._to != null ? _now(data) : value
          .._to = value;
      });
      if (moves && !_waits) {
        _waits = true;
        // A controller cannot tell its change during the layout.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (attached) _mover.forward(from: 0);
          _waits = false;
        });
      }
    } else {
      to.forEach((data, value) {
        if (data._to != null) return;
        data
          .._from = value
          .._to = value;
      });
    }
    size = constraints.constrain(Size(constraints.maxWidth, isEmpty ? 0 : bottom - _gap));
    _place();
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  // During a move, a toast can be above the top edge of the stack.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  /// The places of the toasts after the move, with no lift, in the coordinates of the stack. Those that go out do not count.
  List<Rect> get places => [
    for (var child = firstChild; child != null; child = childAfter(child))
      if (child.parentData case ToastSlotData(leaves: false, :final _to?))
        Rect.fromLTWH(0, size.height - (_to - _lift) - child.size.height, child.size.width, child.size.height),
  ];
}
