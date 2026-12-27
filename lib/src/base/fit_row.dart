import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A row with a text and an end part, for example a value or an action. The end part goes below the text when the text
/// would get too little space.
///
/// In a row, the text gets one third of the width or more. A short text needs only its own width, thus a label stays next to
/// its control. The text also gets [minTextWidth] or more, and never less than its longest word. The end part has its own
/// width, and it can wrap only when it is wider than the full row.
///
/// The two parts must have an intrinsic width, thus a `LayoutBuilder` is not possible in them.
class FitRow extends SlottedMultiChildRenderObjectWidget<FitRowSlot, RenderBox> {
  /// Puts [end] after [text], or below it.
  const FitRow({
    super.key,
    required this.text,
    required this.end,
    this.gap = 0,
    this.runGap = 0,
    this.minTextWidth = 0,
    this.textNeedsThird = false,
    this.textWraps = true,
    this.endAddsHeight = true,
    this.endBelow = false,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.endCenter,
    this.endAlignment = AlignmentDirectional.centerStart,
  }) : assert(crossAxisAlignment != CrossAxisAlignment.stretch, 'The two parts keep their own heights');

  /// The text. It takes the free width.
  final Widget text;

  /// The part at the end side. Null gives the full width to the text.
  final Widget? end;

  /// The horizontal gap.
  final double gap;

  /// The vertical gap, when [end] is below [text].
  final double runGap;

  /// A limit of the contract, for example 14 times the text size.
  final double minTextWidth;

  /// True: a short text also needs one third of the width. This is for a contract that tells it, and for a part with no own
  /// width, for example a waveform.
  final bool textNeedsThird;

  /// False: the text does not wrap in a row. The end part goes below it when the two do not have their own widths next to each
  /// other. An end part without a limit gets all the width next to the text.
  final bool textWraps;

  /// False: in a row, an end part that is higher than the text does not make the row higher, for example a small chart next to
  /// a value.
  final bool endAddsHeight;

  /// True always puts [end] below [text], for example on a phone. The two parts keep their state when this changes.
  final bool endBelow;

  /// The alignment of the two parts in a row. With `baseline`, the first lines of the two parts are on one line.
  final CrossAxisAlignment crossAxisAlignment;

  /// The distance from the top of [text] to the center of [end] in a row, for example to the center of the first line of the
  /// text. The end part is never above the text. With `baseline`, this is only for an end part with no text, for example an
  /// icon.
  final double? endCenter;

  /// The place of [end] below [text]. Only its horizontal part has an effect.
  final AlignmentGeometry endAlignment;

  @override
  Iterable<FitRowSlot> get slots => FitRowSlot.values;

  @override
  Widget? childForSlot(FitRowSlot slot) => switch (slot) {
    FitRowSlot.text => text,
    FitRowSlot.end => end,
  };

  @override
  RenderFitRow createRenderObject(BuildContext context) => RenderFitRow(
    gap: gap,
    runGap: runGap,
    minTextWidth: minTextWidth,
    textNeedsThird: textNeedsThird,
    textWraps: textWraps,
    endAddsHeight: endAddsHeight,
    endBelow: endBelow,
    crossAxisAlignment: crossAxisAlignment,
    endCenter: endCenter,
    endAlignment: endAlignment,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderFitRow renderObject) {
    renderObject
      ..gap = gap
      ..runGap = runGap
      ..minTextWidth = minTextWidth
      ..textNeedsThird = textNeedsThird
      ..textWraps = textWraps
      ..endAddsHeight = endAddsHeight
      ..endBelow = endBelow
      ..crossAxisAlignment = crossAxisAlignment
      ..endCenter = endCenter
      ..endAlignment = endAlignment
      ..direction = Directionality.of(context);
  }
}

/// The two parts of a [FitRow].
enum FitRowSlot {
  /// The text.
  text,

  /// The part at the end side.
  end,
}

/// The layout of a [FitRow].
class RenderFitRow extends RenderBox with SlottedContainerRenderObjectMixin<FitRowSlot, RenderBox> {
  /// Makes the layout.
  RenderFitRow({
    required this._gap,
    required this._runGap,
    required this._minTextWidth,
    required this._textNeedsThird,
    required this._textWraps,
    required this._endAddsHeight,
    required this._endBelow,
    required this._crossAxisAlignment,
    required this._endCenter,
    required this._endAlignment,
    required this._direction,
  });

