import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import 'prose_blocks.dart';
import 'prose_code.dart';
import 'prose_look.dart';
import 'prose_model.dart';
import 'prose_paragraph.dart';
import 'prose_read.dart';
import 'prose_write.dart';

export 'prose_blocks.dart' hide blocksOf;

/// Shows a long text with the eight formats: bold, italic, strikethrough, inline code, lists with bullets, lists with
/// numbers, quotes, and code blocks.
///
/// ```dart
/// MonoProse(product.description)
/// ```
///
/// Use it for a long text. A title, a caption, a name, and a comment stay plain text in a `MonoText`. The editor for the
/// text is `MonoRichTextEditor`.
class MonoProse extends StatefulWidget {
  /// Shows the saved text of a user: a Markdown text. Only the eight formats have a look. A link, an image, a heading, a
  /// table, and HTML show as text.
  const MonoProse(String this.markdown, {super.key, this.locale, this.codeLabel, this.quoteLabel}) : blocks = null;

  /// Shows a text that the app writes, for example with a part in a different language.
  const MonoProse.blocks(List<MonoProseBlock> this.blocks, {super.key, this.locale, this.codeLabel, this.quoteLabel})
    : markdown = null;

  /// The saved text.
  final String? markdown;

  /// The text of the app.
  final List<MonoProseBlock>? blocks;

  /// The language of the text, when it is not the language of the page. It gives the form of an italic text, and the voice of
  /// a screen reader.
  final Locale? locale;

  /// A different name of a code block for a screen reader. The default is "Code".
  final String? codeLabel;

  /// A different name of a quote for a screen reader. The default is "Quote".
  final String? quoteLabel;

  @override
  State<MonoProse> createState() => _MonoProseState();
}

class _MonoProseState extends State<MonoProse> {
  late List<MonoProseBlock> _blocks = _read();

  List<MonoProseBlock> _read() => widget.blocks ?? blocksOf(parseProse(widget.markdown!));

  @override
  void didUpdateWidget(MonoProse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.markdown != widget.markdown || oldWidget.blocks != widget.blocks) _blocks = _read();
  }

  @override
  Widget build(BuildContext context) {
    final look = ProseLook.of(context, locale: widget.locale);
    final layout = Directionality.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: look.blockGap,
      children: [
        for (final block in _blocks)
          Directionality(
            textDirection: block.kind == ProseKind.code ? layout : directionOf(block.texts.join(' ')),
            child: _block(context, look, block),
          ),
      ],
    );
  }

  Widget _block(BuildContext context, ProseLook look, MonoProseBlock block) {
    final words = MonoLocalizations.of(context);
    return switch (block.kind) {
      ProseKind.paragraph => Semantics(container: true, child: _text(look, block.runs)),
      ProseKind.quote => Semantics(
        container: true,
        label: widget.quoteLabel ?? words.proseQuote,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: look.ruleColor, width: look.quoteRule),
            ),
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: look.quoteRule + look.quotePadding),
            child: _text(look, block.runs, color: look.quoteColor),
          ),
        ),
      ),
      ProseKind.code => ProseCode(block.runs, look: look, label: widget.codeLabel ?? words.proseCode),
      ProseKind.bullets || ProseKind.numbers => _list(look, block, ProseBullet.filled),
    };
  }

  Widget _text(ProseLook look, List<MonoProseRun> runs, {Color? color, ProseBullet? bullet}) =>
      ProseParagraph(runs, look: look, locale: widget.locale, color: color, bullet: bullet);

  Widget _list(ProseLook look, MonoProseBlock list, ProseBullet bullet) {
    final isNumbers = list.kind == ProseKind.numbers;
    final indent = look.indentFor(isNumbers ? list.start + list.items.length - 1 : 0);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: look.itemGap,
        children: [
          for (final (i, item) in list.items.indexed)
            Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.listItem,
              child: _item(look, item, indent, bullet, isNumbers ? '${list.start + i}.' : null),
            ),
        ],
      ),
    );
  }

  Widget _item(ProseLook look, MonoProseItem item, double indent, ProseBullet bullet, String? number) {
    final hasText = item.runs.any((run) => run.text.isNotEmpty);
    final list = item.list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: look.itemGap,
      children: [
        // An item with no text and with a list shows only the list.
        if (hasText || list == null)
          Semantics(
            container: true,
            label: number,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: indent,
                  child: number == null
                      ? null
                      : Padding(
                          padding: EdgeInsetsDirectional.only(end: look.numberGap),
                          child: ExcludeSemantics(
                            child: Text(
                              number,
                              style: look.markerStyle,
                              strutStyle: StrutStyle.fromTextStyle(look.base, forceStrutHeight: true),
                              textAlign: TextAlign.end,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                            ),
                          ),
                        ),
                ),
                Expanded(child: _text(look, item.runs, bullet: number == null ? bullet : null)),
              ],
            ),
          ),
        if (list != null)
          Padding(
            padding: EdgeInsetsDirectional.only(start: indent),
            child: _list(look, list, ProseBullet.open),
          ),
      ],
    );
  }
}

/// The functions for the Markdown text of a `MonoProse` and of a `MonoRichTextEditor`.
abstract final class MonoMarkdown {
  /// Keeps only the eight formats of [markdown]. In the result, no renderer of Markdown finds HTML, a link, an image, a
  /// heading, or a table. Use it before you save a text that does not come from the editor.
  static String clean(String markdown) => cleanProse(markdown);

  /// The number of the characters that the reader sees. The marks and the line breaks are not in the count.
  static int count(String markdown) => proseLength(parseProse(markdown));
}
