import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Puts the steps of a flow on one line, with a line between two of them.
///
/// The width of the place, and not of the window, selects the labels that show. In a narrow place, each step except the
/// current one gets only the width of its mark.
class StepsRow extends MultiChildRenderObjectWidget {
  /// Makes the row.
  StepsRow({
    super.key,
    required this.current,
    required this.gap,
    required this.labelGap,
    required this.markSize,
    required this.lineLength,
    required this.lineLengthNarrow,
    required this.wideFrom,
    required List<Widget> steps,
    required List<Widget> lines,
  }) : count = steps.length,
       super(children: [...steps, ...lines]);

  /// The number of the steps.
  final int count;

  /// The index of the step that always shows its label.
  final int current;

  /// The space between a step and a line.
  final double gap;

  /// The space between a mark and its label.
  final double labelGap;

  /// The width of a mark.
  final double markSize;

  /// The least length of a line.
  final double lineLength;

  /// The least length of a line in a narrow place.
  final double lineLengthNarrow;

  /// The width of the place from which all the labels show.
  final double wideFrom;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderSteps(this, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderSteps)
    ..row = this
    ..direction = Directionality.of(context)
    ..markNeedsLayout();
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

typedef _Places = ({Size size, List<Rect> rects});

class _RenderSteps extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _Slot>, RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  _RenderSteps(this.row, this.direction);

  StepsRow row;
  TextDirection direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  _Places _place(BoxConstraints constraints, Size Function(RenderBox child, BoxConstraints constraints) measure) {
    final children = getChildrenAsList();
    final count = row.count;
    if (count == 0) return (size: constraints.constrain(Size.zero), rects: const []);
    final isWide = constraints.maxWidth >= row.wideFrom;
    final wanted = isWide ? row.lineLength : row.lineLengthNarrow;
    // A place that is too narrow for the marks and the shortest lines makes the space between the marks smaller.
    final between = count == 1 ? 0.0 : (constraints.maxWidth - count * row.markSize) / (count - 1);
    final scale = (between / (2 * row.gap + wanted)).clamp(0.0, 1.0);
    final least = wanted * scale, gap = row.gap * scale;
    final gaps = (count - 1) * 2 * gap;
    final free = constraints.maxWidth - gaps - (count - 1) * least;
    final full = [
      for (var index = 0; index < count; index++)
        isWide || index == row.current
            ? children[index].getMaxIntrinsicWidth(double.infinity).ceilToDouble()
            : row.markSize,
    ];
    final widths = _fit(full, free);
    final sizes = [
      for (var index = 0; index < count; index++) measure(children[index], BoxConstraints(maxWidth: widths[index])),
    ];
    // A label with two lines can be less wide than its place.
    var used = gaps;
    var height = 0.0;
    for (final size in sizes) {
      used += size.width;
      height = math.max(height, size.height);
    }
    final hasEdge = constraints.maxWidth.isFinite;
    final length = count == 1
        ? 0.0
        : hasEdge
        ? math.max(least, (constraints.maxWidth - used) / (count - 1))
        : least;
    final size = constraints.constrain(Size(hasEdge ? constraints.maxWidth : used + (count - 1) * length, height));
    final rects = List.filled(children.length, Rect.zero);
    var along = 0.0;
    void put(int index, Size box) {
      final x = direction == TextDirection.ltr ? along : size.width - along - box.width;
      rects[index] = Offset(x, (size.height - box.height) / 2) & box;
      along += box.width + gap;
    }

    for (var index = 0; index < count; index++) {
      if (index > 0) {
        final line = count + index - 1;
        put(line, measure(children[line], BoxConstraints.tightFor(width: length)));
      }
      put(index, sizes[index]);
    }
    return (size: size, rects: rects);
  }

  /// The longest labels become shorter first. A mark is always there.
  List<double> _fit(List<double> full, double free) {
    var rest = free;
    final widths = [...full];
    final open = [for (var index = 0; index < full.length; index++) index]..sort((a, b) => full[a].compareTo(full[b]));
    for (final (place, index) in open.indexed) {
      final part = rest / (open.length - place);
      widths[index] = math.max(row.markSize, math.min(full[index], part));
      rest -= widths[index];
    }
    return widths;
  }

