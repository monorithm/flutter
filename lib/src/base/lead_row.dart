import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A control at the start edge of a box, the content of the box, and a line between them. When the content would get too little
/// space, the control has its own line above it, in the same box.
///
/// The two parts fill the box, thus a finger has the full height of a line for the control.
class LeadRow extends SlottedMultiChildRenderObjectWidget<LeadRowSlot, RenderBox> {
  /// Puts [lead] before [content], or above it.
  const LeadRow({
    super.key,
    required this.lead,
    required this.content,
    required this.contentWidth,
    required this.minHeight,
    required this.line,
    required this.lineColor,
    required this.border,
    this.onAbove,
  });

  /// The control. It covers the border of the box, thus it must keep its own look out of it.
  final Widget lead;

  /// The content. It is inside the border of the box.
  final Widget content;

  /// The width that the content needs next to the control.
  final double contentWidth;

  /// The minimum height of each line.
  final double minHeight;

  /// The width of the line between the two parts.
  final double line;

  /// The color of the line.
  final Color lineColor;

  /// The width of the border of the box.
  final double border;

  /// Called after the frame when the control goes above the content, and when it comes back.
  final ValueChanged<bool>? onAbove;

  @override
  Iterable<LeadRowSlot> get slots => LeadRowSlot.values;

  @override
  Widget? childForSlot(LeadRowSlot slot) => switch (slot) {
    LeadRowSlot.lead => lead,
    LeadRowSlot.content => content,
  };

  @override
  RenderLeadRow createRenderObject(BuildContext context) => RenderLeadRow(
    contentWidth: contentWidth,
    minHeight: minHeight,
    line: line,
    lineColor: lineColor,
    border: border,
    direction: Directionality.of(context),
    onAbove: onAbove,
  );

  @override
  void updateRenderObject(BuildContext context, RenderLeadRow renderObject) {
    renderObject
      ..contentWidth = contentWidth
      ..minHeight = minHeight
      ..line = line
      ..lineColor = lineColor
      ..border = border
      ..direction = Directionality.of(context)
      ..onAbove = onAbove;
  }
}

/// The two parts of a [LeadRow].
enum LeadRowSlot {
  /// The control.
  lead,

  /// The content.
  content,
}

typedef _Places = ({bool isAbove, Size size, Rect lead, Rect line, Rect content});

/// The layout of a [LeadRow].
class RenderLeadRow extends RenderBox with SlottedContainerRenderObjectMixin<LeadRowSlot, RenderBox> {
  /// Makes the layout.
  RenderLeadRow({
    required this._contentWidth,
    required this._minHeight,
    required this._line,
    required this._lineColor,
    required this._border,
    required this._direction,
    this.onAbove,
  });

  /// The width that the content needs next to the control.
  double get contentWidth => _contentWidth;
  double _contentWidth;
  set contentWidth(double value) {
    if (value == _contentWidth) return;
    _contentWidth = value;
    markNeedsLayout();
  }

  /// The minimum height of each line.
  double get minHeight => _minHeight;
  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  /// The width of the line between the two parts.
  double get line => _line;
  double _line;
  set line(double value) {
    if (value == _line) return;
    _line = value;
    markNeedsLayout();
  }

  /// The color of the line.
  Color get lineColor => _lineColor;
  Color _lineColor;
  set lineColor(Color value) {
    if (value == _lineColor) return;
    _lineColor = value;
    markNeedsPaint();
  }

  /// The width of the border of the box.
  double get border => _border;
  double _border;
  set border(double value) {
    if (value == _border) return;
    _border = value;
    markNeedsLayout();
  }

  /// The direction of the layout.
  TextDirection get direction => _direction;
  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  /// Called after the frame when the control goes above the content, and when it comes back.
  ValueChanged<bool>? onAbove;

  /// True when the control is above the content.
  bool get isAbove => _isAbove;
  bool _isAbove = false;
  Rect _linePlace = Rect.zero;

  RenderBox get _lead => childForSlot(LeadRowSlot.lead)!;
  RenderBox get _content => childForSlot(LeadRowSlot.content)!;

  @override
  Iterable<RenderBox> get children => [?childForSlot(LeadRowSlot.lead), ?childForSlot(LeadRowSlot.content)];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  /// The places of the parts for [constraints].
  _Places _arrange(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    // A full pixel: the sum of some widths has a small error, and a text would then wrap in its own width.
    final own = _lead.getMaxIntrinsicWidth(double.infinity).ceilToDouble();
    final rest = own + line + border;
    if (width.isFinite && rest + contentWidth > width) {
      final inner = math.max(0.0, width - 2 * border);
      final top = math.max(minHeight, _lead.getMaxIntrinsicHeight(width));
      final own = math.max(minHeight - border, _content.getMaxIntrinsicHeight(inner));
      // The content takes the free height of a box with a fixed height.
      final bottom = math.max(own, constraints.minHeight - top - line - border);
      return (
        isAbove: true,
        size: Size(width, top + line + bottom + border),
        lead: Offset.zero & Size(width, top),
        line: Offset(border, top) & Size(inner, line),
        content: Offset(border, top + line) & Size(inner, bottom),
      );
    }
    final free = width.isFinite ? width - rest : math.max(contentWidth, _content.getMaxIntrinsicWidth(double.infinity));
    final full = rest + free;
    final height = [
      minHeight,
      constraints.minHeight,
      _lead.getMaxIntrinsicHeight(own),
      _content.getMaxIntrinsicHeight(free) + 2 * border,
    ].reduce(math.max);
    final inner = math.max(0.0, height - 2 * border);
    final isLtr = direction == TextDirection.ltr;
    return (
      isAbove: false,
      size: Size(full, height),
      lead: Offset(isLtr ? 0 : full - own, 0) & Size(own, height),
      line: Offset(isLtr ? own : full - own - line, border) & Size(line, inner),
      content: Offset(isLtr ? own + line : border, border) & Size(free, inner),
    );
  }

  @override
  void performLayout() {
    final places = _arrange(constraints);
    size = constraints.constrain(places.size);
    _linePlace = places.line;
    for (final (child, place) in [(_lead, places.lead), (_content, places.content)]) {
      child.layout(BoxConstraints.tight(place.size));
      (child.parentData! as BoxParentData).offset = place.topLeft;
    }
    if (places.isAbove == _isAbove) return;
    _isAbove = places.isAbove;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached) onAbove?.call(_isAbove);
    });
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(_arrange(constraints).size);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final place = _arrange(constraints).content;
    final line = _content.getDryBaseline(BoxConstraints.tight(place.size), baseline);
    return line == null ? null : line + place.top;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final line = _content.getDistanceToActualBaseline(baseline);
    return line == null ? null : line + (_content.parentData! as BoxParentData).offset.dy;
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _lead.getMinIntrinsicWidth(double.infinity),
    _content.getMinIntrinsicWidth(double.infinity) + 2 * border,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _arrange(const BoxConstraints()).size.width;

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _arrange(BoxConstraints(maxWidth: width)).size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
    context.canvas.drawRect(_linePlace.shift(offset), Paint()..color = lineColor);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_content, _lead]) {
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
