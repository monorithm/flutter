import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The two parts of an [UploadLine].
enum UploadLineSlot {
  /// The bar.
  bar,

  /// The amount.
  text,
}

/// The bar of an upload and its amount on one line. With too little space, the bar becomes shorter first, and then the amount is
/// cut.
class UploadLine extends SlottedMultiChildRenderObjectWidget<UploadLineSlot, RenderBox> {
  /// Puts [text] after [bar].
  const UploadLine({super.key, required this.barWidth, required this.gap, required this.bar, required this.text});

  /// The full width of the bar.
  final double barWidth;

  /// The gap between the two.
  final double gap;

  /// The bar. It takes the width that it gets.
  final Widget bar;

  /// The amount.
  final Widget text;

  @override
  Iterable<UploadLineSlot> get slots => UploadLineSlot.values;

  @override
  Widget childForSlot(UploadLineSlot slot) => slot == UploadLineSlot.bar ? bar : text;

  @override
  SlottedContainerRenderObjectMixin<UploadLineSlot, RenderBox> createRenderObject(BuildContext context) =>
      _RenderUploadLine(barWidth, gap, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<UploadLineSlot, RenderBox> renderObject,
  ) => (renderObject as _RenderUploadLine).update(barWidth, gap, Directionality.of(context));
}

class _RenderUploadLine extends RenderBox with SlottedContainerRenderObjectMixin<UploadLineSlot, RenderBox> {
  _RenderUploadLine(this._barWidth, this._gap, this._direction);

  double _barWidth;
  double _gap;
  TextDirection _direction;

  void update(double barWidth, double gap, TextDirection direction) {
    if (_barWidth == barWidth && _gap == gap && _direction == direction) return;
    _barWidth = barWidth;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  RenderBox get _bar => childForSlot(UploadLineSlot.bar)!;
  RenderBox get _text => childForSlot(UploadLineSlot.text)!;

  @override
  Iterable<RenderBox> get children => [?childForSlot(UploadLineSlot.bar), ?childForSlot(UploadLineSlot.text)];

  /// A narrow line has only a part of the text, thus it does not ask for a width.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _barWidth + _gap + _text.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _text.getMinIntrinsicHeight(double.infinity);

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  (Size, double) _sizes(BoxConstraints constraints, ChildLayouter layout) {
    final text = layout(_text, BoxConstraints(maxWidth: constraints.maxWidth));
    final free = constraints.maxWidth - text.width - _gap;
    final bar = math.max(0.0, math.min(_barWidth, free));
    final gap = bar > 0 ? _gap : 0.0;
    return (constraints.constrain(Size(bar + gap + text.width, text.height)), bar);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizes(constraints, ChildLayoutHelper.dryLayoutChild).$1;

  @override
  void performLayout() {
    final (all, bar) = _sizes(constraints, ChildLayoutHelper.layoutChild);
    size = all;
    _bar.layout(BoxConstraints.tightFor(width: bar), parentUsesSize: true);
    final isLtr = _direction == TextDirection.ltr;
    void place(RenderBox child, double start) => (child.parentData! as BoxParentData).offset = Offset(
      isLtr ? start : size.width - start - child.size.width,
      (size.height - child.size.height) / 2,
    );
    place(_bar, 0);
    place(_text, bar > 0 ? bar + _gap : 0);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      switch (_text.getDistanceToActualBaseline(baseline)) {
        final line? => line + (_text.parentData! as BoxParentData).offset.dy,
        null => null,
      };

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}

/// A text on one line that can become as narrow as the row needs. Flutter asks for its full width, also when its end can be cut.
class NarrowLine extends SingleChildRenderObjectWidget {
  /// Makes [child] narrow.
  const NarrowLine({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNarrowLine();
}

class _RenderNarrowLine extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;
}
