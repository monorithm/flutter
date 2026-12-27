import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The controls of the pages on one line. In a place that is too narrow for the line, only the controls of the short line show.
/// When this line is also too wide, a sign gives the space next to it. When this is not sufficient, the controls go to more lines.
///
/// The controls that do not show stay in the row for its layout. Thus the first frame is correct, and a parent can ask for the
/// size.
class PageFlow extends MultiChildRenderObjectWidget {
  /// Makes the row. Each child is a [PageFlowItem].
  const PageFlow({super.key, required this.gap, required this.onShort, required List<PageFlowItem> super.children});

  /// The space between two controls and between two lines.
  final double gap;

  /// Tells after the layout if the short line shows.
  final ValueChanged<bool> onShort;

  @override
  MultiChildRenderObjectElement createElement() => _PageFlowElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPageFlow(gap, onShort, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderPageFlow)
    ..gap = gap
    ..onShort = onShort
    ..direction = Directionality.of(context);
}

/// The lines of a [PageFlow] that have a control.
class PageFlowItem extends ParentDataWidget<_PageData> {
  /// Makes the part.
  const PageFlowItem({super.key, this.inFull = true, this.inShort = true, this.isSign = false, required super.child});

  /// True: the control is in the full line.
  final bool inFull;

  /// True: the control is in the short line.
  final bool inShort;

  /// True: the part is a sign with a space of its own, and not a control. When the short line is too wide, it stands directly
  /// next to the controls.
  final bool isSign;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _PageData;
    if (data.inFull == inFull && data.inShort == inShort && data.isSign == isSign) return;
    data
      ..inFull = inFull
      ..inShort = inShort
      ..isSign = isSign;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => PageFlow;
}

/// A test, for example `find.text`, does not find the controls that do not show.
class _PageFlowElement extends MultiChildRenderObjectElement {
  _PageFlowElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) => visitChildren((child) {
    if ((child.renderObject!.parentData! as _PageData).shows) visitor(child);
  });
}

class _PageData extends ContainerBoxParentData<RenderBox> {
  bool inFull = true;
  bool inShort = true;
  bool isSign = false;
  bool shows = true;
}

class _RenderPageFlow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _PageData>, RenderBoxContainerDefaultsMixin<RenderBox, _PageData> {
  _RenderPageFlow(this._gap, this.onShort, this._direction);

  ValueChanged<bool> onShort;
  bool? _told;

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PageData) child.parentData = _PageData();
  }

  static _PageData _dataOf(RenderBox child) => child.parentData! as _PageData;

  /// The space after a control. In a tight line, a sign has only its own space.
  double _gapAfter(RenderBox child, RenderBox? next, {required bool tight}) =>
      next == null || tight && (_dataOf(child).isSign || _dataOf(next).isSign) ? 0 : _gap;

  double _widthOf(List<RenderBox> line, double Function(RenderBox child) widthOf, {bool tight = false}) => [
    for (final (index, child) in line.indexed)
      widthOf(child) + _gapAfter(child, line.elementAtOrNull(index + 1), tight: tight),
  ].fold(0, (sum, width) => sum + width);

  Size _layout(BoxConstraints constraints, ChildLayouter layoutChild, {bool places = false}) {
    // A sum of parts can be a little more than the line.
    final most = constraints.maxWidth + 0.01;
    final limits = BoxConstraints(maxWidth: constraints.maxWidth);
    final sizes = {for (final child in getChildrenAsList()) child: layoutChild(child, limits)};
    double widthOf(List<RenderBox> line, {bool tight = false}) =>
        _widthOf(line, (child) => sizes[child]!.width, tight: tight);
    final full = [...sizes.keys.where((child) => _dataOf(child).inFull)];
    final isShort = widthOf(full) > most;
    final shown = isShort ? [...sizes.keys.where((child) => _dataOf(child).inShort)] : full;
    final tight = isShort && widthOf(shown) > most && widthOf(shown, tight: true) <= most;
    final lines = <List<RenderBox>>[];
    for (final child in shown) {
      final line = [...?lines.lastOrNull, child];
      if (lines.isNotEmpty && widthOf(line, tight: tight) <= most) {
        lines.last = line;
      } else {
        lines.add([child]);
      }
    }
    final heights = [
      for (final line in lines) line.fold(0.0, (height, child) => math.max(height, sizes[child]!.height)),
    ];
    final size = constraints.constrain(
      Size(
        lines.fold(0, (width, line) => math.max(width, widthOf(line, tight: tight))),
        heights.fold(0.0, (sum, height) => sum + height) + _gap * math.max(0, lines.length - 1),
      ),
    );
    if (!places) return size;
    for (final child in sizes.keys) {
      _dataOf(child).shows = false;
    }
    var y = 0.0;
    for (final (index, line) in lines.indexed) {
      var x = 0.0;
      for (final (place, child) in line.indexed) {
        final Size(:width, :height) = sizes[child]!;
        _dataOf(child)
          ..shows = true
          ..offset = Offset(
            _direction == TextDirection.ltr ? x : size.width - x - width,
            y + (heights[index] - height) / 2,
          );
        x += width + _gapAfter(child, line.elementAtOrNull(place + 1), tight: tight);
      }
      y += heights[index] + _gap;
    }
    if (isShort != _told) {
      _told = isShort;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached) onShort(isShort);
      });
    }
    return size;
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .where((child) => _dataOf(child).inShort)
      .fold(0, (width, child) => math.max(width, child.getMinIntrinsicWidth(double.infinity)));

  @override
  double computeMaxIntrinsicWidth(double height) => _widthOf([
    ...getChildrenAsList().where((child) => _dataOf(child).inFull),
  ], (child) => child.getDryLayout(const BoxConstraints()).width);

  @override
  double computeMinIntrinsicHeight(double width) => computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _layout(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() => size = _layout(constraints, ChildLayoutHelper.layoutChild, places: true);

  // The baseline of the first line, as in a Wrap. A parent can align a text with it.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _shown
      .map((child) => BaselineOffset(child.getDistanceToActualBaseline(baseline)) + _dataOf(child).offset.dy)
      .fold(BaselineOffset.noBaseline, (first, line) => first.minOf(line))
      .offset;

  Iterable<RenderBox> get _shown => getChildrenAsList().where((child) => _dataOf(child).shows);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(child, offset + _dataOf(child).offset);
    }
  }

  @override
  bool paintsChild(RenderBox child) => _dataOf(child).shows;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => _shown.any(
    (child) => result.addWithPaintOffset(
      offset: _dataOf(child).offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    ),
  );

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => _shown.forEach(visitor);
}
