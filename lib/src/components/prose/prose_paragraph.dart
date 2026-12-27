import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';
import 'prose_blocks.dart';
import 'prose_look.dart';
import 'prose_model.dart';

/// The bullet before the text of an item.
enum ProseBullet {
  /// The first level.
  filled,

  /// The second level.
  open,
}

/// The text of one block with its formats. It gives the text to a selection of the app.
class ProseParagraph extends StatelessWidget {
  /// Shows [runs].
  const ProseParagraph(
    this.runs, {
    super.key,
    required this.look,
    this.color,
    this.locale,
    this.bullet,
    this.isBlock = false,
  });

  /// The text.
  final List<MonoProseRun> runs;

  /// The styles and the sizes.
  final ProseLook look;

  /// The color. The default is the color of [look].
  final Color? color;

  /// The language of the text, when it is not the language of the page.
  final Locale? locale;

  /// The bullet at the start side of the text, outside of the box of the text.
  final ProseBullet? bullet;

  /// True for a code block: the lines do not wrap, and the text goes from left to right.
  final bool isBlock;

  int _marks(MonoProseRun run) => ProseMarks.clean(
    (run.bold ? ProseMarks.bold : 0) |
        (run.italic ? ProseMarks.italic : 0) |
        (run.strike ? ProseMarks.strike : 0) |
        (run.code ? ProseMarks.code : 0),
  );

  @override
  Widget build(BuildContext context) {
    final looks = <Locale, ProseLook>{};
    final styled = <StyledRun>[];
    final locales = <Locale?>[];
    final codes = <TextRange>[];
    var at = 0;
    for (final run in runs) {
      if (run.text.isEmpty) continue;
      final own = run.locale;
      final from = own == null ? look : looks[own] ??= ProseLook.of(context, locale: own);
      final marks = _marks(run);
      styled.add((
        text: run.text,
        isCode: run.code && !isBlock,
        style: isBlock ? look.codeStyle : from.styles[marks].copyWith(color: color),
      ));
      locales.add(own ?? locale);
      if (run.code && !isBlock) codes.add(TextRange(start: at, end: at + run.text.length));
      at += run.text.length;
    }
    final ends = <int>[];
    at = 0;
    for (final run in styled) {
      ends.add(at += run.text.length);
    }
    Iterable<InlineSpan> write(String text, int at, TextStyle style) => [
      if (text.isNotEmpty) TextSpan(text: text, style: style, locale: locales[ends.indexWhere((end) => at < end)]),
    ];
    final base = isBlock ? look.codeStyle : look.base;
    final registrar = SelectionContainer.maybeOf(context);
    final selection = DefaultSelectionStyle.of(context);
    final text = _ProseText(
      text: TextSpan(style: base, locale: locale, children: proseSpans(styled, look, write)),
      textDirection: isBlock ? TextDirection.ltr : Directionality.of(context),
      textScaler: look.scaler,
      strutStyle: StrutStyle.fromTextStyle(base, forceStrutHeight: true),
      softWrap: !isBlock,
      locale: locale,
      selectionRegistrar: registrar,
      selectionColor: selection.selectionColor ?? context.mono.color.accent.withValues(alpha: 0.3),
      look: look,
      codes: codes,
      bullet: bullet,
    );
    if (registrar == null) return text;
    return MouseRegion(cursor: selection.mouseCursor ?? SystemMouseCursors.text, child: text);
  }
}

class _ProseText extends RichText {
  _ProseText({
    required super.text,
    required super.textDirection,
    required super.textScaler,
    required super.strutStyle,
    required super.softWrap,
    required super.locale,
    required super.selectionRegistrar,
    required super.selectionColor,
    required this.look,
    required this.codes,
    required this.bullet,
  });

  final ProseLook look;
  final List<TextRange> codes;
  final ProseBullet? bullet;

  @override
  RenderParagraph createRenderObject(BuildContext context) => _RenderProseText(
    text,
    look: look,
    codes: codes,
    bullet: bullet,
    textDirection: textDirection!,
    textScaler: textScaler,
    strutStyle: strutStyle,
    softWrap: softWrap,
    locale: locale ?? Localizations.maybeLocaleOf(context),
    registrar: selectionRegistrar,
    selectionColor: selectionColor,
  );

  @override
  void updateRenderObject(BuildContext context, covariant _RenderProseText renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.updateLook(look, codes, bullet);
  }
}

/// A paragraph that paints the fill of inline code below its letters, and the bullet of an item.
class _RenderProseText extends RenderParagraph {
  _RenderProseText(
    super.text, {
    required this._look,
    required this._codes,
    required this._bullet,
    required super.textDirection,
    required super.textScaler,
    required super.strutStyle,
    required super.softWrap,
    required super.locale,
    required super.registrar,
    required super.selectionColor,
  });

  ProseLook _look;
  List<TextRange> _codes;
  ProseBullet? _bullet;

  void updateLook(ProseLook look, List<TextRange> codes, ProseBullet? bullet) {
    if (look == _look && codes == _codes && bullet == _bullet) return;
    _look = look;
    _codes = codes;
    _bullet = bullet;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final fill = Paint()..color = _look.fill;
    for (final TextRange(:start, :end) in _codes) {
      final boxes = getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end));
      for (final box in codeFills(boxes, _look, textDirection)) {
        context.canvas.drawRRect(RRect.fromRectAndRadius(box.shift(offset), Radius.circular(_look.inlineRadius)), fill);
      }
    }
    if (_bullet case final bullet?) {
      final isLtr = textDirection == TextDirection.ltr;
      final baseline = computeDistanceToActualBaseline(TextBaseline.alphabetic);
      _look.paintBullet(
        context.canvas,
        offset + Offset(isLtr ? 0 : size.width, 0),
        baseline,
        textDirection,
        open: bullet == ProseBullet.open,
      );
    }
    super.paint(context, offset);
  }
}
