import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../l10n/scripts.g.dart';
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
    required this.strong,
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

  /// Takes the look from the theme, the language, and the text size of the user. [locale] is the language of the text, when
  /// it is not the language of the page.
  factory ProseLook.of(BuildContext context, {Locale? locale}) {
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
        locale: locale,
      ).copyWith(decoration: marks & ProseMarks.strike != 0 ? TextDecoration.lineThrough : TextDecoration.none);
    }

    return ProseLook._(
      styles: List.unmodifiable([for (var marks = 0; marks <= ProseMarks.code; marks++) style(marks)]),
      strong: mono.fontWeight.strong,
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

  /// The style of each set of [ProseMarks]. Use [styled] for a text: its letters can have no italic form.
  final List<TextStyle> styles;

  /// The weight of an emphasis that is not slanted.
  final FontWeight strong;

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

  /// The parts of [text] with [marks]. Letters with no italic form, for example of Arabic or Japanese, are never slanted: their
  /// emphasis has the weight [strong], also when the language of the page has an italic form.
  List<StyledRun> styled(String text, int marks) {
    final style = styles[marks];
    final isCode = marks & ProseMarks.code != 0;
    if (style.fontStyle != FontStyle.italic) return [(text: text, isCode: isCode, style: style)];
    final upright = style.copyWith(
      fontStyle: FontStyle.normal,
      fontWeight: style.fontWeight!.value < strong.value ? strong : style.fontWeight,
    );
    final parts = <StyledRun>[];
    bool? isUpright;
    var from = 0;
    // A character that is not a letter goes with the letters before it.
    for (final letter in _letters.allMatches(text)) {
      final next = letter[1] != null;
      if (isUpright != null && next != isUpright) {
        parts.add((text: text.substring(from, letter.start), isCode: isCode, style: isUpright ? upright : style));
        from = letter.start;
      }
      isUpright = next;
    }
    return parts..add((text: text.substring(from), isCode: isCode, style: isUpright ?? false ? upright : style));
  }

  /// The space for the bullets of a list, or for its numbers up to [last]. It is sufficient for one digit in each font. A
  /// longer number, and a larger text of the user, gets the width of the digits, the point, and the gap.
  double indentFor(int last) {
    final digits = '$last'.length;
    final size = base.fontSize!;
    if (digits < 2 && scaler.scale(size) <= size) return indent;
    final zero = TextPainter(
      text: TextSpan(text: '0', style: markerStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = math.max(indent, zero.width * (digits + 1));
    zero.dispose();
    return width;
  }

  /// The space between the number of an item and its text.
  double get numberGap => scaler.scale(base.fontSize!) / 4;

  /// Paints the bullet of an item. [edge] is the start edge of the first line of its text, with the [baseline] of the letters.
  /// An item of the second level has an open circle. The sizes are those of a browser: a third of the text, at the height of
  /// the middle of the small letters.
  void paintBullet(Canvas canvas, Offset edge, double baseline, TextDirection direction, {required bool open}) {
    final size = scaler.scale(base.fontSize!);
    final radius = size / 6;
    final x = direction == TextDirection.ltr ? -size * 0.9 : size * 0.9;
    final paint = Paint()..color = markerStyle.color!;
    if (open) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
    }
    canvas.drawCircle(edge + Offset(x, baseline - size / 3), open ? radius - 0.5 : radius, paint);
  }

  List<Object> get _parts => [
    ...styles,
    strong,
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

/// The letters. The first group has those of the scripts with no italic form.
final RegExp _letters = () {
  // Unicode has different codes for the scripts that share their letters.
  const codes = {
    'Hans': ['Hani', 'Bopo'],
    'Hant': ['Hani', 'Bopo'],
    'Jpan': ['Hira', 'Kana', 'Hani'],
    'Kore': ['Hang', 'Hani'],
  };
  final upright = {
    for (final script in ScriptTable.all)
      if (!script.italic) ...codes[script.code] ?? [script.code],
  };
  // Some signs are of more than one script, for example the dot in the middle of a line.
  return RegExp('(?!\\p{scx=Latn})([${upright.map((code) => '\\p{scx=$code}').join()}])|\\p{L}', unicode: true);
}();

/// A part of a text with its style. The style of inline code has no other format.
typedef StyledRun = ({String text, bool isCode, TextStyle style});

/// The spans of [runs]. A text has no padding, thus the last character before inline code and the last character of the code
/// get more space. [write] makes the spans of a part that starts at a place of the text.
List<InlineSpan> proseSpans(
  List<StyledRun> runs,
  ProseLook look,
  Iterable<InlineSpan> Function(String text, int at, TextStyle style) write,
) {
  final spans = <InlineSpan>[];
  var at = 0;
  for (final (i, (:text, :isCode, :style)) in runs.indexed) {
    final beforeCode = i + 1 < runs.length && runs[i + 1].isCode;
    if ((isCode || beforeCode) && !text.endsWith('\n')) {
      final last = text.length - text.characters.last.length;
      final spaced = style.copyWith(letterSpacing: (style.letterSpacing ?? 0) + look.inlinePadding.left);
      spans
        ..addAll(write(text.substring(0, last), at, style))
        ..addAll(write(text.substring(last), at + last, spaced));
    } else {
      spans.addAll(write(text, at, style));
    }
    at += text.length;
  }
  return spans;
}

/// The fills of inline code, one for each line. [boxes] are the boxes of its characters. The last character has the space of
/// the padding at the end side.
List<Rect> codeFills(Iterable<TextBox> boxes, ProseLook look, TextDirection direction) {
  final lines = <Rect>[];
  for (final box in boxes) {
    final rect = box.toRect();
    final isSameLine = lines.isNotEmpty && (lines.last.center.dy - rect.center.dy).abs() < rect.height / 2;
    isSameLine ? lines.last = lines.last.expandToInclude(rect) : lines.add(rect);
  }
  final pad = look.inlinePadding;
  final isLtr = direction == TextDirection.ltr;
  return [
    for (final (i, line) in lines.indexed)
      Rect.fromLTRB(
        line.left - (isLtr ? pad.left : 0),
        line.top - pad.top,
        line.right + (isLtr && i == lines.length - 1 ? 0 : pad.right),
        line.bottom + pad.bottom,
      ),
  ];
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
        final parent = block.level > 0 ? look.indentFor(place?.parentLast ?? 0) : 0.0;
        start = parent + look.indentFor(block.kind == ProseKind.numbers ? place?.last ?? 0 : 0);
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

  /// The styled text. The line below the composing text divides a run.
  TextSpan _span() {
    if (_isCode) return TextSpan(children: _pieces(block.text, 0, look.codeStyle));
    final isQuote = block.kind == ProseKind.quote;
    final runs = [
      for (final ProseRun(:text, :marks) in block.runs)
        for (final part in look.styled(text, marks))
          isQuote ? (text: part.text, isCode: part.isCode, style: part.style.copyWith(color: look.quoteColor)) : part,
    ];
    return TextSpan(style: look.base, children: proseSpans(runs, look, _pieces));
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
        final boxes = painter.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + text.length));
        for (final box in codeFills(boxes, look, direction)) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(box.shift(offset + textOffset), Radius.circular(look.inlineRadius)),
            fill,
          );
        }
      }
      at += text.length;
    }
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
    if (_marker case final marker?) {
      final x = isLtr ? edge - look.numberGap - marker.width : edge + look.numberGap;
      return marker.paint(canvas, offset + Offset(x, 0));
    }
    final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    look.paintBullet(
      canvas,
      offset + Offset(edge, 0),
      math.min(painter.preferredLineHeight, baseline),
      direction,
      open: block.level > 0,
    );
  }

  /// Ends the use of the layout.
  void dispose() {
    painter.dispose();
    _marker?.dispose();
  }
}