  /// The horizontal gap.
  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  /// The vertical gap.
  double get runGap => _runGap;
  double _runGap;
  set runGap(double value) {
    if (value == _runGap) return;
    _runGap = value;
    markNeedsLayout();
  }

  /// The smallest width of the text in a row.
  double get minTextWidth => _minTextWidth;
  double _minTextWidth;
  set minTextWidth(double value) {
    if (value == _minTextWidth) return;
    _minTextWidth = value;
    markNeedsLayout();
  }

  /// True when a short text also needs one third of the width.
  bool get textNeedsThird => _textNeedsThird;
  bool _textNeedsThird;
  set textNeedsThird(bool value) {
    if (value == _textNeedsThird) return;
    _textNeedsThird = value;
    markNeedsLayout();
  }

  /// True when the text can have more than one line in a row.
  bool get textWraps => _textWraps;
  bool _textWraps;
  set textWraps(bool value) {
    if (value == _textWraps) return;
    _textWraps = value;
    markNeedsLayout();
  }

  /// True when the row is as high as its end part.
  bool get endAddsHeight => _endAddsHeight;
  bool _endAddsHeight;
  set endAddsHeight(bool value) {
    if (value == _endAddsHeight) return;
    _endAddsHeight = value;
    markNeedsLayout();
  }

  /// True when the end part is always below the text.
  bool get endBelow => _endBelow;
  bool _endBelow;
  set endBelow(bool value) {
    if (value == _endBelow) return;
    _endBelow = value;
    markNeedsLayout();
  }

  /// The alignment of the two parts in a row.
  CrossAxisAlignment get crossAxisAlignment => _crossAxisAlignment;
  CrossAxisAlignment _crossAxisAlignment;
  set crossAxisAlignment(CrossAxisAlignment value) {
    if (value == _crossAxisAlignment) return;
    _crossAxisAlignment = value;
    markNeedsLayout();
  }

  /// The distance from the top of the text to the center of the end part in a row.
  double? get endCenter => _endCenter;
  double? _endCenter;
  set endCenter(double? value) {
    if (value == _endCenter) return;
    _endCenter = value;
    markNeedsLayout();
  }

