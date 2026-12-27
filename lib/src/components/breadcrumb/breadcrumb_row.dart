import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Puts the levels of a breadcrumb on one line, with a separator between two of them.
///
/// With too little space, first the levels become shorter, and after that the current page. Each one keeps the space of the
/// start of its name. When there is no space for each start, all of them become shorter in the same way.
class BreadcrumbRow extends MultiChildRenderObjectWidget {
  /// Makes the line. The [children] are the items and then the separators.
  const BreadcrumbRow({
    super.key,
    required this.separatorWidth,
    required this.minText,
    required this.frames,
    required super.children,
  });

  /// The space of a separator.
  final double separatorWidth;

  /// The width of the text that shows the start of a name.
  final double minText;

  /// The space of each item for its padding and its icon.
  final List<double> frames;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderBreadcrumb(
    separatorWidth: separatorWidth,
    minText: minText,
    frames: frames,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderBreadcrumb)
    ..separatorWidth = separatorWidth
    ..minText = minText
    ..frames = frames
    ..direction = Directionality.of(context)
    ..markNeedsLayout();
}

class _Slot extends ContainerBoxParentData<RenderBox> {
  /// The width of the place, when it is less than the padding and the icon of the item.
  double? cutAt;
}

class _RenderBreadcrumb extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _Slot>, RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderBreadcrumb({
    required this.separatorWidth,
    required this.minText,
    required this.frames,
    required this.direction,
  });

  double separatorWidth;
  double minText;
  List<double> frames;
  TextDirection direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  List<RenderBox> get _items => getChildrenAsList().take(frames.length).toList();
  double get _separators => separatorWidth * math.max(0, frames.length - 1);

  List<double> _widths(double maxWidth) {
    final full = [for (final item in _items) item.getMaxIntrinsicWidth(double.infinity)];
    final free = math.max(0.0, maxWidth - _separators);
    double sum(Iterable<double> values) => values.fold(0, (total, value) => total + value);
    if (sum(full) <= free || full.isEmpty) return full;
    final start = [for (final (index, width) in full.indexed) math.min(width, frames[index] + minText)];
    final short = free - sum(start);
    if (short < 0) return [for (final width in start) width * free / sum(start)];
    // The current page grows first.
    final page = start.last + math.min(short, full.last - start.last);
    final levels = _grow(start.take(start.length - 1).toList(), full, short - (page - start.last));
    return [...levels, page];
  }

  /// Each level gets the same additional width, but not more than its name needs.
  static List<double> _grow(List<double> start, List<double> full, double extra) {
    final widths = [...start];
    var rest = extra;
    while (rest > 0.01) {
      final open = [
        for (var index = 0; index < widths.length; index++)
          if (full[index] - widths[index] > 0.001) index,
      ];
      if (open.isEmpty) break;
      final part = rest / open.length;
      for (final index in open) {
        final more = math.min(part, full[index] - widths[index]);
        widths[index] += more;
        rest -= more;
      }
    }
    return widths;
  }

  Size _place(BoxConstraints constraints, {required bool isDry}) {
    final widths = _widths(constraints.maxWidth);
    final children = getChildrenAsList();
    final sizes = <Size>[];
    var height = 0.0;
    for (final (index, child) in children.indexed) {
      final width = index < widths.length ? math.max(widths[index], frames[index]) : separatorWidth;
      final space = BoxConstraints(minWidth: width, maxWidth: width, maxHeight: constraints.maxHeight);
      if (!isDry) child.layout(space, parentUsesSize: true);
      final size = isDry ? child.getDryLayout(space) : child.size;
      sizes.add(size);
      height = math.max(height, size.height);
    }
    var total = _separators;
    for (final width in widths) {
      total += width;
    }
    final size = constraints.constrain(Size(total, height));
    if (isDry) return size;
    var along = 0.0;
    void put(int index, double width) {
      final slot = children[index].parentData! as _Slot;
      final top = (size.height - sizes[index].height) / 2;
      final own = sizes[index].width;
      slot
        ..offset = Offset(direction == TextDirection.ltr ? along : size.width - along - own, top)
        ..cutAt = own > width + 0.01 ? width : null;
      along += width;
    }

    for (var index = 0; index < widths.length; index++) {
      put(index, widths[index]);
      if (index < widths.length - 1) put(widths.length + index, separatorWidth);
    }
    return size;
  }

  @override
  void performLayout() => size = _place(constraints, isDry: false);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _place(constraints, isDry: true);

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _items.fold(_separators, (total, item) => total + item.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getChildrenAsList().fold(0, (height, child) => math.max(height, child.getMaxIntrinsicHeight(double.infinity)));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      final slot = child.parentData! as _Slot;
      final at = offset + slot.offset;
      final width = slot.cutAt;
      if (width == null) {
        context.paintChild(child, at);
      } else {
        final left = direction == TextDirection.ltr ? 0.0 : child.size.width - width;
        context.pushClipRect(
          needsCompositing,
          at,
          Rect.fromLTWH(left, 0, width, child.size.height),
          (context, offset) => context.paintChild(child, offset),
        );
      }
    }
  }
}
