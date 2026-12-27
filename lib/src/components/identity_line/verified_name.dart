import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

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
/// before it, and the sign goes to that place. A line can also end in a word that is longer than the line: the text then gets
/// less width, thus the sign has a place after the last letter.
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
    // A line can end after a space, thus a space at the end of the name would put the sign on a new line.
    final name = this.name.trimRight();
    final style = textStyleOf(
      context,
      MonoTextSize.small,
      weight: mono.fontWeight.strong,
    ).copyWith(decoration: underlined ? TextDecoration.underline : TextDecoration.none);
    final scaler = MediaQuery.textScalerOf(context);
    final size = scaler.scale(style.fontSize!);
    final own = directionOf(name);
    final gap = IdentityLineGeometry(mono).verifiedGap;
    final text = Text.rich(
      TextSpan(text: name, children: [if (verified) _place(style, scaler, own, gap + size)]),
      style: style,
      textDirection: own,
      textAlign: sideOf(TextAlign.start, layout),
    );
    if (!verified) return text;
    return _SignAtEnd(
      last: name.isEmpty ? 0 : name.length - name.characters.last.length,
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
  const _SignAtEnd({required this.last, required this.index, required this.gap, required super.children});

  /// The index of the last letter of the name.
  final int last;

  /// The index of the first space that keeps the place.
  final int index;

  /// The gap after the last word.
  final double gap;

  @override
  _RenderSignAtEnd createRenderObject(BuildContext context) => _RenderSignAtEnd(last, index, gap);

  @override
  void updateRenderObject(BuildContext context, _RenderSignAtEnd renderObject) => renderObject.update(last, index, gap);
}

class _SignParentData extends ContainerBoxParentData<RenderBox> {}

/// Puts the second child on the spaces at the end of the text.
class _RenderSignAtEnd extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SignParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SignParentData> {
  _RenderSignAtEnd(this._last, this._index, this._gap);

  int _last, _index;
  double _gap;
  void update(int last, int index, double gap) {
    if (last == _last && index == _index && gap == _gap) return;
    _last = last;
    _index = index;
    _gap = gap;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SignParentData) child.parentData = _SignParentData();
  }

  /// The paragraph of the text. In a selection area of the app, the text has more parts around it.
  static RenderParagraph _paragraphIn(RenderObject child) {
    if (child is RenderParagraph) return child;
    RenderParagraph? found;
    child.visitChildren((inner) => found ??= _paragraphIn(inner));
    return found!;
  }

  @override
  void performLayout() {
    final text = firstChild!..layout(constraints, parentUsesSize: true);
    final sign = lastChild!..layout(const BoxConstraints(), parentUsesSize: true);
    final paragraph = _paragraphIn(text);
    Rect boxOf(int start, int end) =>
        paragraph.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end)).last.toRect();
    final isLtr = paragraph.textDirection == TextDirection.ltr;
    size = text.size;
    var place = boxOf(_index, _index + 1);
    var left = isLtr ? place.left + _gap : place.right - _gap - sign.size.width;
    if (_last < _index && place.center.dy > boxOf(_last, _index).bottom) {
      // The last word fills its line.
      final part = _gap + sign.size.width;
      final room = math.max(0.0, constraints.maxWidth - part);
      text.layout(BoxConstraints(maxWidth: room), parentUsesSize: true);
      (text.parentData! as _SignParentData).offset = Offset(isLtr ? 0 : part, 0);
      place = boxOf(_last, _index);
      left = isLtr ? place.right + _gap : place.left + part - _gap - sign.size.width;
      // The spaces for the sign can be on a line of their own, which stays out of the size.
      final line = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: _last, extentOffset: _index),
        boxHeightStyle: BoxHeightStyle.max,
      );
      size = constraints.constrain(Size(text.size.width + part, line.last.bottom));
    } else {
      (text.parentData! as _SignParentData).offset = Offset.zero;
    }
    (sign.parentData! as _SignParentData).offset = Offset(left, place.center.dy - sign.size.height / 2);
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
