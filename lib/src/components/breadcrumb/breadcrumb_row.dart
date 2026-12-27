import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Puts the levels of a breadcrumb on one line, with a separator between two of them.
///
/// With too little space, the parts become shorter in this sequence:
///
/// 1. The levels, but each one keeps the start of its name.
/// 2. The current page, down to the start of its name. It keeps this start.
/// 3. The levels, down to the first letter and an ellipsis, but not below the minimum target.
/// 4. The separators, down to the width of their sign.
/// 5. The levels, down to the minimum target. A name then shows its first letters with no ellipsis.
/// 6. The levels again, and then the separators. Thus nothing goes out of the line.
class BreadcrumbRow extends MultiChildRenderObjectWidget {
  /// Makes the line. The [children] are the items and then the separators.
  const BreadcrumbRow({
    super.key,
    required this.separatorWidth,
    required this.minText,
    required this.minTarget,
    required this.frames,
    required this.starts,
    required super.children,
  });

  /// The space of a separator.
  final double separatorWidth;

  /// The width of the text that shows the start of a name.
  final double minText;

  /// The width of the minimum target.
  final double minTarget;

  /// The space of each item for its padding and its icon.
  final List<double> frames;

  /// The width of the first letter of each name and an ellipsis.
  final List<double> starts;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderBreadcrumb(
    separatorWidth: separatorWidth,
    minText: minText,
    minTarget: minTarget,
    frames: frames,
    starts: starts,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderBreadcrumb)
    ..separatorWidth = separatorWidth
    ..minText = minText
    ..minTarget = minTarget
    ..frames = frames
    ..starts = starts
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
    required this.minTarget,
    required this.frames,
    required this.starts,
    required this.direction,
  });

  double separatorWidth;
  double minText;
  double minTarget;
  List<double> frames;
  List<double> starts;
  TextDirection direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  List<RenderBox> get _items => getChildrenAsList().take(frames.length).toList();
  double get _separators => separatorWidth * math.max(0, frames.length - 1);

  /// The width of each item, and the width of a separator.
  (List<double>, double) _widths(double maxWidth) {
    final items = _items;
    final full = [for (final item in items) item.getMaxIntrinsicWidth(double.infinity)];
    if (_sum(full) + _separators <= maxWidth) return (full, separatorWidth);
    if (full.length == 1) return ([maxWidth], separatorWidth);
    final start = [
      for (final (index, width) in full.indexed) math.min(width, math.max(frames[index] + minText, minTarget)),
    ];
    final short = maxWidth - _separators - _sum(start);
    if (short >= 0) {
      // The current page grows first.
      final page = start.last + math.min(short, full.last - start.last);
      final levels = _grow(start.take(start.length - 1).toList(), full, short - (page - start.last));
      return ([...levels, page], separatorWidth);
    }
    final page = math.min(start.last, maxWidth);
    final free = maxWidth - page;
    final levels = start.take(start.length - 1);
    final least = [for (final width in levels) math.min(width, minTarget)];
    final readable = [
      for (final (index, width) in levels.indexed) math.min(width, math.max(frames[index] + starts[index], minTarget)),
    ];
    final gaps = least.length;
    final sign = math.min(separatorWidth, getChildrenAsList().last.getMaxIntrinsicWidth(double.infinity));
    if (free - _separators >= _sum(readable)) {
      return ([..._between(readable, levels, free - _separators), page], separatorWidth);
    }
    if (free - gaps * sign >= _sum(readable)) return ([...readable, page], (free - _sum(readable)) / gaps);
    if (free - gaps * sign >= _sum(least)) return ([..._between(least, readable, free - gaps * sign), page], sign);
    final part = math.max(0, free - gaps * sign) / _sum(least);
    return ([for (final width in least) width * part, page], math.min(sign, free / gaps));
  }

  /// The widths between [least] and [most] that use the space [free].
  static List<double> _between(List<double> least, Iterable<double> most, double free) {
    final part = (free - _sum(least)) / math.max(_sum(most) - _sum(least), 0.001);
    return [for (final (index, width) in most.indexed) least[index] + (width - least[index]) * math.min(part, 1)];
  }

  static double _sum(Iterable<double> values) => values.fold(0, (total, value) => total + value);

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
    final (widths, gap) = _widths(constraints.maxWidth);
    final children = getChildrenAsList();
    final sizes = <Size>[];
    var height = 0.0;
    for (final (index, child) in children.indexed) {
      final width = index < widths.length ? math.max(widths[index], frames[index]) : gap;
      final space = BoxConstraints(minWidth: width, maxWidth: width, maxHeight: constraints.maxHeight);
      if (!isDry) child.layout(space, parentUsesSize: true);
      final size = isDry ? child.getDryLayout(space) : child.size;
      sizes.add(size);
      height = math.max(height, size.height);
    }
    final size = constraints.constrain(Size(_sum(widths) + math.max(0, widths.length - 1) * gap, height));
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
      if (index < widths.length - 1) put(widths.length + index, gap);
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
