import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'prose_model.dart';

// The look of a formatted text, and the layout and the painting of one block. The editor and the component prose use the same
// code, thus the user sees the text as the reader sees it.

/// The styles and the sizes of a formatted text at a place of the tree.
@immutable
final class ProseLook {
  const ProseLook._({
    required this.styles,
    required this.codeStyle,
    required this.markerStyle,
    required this.quoteColor,
    required this.ruleColor,
    required this.fill,
    required this.scaler,
    required this.direction,
    required this.blockGap,
    required this.itemGap,
    required this.indent,
    required this.quoteRule,
    required this.quotePadding,
    required this.codePadding,
    required this.codeRadius,
    required this.inlinePadding,
    required this.inlineRadius,
  });

  /// Takes the look from the theme, the language, and the text size of the user.
  factory ProseLook.of(BuildContext context) {
    final mono = context.mono;
    final geometry = ProseGeometry(mono);
    final isBold = MediaQuery.boldTextOf(context);
    TextStyle style(int marks) {
      if (marks & ProseMarks.code != 0) {
        // The font of the code does not make the line higher.
        return textStyleOf(
          context,
          MonoTextSize.code,
          code: true,
        ).copyWith(fontSize: geometry.inlineCodeSize, height: kTextHeightNone);
      }
      final weight = marks & ProseMarks.bold != 0 || isBold ? mono.fontWeight.bold : mono.fontWeight.regular;
      return textStyleOf(
        context,
        MonoTextSize.prose,
        weight: weight,
        italic: marks & ProseMarks.italic != 0,
      ).copyWith(decoration: marks & ProseMarks.strike != 0 ? TextDecoration.lineThrough : TextDecoration.none);
    }

    return ProseLook._(
      styles: List.unmodifiable([for (var marks = 0; marks <= ProseMarks.code; marks++) style(marks)]),
      codeStyle: textStyleOf(context, MonoTextSize.code, code: true),
      markerStyle: textStyleOf(context, MonoTextSize.prose, color: mono.color.fgMuted, tabular: true),
      quoteColor: mono.color.fg2,
      ruleColor: mono.color.lineStrong,
      fill: mono.color.selected,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      blockGap: mono.space.proseGap,
      itemGap: mono.space.x1,
      indent: mono.space.proseIndent,
      quoteRule: geometry.quoteRule,
      quotePadding: geometry.quotePadding,
      codePadding: EdgeInsets.symmetric(vertical: geometry.codePaddingBlock, horizontal: geometry.codePaddingInline),
      codeRadius: mono.radius.md,
      inlinePadding: EdgeInsets.symmetric(
        vertical: geometry.inlineCodePaddingBlock,
        horizontal: geometry.inlineCodePaddingInline,
      ),
      inlineRadius: mono.radius.xs,
    );
  }

  /// The style of each set of [ProseMarks].
  final List<TextStyle> styles;

  /// The style of a code block.
  final TextStyle codeStyle;

  /// The style of the number of an item. Its color is also the color of a bullet.
  final TextStyle markerStyle;

  /// The color of the text of a quote.
  final Color quoteColor;

  /// The color of the rule of a quote.
  final Color ruleColor;

  /// The fill of code.
  final Color fill;

  /// The text size of the user.
  final TextScaler scaler;

  /// The direction of the layout, for a block with no letter.
  final TextDirection direction;

  /// The space between two blocks, and between two items of a list.
  final double blockGap, itemGap;

  /// The space from the start side to the text of an item.
  final double indent;

  /// The width of the rule of a quote, and the space from the rule to the text.
  final double quoteRule, quotePadding;

  /// The padding and the corners of a code block.
  final EdgeInsets codePadding;

  /// The corners of a code block.
  final double codeRadius;

  /// The padding and the corners of inline code.
  final EdgeInsets inlinePadding;

  /// The corners of inline code.
  final double inlineRadius;

  /// The style of the text with no format.
  TextStyle get base => styles[0];

  List<Object> get _parts => [
    ...styles,
    codeStyle,
    markerStyle,
    quoteColor,
    ruleColor,
    fill,
    scaler,
    direction,
    ...[blockGap, itemGap, indent, quoteRule, quotePadding, codeRadius, inlineRadius],
    codePadding,
    inlinePadding,
  ];

  @override
  bool operator ==(Object other) => identical(this, other) || other is ProseLook && listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hash(base, codeStyle, scaler, direction, fill);
}

/// The place of an item in its list: its number, the largest number of its list, and the largest number of the list around it.
typedef ItemPlace = ({int number, int last, int parentLast});

/// The places of the items of [blocks]. A block that is not an item has null.
List<ItemPlace?> itemPlaces(List<ProseBlock> blocks) {
  final out = <ItemPlace?>[];
  for (final group in ProseGroup.of(blocks)) {
    if (!group.kind.isItem) {
      out.add(null);
      continue;
    }
    final last = group.start + group.items.length - 1;
    for (var i = 0; i < group.items.length; i++) {
      out.add((number: group.start + i, last: last, parentLast: 0));
      final items = group.items[i].items;
      final start = items.isEmpty ? 1 : items.first.start ?? 1;
      for (var n = 0; n < items.length; n++) {
        out.add((number: start + n, last: start + items.length - 1, parentLast: last));
      }
    }
  }
  return out;
}

