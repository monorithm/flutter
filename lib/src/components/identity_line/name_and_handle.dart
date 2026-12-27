import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A name and a handle on one line. The name gets its full width first, and the handle gets the rest. When the rest is too
/// small, the handle goes away, and the name can go to a second line.
class NameAndHandle extends SlottedMultiChildRenderObjectWidget<NamePart, RenderBox> {
  /// Puts [handle] after [name].
  const NameAndHandle({super.key, required this.name, this.handle, required this.gap});

  /// The name.
  final Widget name;

  /// The handle, with an ellipsis.
  final Widget? handle;

  /// The gap between them.
  final double gap;

  @override
  Iterable<NamePart> get slots => NamePart.values;

  @override
  Widget? childForSlot(NamePart slot) => switch (slot) {
    NamePart.name => name,
    NamePart.handle => handle,
  };

  @override
  RenderNameAndHandle createRenderObject(BuildContext context) => RenderNameAndHandle(gap, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderNameAndHandle renderObject) {
    renderObject.update(gap, Directionality.of(context));
  }
}

/// The parts of a [NameAndHandle].
enum NamePart {
  /// The name.
  name,

  /// The handle.
  handle,
}

/// The layout of a [NameAndHandle].
class RenderNameAndHandle extends RenderBox with SlottedContainerRenderObjectMixin<NamePart, RenderBox> {
  /// Makes the layout.
  RenderNameAndHandle(this._gap, this._direction);

  double _gap;
  TextDirection _direction;

  /// Changes the values.
  void update(double gap, TextDirection direction) {
    if (gap == _gap && direction == _direction) return;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  /// True when the handle has a place on the line.
  bool get showsHandle => _showsHandle;
  bool _showsHandle = false;

  RenderBox get _name => childForSlot(NamePart.name)!;
  RenderBox? get _handle => childForSlot(NamePart.handle);

  @override
  Iterable<RenderBox> get children => [?childForSlot(NamePart.name), ?_handle];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  ({Size size, Size name, Size? handle}) _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
  ) {
    final width = constraints.maxWidth;
    final name = measure(_name, BoxConstraints(maxWidth: width));
    final handle = _handle;
    if (handle == null) return (size: name, name: name, handle: null);
    final rest = math.max<double>(0, width - name.width - _gap);
    final full = measure(handle, BoxConstraints(maxWidth: rest));
    // A handle with only its first letter and an ellipsis tells nothing.
    final isShort = rest < full.height * 1.5 && handle.getMaxIntrinsicWidth(double.infinity) > rest;
    if (isShort) return (size: name, name: name, handle: null);
    return (size: Size(name.width + _gap + full.width, math.max(name.height, full.height)), name: name, handle: full);
  }

  @override
  void performLayout() {
    final layout = _arrange(
      constraints,
      (child, constraints) => (child..layout(constraints, parentUsesSize: true)).size,
    );
    size = constraints.constrain(layout.size);
    final isLtr = _direction == TextDirection.ltr;
    final (name, handle) = (layout.name, layout.handle);
    _showsHandle = handle != null;
    (_name.parentData! as BoxParentData).offset = Offset(
      isLtr ? 0 : size.width - name.width,
      (size.height - name.height) / 2,
    );
    if (handle != null) {
      (_handle!.parentData! as BoxParentData).offset = Offset(
        isLtr ? name.width + _gap : size.width - name.width - _gap - handle.width,
        (size.height - handle.height) / 2,
      );
    }
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(_arrange(constraints, (child, constraints) => child.getDryLayout(constraints)).size);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final layout = _arrange(constraints, (child, constraints) => child.getDryLayout(constraints));
    final line = _name.getDryBaseline(BoxConstraints(maxWidth: constraints.maxWidth), baseline);
    return line == null ? null : line + (constraints.constrain(layout.size).height - layout.name.height) / 2;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = _name.getDistanceToActualBaseline(baseline);
    return line == null ? null : line + (_name.parentData! as BoxParentData).offset.dy;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _name.getMinIntrinsicWidth(double.infinity);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final handle = _handle?.getMaxIntrinsicWidth(double.infinity);
    return _name.getMaxIntrinsicWidth(double.infinity) + (handle == null ? 0 : _gap + handle);
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_name, offset + (_name.parentData! as BoxParentData).offset);
    if (_showsHandle) context.paintChild(_handle!, offset + (_handle!.parentData! as BoxParentData).offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}
