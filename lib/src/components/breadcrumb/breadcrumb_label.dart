import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/direction.dart';

/// The name of a level on one line. A long name ends with an ellipsis.
///
/// Flutter shows no letter when the first letter and the ellipsis do not fit. The name then takes [minWidth], and it shows the
/// letters that fit, with no ellipsis and no part of one. Thus its first letter always shows.
class BreadcrumbLabel extends StatelessWidget {
  /// Shows [label].
  const BreadcrumbLabel(this.label, {super.key, required this.minWidth, required this.style});

  /// The name.
  final String label;

  /// A width that is sufficient for a letter and an ellipsis.
  final double minWidth;

  /// The style, from `textStyleOf`.
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final direction = directionOf(label);
    return _Cut(
      minWidth: minWidth,
      direction: direction,
      start: label.characters.take(1).string.length,
      child: Text(
        label,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: direction,
        // The text is as wide as its letters and its ellipsis, thus it starts at the start side of the layout.
        textWidthBasis: TextWidthBasis.longestLine,
      ),
    );
  }
}

class _Cut extends SingleChildRenderObjectWidget {
  const _Cut({required this.minWidth, required this.direction, required this.start, required Widget super.child});

  final double minWidth;
  final TextDirection direction;

  /// The length of the first letter.
  final int start;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCut(minWidth, direction, start);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCut).update(minWidth, direction, start);
}

class _RenderCut extends RenderShiftedBox {
  _RenderCut(this.minWidth, this.direction, this.start) : super(null);

  double minWidth;
  TextDirection direction;
  int start;

  // A change of the color, for example at hover, needs no layout.
  void update(double minWidth, TextDirection direction, int start) {
    if (minWidth == this.minWidth && direction == this.direction && start == this.start) return;
    this.minWidth = minWidth;
    this.direction = direction;
    this.start = start;
    markNeedsLayout();
  }

  RenderParagraph? get _paragraph {
    RenderObject? node = child;
    while (node != null && node is! RenderParagraph) {
      RenderObject? next;
      node.visitChildren((child) => next ??= child);
      node = next;
    }
    return node as RenderParagraph?;
  }

  /// The place of the letters up to [end]. Null: no letter shows.
  Rect? _lettersTo(int end) {
    final boxes = _paragraph?.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: end)) ?? const [];
    return boxes.map((box) => box.toRect()).fold<Rect?>(null, (all, box) => all?.expandToInclude(box) ?? box);
  }

  bool get _showsStart => _paragraph == null || _lettersTo(start) != null;

  /// The part of the box with the letters that fit. The first letter shows also when it is too wide.
  Rect get _letters {
    final (box, isLeft) = (Offset.zero & size, direction == TextDirection.ltr);
    var shown = box;
    var end = 0;
    for (final letter in (_paragraph?.text.toPlainText() ?? '').characters) {
      end += letter.length;
      final width = _lettersTo(end)?.width ?? double.infinity;
      if (width > size.width + 0.01) break;
      shown = isLeft
          ? Offset.zero & Size(width, size.height)
          : Rect.fromLTWH(size.width - width, 0, width, size.height);
    }
    return shown;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(child!.getDryLayout(constraints.loosen()));

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      child!.getDryBaseline(constraints.loosen(), baseline);

  @override
  void performLayout() {
    final space = constraints.loosen();
    final text = child!..layout(space, parentUsesSize: true);
    if (space.maxWidth < minWidth && !_showsStart) {
      text.layout(BoxConstraints(maxWidth: minWidth, maxHeight: space.maxHeight), parentUsesSize: true);
    }
    size = constraints.constrain(text.size);
    // The end is cut: the right side of a Latin name, and the left side of an Arabic name.
    final left = direction == TextDirection.ltr ? 0.0 : size.width - text.size.width;
    (text.parentData! as BoxParentData).offset = Offset(left, 0);
  }

  bool get _isCut => child!.size.width > size.width;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => _isCut ? _letters : null;

  @override
  void paint(PaintingContext context, Offset offset) =>
      _isCut ? context.pushClipRect(needsCompositing, offset, _letters, super.paint) : super.paint(context, offset);
}