/// The layout of one block at a width, and its painting.
final class BlockLayout {
  /// Makes the layout. [composing] is the part of the text that the input method composes: it has a line.
  BlockLayout(this.block, this.look, this.width, {this.place, this.composing = TextRange.empty})
    : direction = block.kind == ProseKind.code ? TextDirection.ltr : directionOf(block.text, look.direction) {
    _layout();
  }

  /// The block.
  final ProseBlock block;

  /// The look.
  final ProseLook look;

  /// The width of the block with its indent.
  final double width;

  /// The place in a list.
  final ItemPlace? place;

  /// The part that the input method composes.
  final TextRange composing;

  /// The direction of the text: that of its first letter. Code goes from left to right.
  final TextDirection direction;

  /// The top of the block in the text. The text sets it.
  double top = 0;

  /// The scroll of a code block that is wider than the text.
  double scroll = 0;

  /// The place of the characters.
  late final TextPainter painter;
  TextPainter? _marker;

  /// The place of the text in the block, with no scroll.
  late final Offset textOffset;

  /// The height of the block.
  late final double height;

  bool get _isCode => block.kind == ProseKind.code;

  /// The largest [scroll].
  double get maxScroll => _isCode ? math.max(0, painter.width + look.codePadding.horizontal - width).ceilToDouble() : 0;

  /// The place of the text in the block now.
  Offset get origin => scroll == 0 ? textOffset : textOffset.translate(-scroll, 0);

  static bool _sameList(ItemPlace? a, ItemPlace? b) =>
      a == b || a != null && b != null && a.number == b.number && a.last == b.last && a.parentLast == b.parentLast;

  /// True when this layout is correct for these values.
  bool isFor(ProseBlock block, ProseLook look, double width, ItemPlace? place, TextRange composing) =>
      identical(block, this.block) &&
      width == this.width &&
      composing == this.composing &&
      _sameList(place, this.place) &&
      look == this.look;

  void _layout() {
    final base = _isCode ? look.codeStyle : look.base;
    painter = TextPainter(
      text: _span(),
      textDirection: direction,
      textScaler: look.scaler,
      strutStyle: StrutStyle.fromTextStyle(base, forceStrutHeight: true),
    );
    final double start;
    switch (block.kind) {
      case ProseKind.code:
        painter.layout();
        textOffset = look.codePadding.topLeft;
        height = painter.height + look.codePadding.vertical;
        return;
      case ProseKind.bullets || ProseKind.numbers:
        final parent = block.level > 0 ? _indentFor(place?.parentLast ?? 0) : 0.0;
        start = parent + _indentFor(block.kind == ProseKind.numbers ? place?.last ?? 0 : 0);
        if (block.kind == ProseKind.numbers) {
          _marker = TextPainter(
            text: TextSpan(text: '${place?.number ?? 1}.', style: look.markerStyle),
            textDirection: direction,
            textScaler: look.scaler,
            strutStyle: StrutStyle.fromTextStyle(look.base, forceStrutHeight: true),
          )..layout();
        }
      case ProseKind.quote:
        start = look.quoteRule + look.quotePadding;
      case ProseKind.paragraph:
        start = 0;
    }
    final inner = math.max(0.0, width - start);
    painter.layout(minWidth: inner, maxWidth: inner);
    textOffset = Offset(direction == TextDirection.ltr ? start : 0, 0);
    height = painter.height;
  }

  /// The indent has sufficient space for one digit in each font. A longer number, and a larger text of the user, gets the
  /// width of the digits, the point, and the gap.
  double _indentFor(int last) {
    final digits = '$last'.length;
    final size = look.base.fontSize!;
    if (digits < 2 && look.scaler.scale(size) <= size) return look.indent;
    final zero = TextPainter(
      text: TextSpan(text: '0', style: look.markerStyle),
      textDirection: TextDirection.ltr,
      textScaler: look.scaler,
    )..layout();
    final indent = math.max(look.indent, zero.width * (digits + 1));
    zero.dispose();
    return indent;
  }

  /// The styled text. The line below the composing text divides a run.
  TextSpan _span() {
    if (_isCode) return TextSpan(children: _pieces(block.text, 0, look.codeStyle));
    final spans = <InlineSpan>[];
    var at = 0;
    for (var i = 0; i < block.runs.length; i++) {
      final ProseRun(:text, :marks) = block.runs[i];
      final isCode = marks & ProseMarks.code != 0;
      final beforeCode = i + 1 < block.runs.length && block.runs[i + 1].marks & ProseMarks.code != 0;
      var style = look.styles[marks];
      if (block.kind == ProseKind.quote) style = style.copyWith(color: look.quoteColor);
      // A text has no padding. The last character before the code and the last character of the code get more space.
      if ((isCode || beforeCode) && !text.endsWith('\n')) {
        final last = text.length - text.characters.last.length;
        final spaced = style.copyWith(letterSpacing: (style.letterSpacing ?? 0) + look.inlinePadding.left);
        spans
          ..addAll(_pieces(text.substring(0, last), at, style))
          ..addAll(_pieces(text.substring(last), at + last, spaced));
      } else {
        spans.addAll(_pieces(text, at, style));
      }
      at += text.length;
    }
    return TextSpan(style: look.base, children: spans);
  }

