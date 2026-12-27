import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// A name with the verified sign after its last word. The sign is always on the line of that word.
///
/// A widget in a text can go alone to a new line. Thus the text keeps a place for the sign with a space that has no line break
/// before it, and the sign goes to that place.
class VerifiedName extends StatelessWidget {
  /// Shows [name].
  const VerifiedName({super.key, required this.name, required this.verified, required this.underlined});

  /// The name.
  final String name;

  /// True shows the sign.
  final bool verified;

  /// True at hover of a link.
  final bool underlined;

  static const String _space = '\u00a0';

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final layout = Directionality.of(context);
    final style = textStyleOf(
      context,
      MonoTextSize.small,
      weight: mono.fontWeight.strong,
    ).copyWith(decoration: underlined ? TextDecoration.underline : TextDecoration.none);
    final scaler = MediaQuery.textScalerOf(context);
    final size = scaler.scale(style.fontSize!);
    final own = directionOf(name, layout);
    final gap = IdentityLineGeometry(mono).verifiedGap;
    final text = Text.rich(
      TextSpan(text: name, children: [if (verified) _place(style, scaler, own, gap + size)]),
      style: style,
      textDirection: own,
      textAlign: sideOf(TextAlign.start, layout),
    );
    if (!verified) return text;
    return _SignAtEnd(
      index: name.length,
      gap: gap,
      children: [
        text,
        _Sign(size: size),
      ],
    );
  }

  /// Spaces with a sum of [width] or more. A text from right to left ignores the letter spacing, thus it has more than one
  /// space.
  static TextSpan _place(TextStyle style, TextScaler scaler, TextDirection direction, double width) {
    final painter = TextPainter(
      text: TextSpan(text: _space, style: style),
      textScaler: scaler,
      textDirection: direction,
    )..layout();
    final one = painter.width;
    painter.dispose();
    return TextSpan(
      text: direction == TextDirection.ltr ? _space : _space * math.max(1, (width / math.max(1, one)).ceil()),
      style: TextStyle(
        letterSpacing: direction == TextDirection.ltr ? width - one : 0,
        decoration: TextDecoration.none,
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.mono.color;
    return Stack(
      alignment: Alignment.center,
      children: [
        // The check of the icon is a hole. This circle gives it its color.
        SizedBox.square(
          dimension: size / 2,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color.accentFg, shape: BoxShape.circle),
          ),
        ),
        MonoIcon(MonoIcons.verifiedFilled, size: size, color: color.accent),
      ],
    );
  }
}

class _SignAtEnd extends MultiChildRenderObjectWidget {
  const _SignAtEnd({required this.index, required this.gap, required super.children});

  /// The index of the first space that keeps the place.
  final int index;

  /// The gap after the last word.
  final double gap;

  @override
  _RenderSignAtEnd createRenderObject(BuildContext context) => _RenderSignAtEnd(index, gap);

  @override
  void updateRenderObject(BuildContext context, _RenderSignAtEnd renderObject) => renderObject.update(index, gap);
}

class _SignParentData extends ContainerBoxParentData<RenderBox> {}

/// Puts the second child on the spaces at the end of the text.
class _RenderSignAtEnd extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SignParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SignParentData> {
  _RenderSignAtEnd(this._index, this._gap);

  int _index;
  double _gap;
  void update(int index, double gap) {
    if (index == _index && gap == _gap) return;
    _index = index;
    _gap = gap;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SignParentData) child.parentData = _SignParentData();
  }

  @override
  void performLayout() {
    final text = firstChild! as RenderParagraph..layout(constraints, parentUsesSize: true);
    final sign = lastChild!..layout(const BoxConstraints(), parentUsesSize: true);
    size = text.size;
    final place = text.getBoxesForSelection(TextSelection(baseOffset: _index, extentOffset: _index + 1)).first.toRect();
    (sign.parentData! as _SignParentData).offset = Offset(
      text.textDirection == TextDirection.ltr ? place.left + _gap : place.right - _gap - sign.size.width,
      place.center.dy - sign.size.height / 2,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => firstChild!.getDryLayout(constraints);

  @override
  double? computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) =>
      firstChild!.getDryBaseline(constraints, baseline);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => firstChild!.getDistanceToActualBaseline(baseline);

  @override
  double computeMinIntrinsicWidth(double height) => firstChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => firstChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => firstChild!.getMaxIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}
