import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The text before the content of a field, the content, and the text after it, for example the symbol of a currency or the start
/// of an address. The three parts have the same height.
///
/// A long text wraps, thus the user always has space for the value: the texts get half of the width. They get up to two thirds
/// for a word that does not fit in the half, because a code such as EUR must stay in one line.
class AffixRow extends SlottedMultiChildRenderObjectWidget<AffixSlot, RenderBox> {
  /// Puts [prefix] before [content], and [suffix] after it.
  const AffixRow({super.key, this.prefix, required this.content, this.suffix});

  /// The text before the content.
  final Widget? prefix;

  /// The content.
  final Widget content;

  /// The text after the content.
  final Widget? suffix;

  @override
  Iterable<AffixSlot> get slots => AffixSlot.values;

  @override
  Widget? childForSlot(AffixSlot slot) => switch (slot) {
    AffixSlot.prefix => prefix,
    AffixSlot.content => content,
    AffixSlot.suffix => suffix,
  };

  @override
  RenderAffixRow createRenderObject(BuildContext context) => RenderAffixRow(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderAffixRow renderObject) =>
      renderObject.direction = Directionality.of(context);
}

/// The parts of an [AffixRow], in their sequence.
enum AffixSlot {
  /// The text before the content.
  prefix,

  /// The content.
  content,

  /// The text after the content.
  suffix,
}

/// The layout of an [AffixRow].
class RenderAffixRow extends RenderBox with SlottedContainerRenderObjectMixin<AffixSlot, RenderBox> {
  /// Makes the layout.
  RenderAffixRow(this._direction);

  /// The direction of the layout.
  TextDirection get direction => _direction;
  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _content => childForSlot(AffixSlot.content)!;

  @override
  Iterable<RenderBox> get children => AffixSlot.values.map(childForSlot).nonNulls;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  /// The widths of the parts in [width], in the sequence of [children]. [limit] is the maximum width of a part. A text with its own
  /// width has no limit: a sum of widths has a small error, and the text would then wrap.
  List<({double width, double limit})> _widths(double width) {
    final affixes = [childForSlot(AffixSlot.prefix), childForSlot(AffixSlot.suffix)];
    final [prefix, suffix] = [for (final child in affixes) child?.getMaxIntrinsicWidth(double.infinity) ?? 0.0];
    var (first, last) = (prefix, suffix);
    if (!width.isFinite) {
      // In this width, no text wraps.
      width = first + last + math.max(first + last, _content.getMaxIntrinsicWidth(double.infinity));
    } else if (first + last > width / 2) {
      final words = [for (final child in affixes) child?.getMinIntrinsicWidth(double.infinity) ?? 0.0];
      final limit = math.max(width / 2, math.min(words.first + words.last, width * 2 / 3));
      // A short text at one side leaves its space for the text at the other side.
      first = math.min(first, math.max(limit / 2, limit - last));
      last = math.min(last, limit - first);
    }
    final rest = math.max(0.0, width - first - last);
    return [
      if (affixes.first != null) (width: first, limit: first < prefix ? first : double.infinity),
      (width: rest, limit: rest),
      if (affixes.last != null) (width: last, limit: last < suffix ? last : double.infinity),
    ];
  }

  Size _sizeFor(BoxConstraints constraints) {
    final widths = _widths(constraints.maxWidth);
    var (width, height) = (0.0, 0.0);
    for (final (at, child) in children.indexed) {
      width += widths[at].width;
      height = math.max(height, child.getMaxIntrinsicHeight(widths[at].limit));
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  void performLayout() {
    size = _sizeFor(constraints);
    final widths = _widths(size.width);
    var x = 0.0;
    for (final (at, child) in children.indexed) {
      final (:width, :limit) = widths[at];
      child.layout(BoxConstraints.tightFor(width: limit.isFinite ? limit : null, height: size.height));
      final left = direction == TextDirection.ltr ? x : size.width - x - width;
      (child.parentData! as BoxParentData).offset = Offset(left, 0);
      x += width;
    }
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sizeFor(constraints);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final size = _sizeFor(constraints);
    final (:width, limit: _) = _widths(size.width)[childForSlot(AffixSlot.prefix) == null ? 0 : 1];
    return _content.getDryBaseline(BoxConstraints.tight(Size(width, size.height)), baseline);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _content.getDistanceToActualBaseline(baseline);

  @override
  double computeMinIntrinsicWidth(double height) =>
      children.fold(0, (sum, child) => sum + child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _sizeFor(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _sizeFor(BoxConstraints(maxWidth: width)).height;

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