  List<TextSpan> _pieces(String text, int at, TextStyle style) {
    if (text.isEmpty) return const [];
    final from = (composing.start - at).clamp(0, text.length);
    final to = (composing.end - at).clamp(0, text.length);
    if (!composing.isValid || from >= to) return [TextSpan(text: text, style: style)];
    final line = TextDecoration.combine([
      if (style.decoration case final own? when own != TextDecoration.none) own,
      TextDecoration.underline,
    ]);
    return [
      if (from > 0) TextSpan(text: text.substring(0, from), style: style),
      TextSpan(
        text: text.substring(from, to),
        style: style.copyWith(decoration: line),
      ),
      if (to < text.length) TextSpan(text: text.substring(to), style: style),
    ];
  }

  /// Paints the fill below the text: a code block, inline code, and the rule of a quote. [offset] is the place of the block.
  void paintFill(Canvas canvas, Offset offset) {
    final fill = Paint()..color = look.fill;
    if (_isCode) {
      canvas.drawRRect(RRect.fromRectAndRadius(offset & Size(width, height), Radius.circular(look.codeRadius)), fill);
      return;
    }
    if (block.kind == ProseKind.quote) {
      final x = direction == TextDirection.ltr ? 0.0 : width - look.quoteRule;
      canvas.drawRect((offset + Offset(x, 0)) & Size(look.quoteRule, height), Paint()..color = look.ruleColor);
    }
    var at = 0;
    for (final ProseRun(:text, :marks) in block.runs) {
      if (marks & ProseMarks.code != 0) {
        for (final box in _codeBoxes(at, at + text.length)) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(box.shift(offset + textOffset), Radius.circular(look.inlineRadius)),
            fill,
          );
        }
      }
      at += text.length;
    }
  }

  /// The boxes of inline code, one for each line. The last character has the space of the padding at the end side.
  Iterable<Rect> _codeBoxes(int from, int to) {
    final lines = <Rect>[];
    for (final box in painter.getBoxesForSelection(TextSelection(baseOffset: from, extentOffset: to))) {
      final rect = box.toRect();
      final isSameLine = lines.isNotEmpty && (lines.last.center.dy - rect.center.dy).abs() < rect.height / 2;
      isSameLine ? lines.last = lines.last.expandToInclude(rect) : lines.add(rect);
    }
    final pad = look.inlinePadding;
    return [
      for (final (i, line) in lines.indexed)
        Rect.fromLTRB(
          line.left - (direction == TextDirection.ltr ? pad.left : 0),
          line.top - pad.top,
          line.right + (direction == TextDirection.ltr && i == lines.length - 1 ? 0 : pad.right),
          line.bottom + pad.bottom,
        ),
    ];
  }

  /// Paints the text, and the bullet or the number of an item. [below] paints between the fill and the text, for example the
  /// selection.
  void paint(Canvas canvas, Offset offset, {VoidCallback? below}) {
    paintFill(canvas, offset);
    if (_isCode && maxScroll > 0) {
      canvas
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(offset & Size(width, height), Radius.circular(look.codeRadius)));
      below?.call();
      painter.paint(canvas, offset + origin);
      canvas.restore();
      return;
    }
    below?.call();
    painter.paint(canvas, offset + origin);
    if (block.kind.isItem) _paintMarker(canvas, offset);
  }

  void _paintMarker(Canvas canvas, Offset offset) {
    final isLtr = direction == TextDirection.ltr;
    final edge = isLtr ? textOffset.dx : painter.width;
    final size = look.scaler.scale(look.base.fontSize!);
    if (_marker case final marker?) {
      final gap = size / 4;
      final x = isLtr ? edge - gap - marker.width : edge + gap;
      return marker.paint(canvas, offset + Offset(x, 0));
    }
    // The sizes of a browser: a third of the text, at the height of the middle of the small letters.
    final line = painter.preferredLineHeight;
    final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final radius = size / 6;
    final center = Offset(isLtr ? edge - size * 0.9 : edge + size * 0.9, math.min(line, baseline) - size / 3);
    final paint = Paint()..color = look.markerStyle.color!;
    if (block.level > 0) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
    }
    canvas.drawCircle(offset + center, block.level > 0 ? radius - 0.5 : radius, paint);
  }

  /// Ends the use of the layout.
  void dispose() {
    painter.dispose();
    _marker?.dispose();
  }
}