  /// The place of the end part below the text.
  AlignmentGeometry get endAlignment => _endAlignment;
  AlignmentGeometry _endAlignment;
  set endAlignment(AlignmentGeometry value) {
    if (value == _endAlignment) return;
    _endAlignment = value;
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

  /// True when the end part is below the text.
  bool get isBelow => _isBelow;
  bool _isBelow = false;

  RenderBox? get _text => childForSlot(FitRowSlot.text);
  RenderBox? get _end => childForSlot(FitRowSlot.end);

  @override
  Iterable<RenderBox> get children => [?_text, ?_end];

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  /// The place of the two parts for [constraints], with [measure] for the size of a part.
  _FitLayout _arrange(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
    double? Function(RenderBox child, BoxConstraints constraints) baselineOf,
  ) {
    final text = _text;
    final end = _end;
    final width = constraints.maxWidth;
    if (text == null) return const _FitLayout.empty();
    if (end == null) return _FitLayout(size: measure(text, _fullWidth(width)));
    final own = textWraps ? 0.0 : text.getMaxIntrinsicWidth(double.infinity);
    // The sum of three widths can have a small error.
    const error = 0.01;
    var below = endBelow;
    var endConstraints = BoxConstraints(maxWidth: width);
    if (!endBelow && !textWraps && width.isFinite) {
      final rest = width - gap - own;
      below = rest + error < end.getMaxIntrinsicWidth(double.infinity);
      if (!below) endConstraints = BoxConstraints(maxWidth: math.max(0, rest));
    }
    final endSize = measure(end, endConstraints);
    final free = width - gap - endSize.width;
    if (!endBelow && textWraps && width.isFinite) {
      below =
          (free + error < width / 3 && (textNeedsThird || free + error < text.getMaxIntrinsicWidth(double.infinity))) ||
          free + error < math.min(minTextWidth, width) ||
          free + error < text.getMinIntrinsicWidth(double.infinity);
    }
    final isLtr = direction == TextDirection.ltr;
    if (below) {
      final textSize = measure(text, _fullWidth(width));
      final top = textSize.height + runGap;
      final full = width.isFinite ? width : math.max(textSize.width, endSize.width);
      return _FitLayout(
        size: Size(full, top + endSize.height),
        end: Offset(endAlignment.resolve(direction).alongOffset(Offset(full - endSize.width, 0)).dx, top),
        isBelow: true,
      );
    }
    final textConstraints = _fullWidth(free);
    final textSize = measure(text, textConstraints);
    var textTop = 0.0;
    var endTop = 0.0;
    var height = endAddsHeight ? math.max(textSize.height, endSize.height) : textSize.height;
    final center = endCenter;
    final hasLine = crossAxisAlignment == CrossAxisAlignment.baseline && baselineOf(end, endConstraints) != null;
    switch (crossAxisAlignment) {
      case _ when center != null && !hasLine:
        endTop = math.max(0, center - endSize.height / 2);
        if (endAddsHeight) height = math.max(height, endTop + endSize.height);
      case CrossAxisAlignment.start || CrossAxisAlignment.stretch:
        break;
      case CrossAxisAlignment.end:
        textTop = height - textSize.height;
        endTop = height - endSize.height;
      case CrossAxisAlignment.center:
        textTop = (height - textSize.height) / 2;
        endTop = (height - endSize.height) / 2;
      case CrossAxisAlignment.baseline:
        final textLine = baselineOf(text, textConstraints) ?? textSize.height;
        final endLine = baselineOf(end, endConstraints) ?? endSize.height;
        final line = math.max(textLine, endLine);
        textTop = line - textLine;
        endTop = line - endLine;
        height = textTop + textSize.height;
        if (endAddsHeight) height = math.max(height, endTop + endSize.height);
    }
    return _FitLayout(
      size: Size(textSize.width + gap + endSize.width, height),
      textWidth: textSize.width,
      text: Offset(isLtr ? 0 : endSize.width + gap, textTop),
      end: Offset(isLtr ? textSize.width + gap : 0, endTop),
    );
  }

  /// The text takes the full [width], when there is a limit.
  static BoxConstraints _fullWidth(double width) =>
      width.isFinite ? BoxConstraints.tightFor(width: width) : const BoxConstraints();

  @override
  void performLayout() {
    final layout = _arrange(
      constraints,
      (child, constraints) => (child..layout(constraints, parentUsesSize: true)).size,
      (child, _) => child.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true),
    );
    _isBelow = layout.isBelow;
    size = constraints.constrain(layout.size);
    if (_text case final text?) (text.parentData! as BoxParentData).offset = layout.text;
    if (_end case final end?) (end.parentData! as BoxParentData).offset = layout.end;
  }

  _FitLayout _dry(BoxConstraints constraints) => _arrange(
    constraints,
    (child, constraints) => child.getDryLayout(constraints),
    (child, constraints) => child.getDryBaseline(constraints, TextBaseline.alphabetic),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => constraints.constrain(_dry(constraints).size);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final text = _text;
    if (text == null) return null;
    final layout = _dry(constraints);
    final width = constraints.maxWidth;
    final end = _end;
    final textWidth = end == null || layout.isBelow ? width : layout.textWidth;
    final line = text.getDryBaseline(_fullWidth(textWidth), baseline);
    return line == null ? null : line + layout.text.dy;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final text = _text;
    final line = text?.getDistanceToActualBaseline(baseline);
    return line == null ? null : line + (text!.parentData! as BoxParentData).offset.dy;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_text?.getMinIntrinsicWidth(double.infinity) ?? 0, _end?.getMinIntrinsicWidth(double.infinity) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final text = _text?.getMaxIntrinsicWidth(double.infinity) ?? 0;
    final end = _end?.getMaxIntrinsicWidth(double.infinity);
    if (end == null) return text;
    if (endBelow) return math.max(text, end);
    if (!textWraps) return text + gap + end;
    final own = math.max(text, minTextWidth) + gap + end;
    // One third of the width is for the text, thus the end part with its gap has two thirds.
    return textNeedsThird ? math.max(own, (gap + end) * 3 / 2) : own;
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _dry(BoxConstraints(maxWidth: width)).size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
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

class _FitLayout {
  const _FitLayout({
    required this.size,
    this.textWidth = 0,
    this.text = Offset.zero,
    this.end = Offset.zero,
    this.isBelow = false,
  });

  const _FitLayout.empty() : this(size: Size.zero);

  final Size size;
  final double textWidth;
  final Offset text;
  final Offset end;
  final bool isBelow;
}