  @override
  void performLayout() {
    final (:size, :rects) = _place(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    this.size = size;
    for (final (index, child) in getChildrenAsList().indexed) {
      (child.parentData! as _Slot).offset = rects[index].topLeft;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _place(constraints, (child, constraints) => child.getDryLayout(constraints)).size;

  @override
  double computeMinIntrinsicWidth(double height) =>
      row.count * row.markSize + math.max(0, row.count - 1) * (2 * row.gap + row.lineLengthNarrow);

  /// The width in which all the labels show.
  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    row.wideFrom,
    getChildrenAsList()
        .take(row.count)
        .fold(
          math.max(0, row.count - 1) * (2 * row.gap + row.lineLength),
          (total, step) => total + step.getMaxIntrinsicWidth(double.infinity).ceilToDouble(),
        ),
  );

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// A mark and its label. With only the space of the mark, the label does not show.
///
/// The label goes to a second line between two words. When its longest word is too long, [cutLabel] shows on one line: first it
/// becomes smaller, and at [leastScale] it ends with an ellipsis.
class StepBody extends MultiChildRenderObjectWidget {
  /// Makes one step.
  StepBody({
    super.key,
    required this.gap,
    this.leastScale = 1,
    required Widget mark,
    required Widget label,
    required Widget cutLabel,
  }) : super(children: [mark, label, cutLabel]);

  /// The space between the mark and the label.
  final double gap;

  /// The scale that gives the cut label its size of 100 %. A larger text of the user is not a reason to cut a word.
  final double leastScale;

  @override
  MultiChildRenderObjectElement createElement() => _StepElement(this);

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderStep(gap, leastScale, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderStep)
    ..gap = gap
    ..leastScale = leastScale
    ..direction = Directionality.of(context)
    ..markNeedsLayout();
}

/// The finders of a test skip the label that does not show, as they skip the child of an `Offstage`.
class _StepElement extends MultiChildRenderObjectElement {
  _StepElement(StepBody super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final step = renderObject as _RenderStep;
    children.where((child) => child.renderObject == step._mark || child.renderObject == step._shown).forEach(visitor);
  }
}

class _RenderStep extends RenderBox with ContainerRenderObjectMixin<RenderBox, _Slot> {
  _RenderStep(this.gap, this.leastScale, this.direction);

  double gap;
  double leastScale;
  TextDirection direction;

  /// The label that shows, or null.
  RenderBox? _shown;

  /// The scale of the cut label.
  double _scale = 1;

  RenderBox get _mark => firstChild!;
  RenderBox get _label => childAfter(_mark)!;
  RenderBox get _cutLabel => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  ({Size size, RenderBox? shown, double scale}) _place(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
  ) {
    final mark = measure(_mark, const BoxConstraints());
    final free = constraints.maxWidth - mark.width - gap;
    // Less than one letter is not a label.
    final shown = free < gap
        ? null
        : free + 0.01 < _label.getMinIntrinsicWidth(double.infinity)
        ? _cutLabel
        : _label;
    final scale = shown == _cutLabel
        ? (free / _cutLabel.getMaxIntrinsicWidth(double.infinity).ceilToDouble()).clamp(leastScale, 1.0)
        : 1.0;
    final space = BoxConstraints(maxWidth: math.max(0, free) / scale);
    final text = shown == null ? Size.zero : measure(shown, space) * scale;
    final size = Size(mark.width + (shown == null ? 0 : gap + text.width), math.max(mark.height, text.height));
    return (size: constraints.constrain(size), shown: shown, scale: scale);
  }

  @override
  void performLayout() {
    // Each child has a layout, also the one that does not show.
    const none = BoxConstraints(maxWidth: 0, maxHeight: 0);
    final (:size, :shown, :scale) = _place(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    this.size = size;
    _shown = shown;
    _scale = scale;
    for (final label in [_label, _cutLabel]) {
      if (label != _shown) label.layout(none);
    }
    void put(RenderBox child, double along, [double scale = 1]) {
      final box = child.size * scale;
      final x = direction == TextDirection.ltr ? along : size.width - along - box.width;
      (child.parentData! as _Slot).offset = Offset(x, (size.height - box.height) / 2);
    }

    put(_mark, 0);
    if (_shown case final label?) put(label, _mark.size.width + gap, scale);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _place(constraints, (child, constraints) => child.getDryLayout(constraints)).size;

  @override
  double computeMinIntrinsicWidth(double height) => _mark.getMinIntrinsicWidth(double.infinity);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _mark.getMaxIntrinsicWidth(double.infinity) + gap + _label.getMaxIntrinsicWidth(double.infinity);

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_mark, offset + (_mark.parentData! as _Slot).offset);
    if (_shown case final label?) {
      final place = offset + (label.parentData! as _Slot).offset;
      if (_scale == 1) return context.paintChild(label, place);
      _scaled.layer = context.pushTransform(
        needsCompositing,
        place,
        Matrix4.diagonal3Values(_scale, _scale, 1),
        (context, offset) => context.paintChild(label, offset),
        oldLayer: _scaled.layer,
      );
    }
  }

  final LayerHandle<TransformLayer> _scaled = LayerHandle<TransformLayer>();

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = (child.parentData! as _Slot).offset;
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
    if (child == _shown) transform.scaleByDouble(_scale, _scale, 1, 1);
  }

  @override
  void dispose() {
    _scaled.layer = null;
    super.dispose();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => [_mark, ?_shown].forEach(visitor);
}
