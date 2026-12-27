import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/group_name.dart';
import '../../base/motion.dart';
import '../../base/plain_copy.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/tokens.g.dart';
import 'linked_text.dart';

/// The color of a text. With a signal color, the words must also tell the signal, for example "In stock".
enum MonoTextColor {
  /// The strong text color. The display size and the titles have it.
  strong,

  /// The secondary text color.
  secondary,

  /// The muted text color, for a detail.
  muted,

  /// A good result.
  success,

  /// Something needs attention.
  warning,

  /// An error.
  danger;

  Color _of(MonoTokens mono) => switch (this) {
    strong => mono.color.fgStrong,
    secondary => mono.color.fg2,
    muted => mono.color.fgMuted,
    success => mono.color.successText,
    warning => mono.color.warningText,
    danger => mono.color.dangerText,
  };
}

/// A part of a [MonoText.rich]: a text, one strong name or value, an emphasis, or a link.
@immutable
final class MonoSpan {
  /// A part with no action.
  const MonoSpan(
    this.text, {
    this.strong = false,
    this.emphasis = false,
    this.color,
    this.tabular = false,
    this.locale,
    this.semanticLabel,
  }) : _isLink = false,
       onPressed = null;

  /// A link in a sentence. It has an underline, and it can continue on the next line.
  const MonoSpan.link(this.text, {required this.onPressed, this.locale, this.semanticLabel})
    : _isLink = true,
      strong = false,
      emphasis = false,
      color = null,
      tabular = false;

  /// The words.
  final String text;

  /// True for one name or one value in the text.
  final bool strong;

  /// True for an emphasis. It is italic, or strong in a script that has no italic form.
  final bool emphasis;

  /// A different color.
  final MonoTextColor? color;

  /// True gives each digit the same width.
  final bool tabular;

  /// The language of this part, when it is not the language of the text. It selects the font and the script.
  final Locale? locale;

  /// A different text for a screen reader.
  final String? semanticLabel;

  /// The action of a link.
  final VoidCallback? onPressed;

  final bool _isLink;
}

/// A text in the type scale of the design.
///
/// It follows the text size of the user, wraps, and starts at the start edge. For the title of a page or of a section, use
/// [MonoHeading]. For a link alone on its line, use [MonoTextLink].
///
/// ```dart
/// MonoText.rich([
///   const MonoSpan('The bag is for '),
///   const MonoSpan('Sam Rivera', strong: true),
///   const MonoSpan('. Read the '),
///   MonoSpan.link('delivery rules', onPressed: openRules),
///   const MonoSpan('.'),
/// ])
/// ```
///
/// In a test of an app, find a text that has a number with `find.textContaining`: a component of this package can put
/// invisible marks for the direction around a number.
class MonoText extends StatelessWidget {
  /// Shows [data].
  const MonoText(
    String this.data, {
    super.key,
    this.size = MonoTextSize.body,
    this.color,
    this.strong = false,
    this.tabular = false,
    this.textAlign,
    this.maxLines,
    this.locale,
    this.semanticLabel,
  }) : spans = const [];

  /// Shows [spans] as one text.
  const MonoText.rich(
    this.spans, {
    super.key,
    this.size = MonoTextSize.body,
    this.color,
    this.strong = false,
    this.tabular = false,
    this.textAlign,
    this.maxLines,
    this.locale,
  }) : data = null,
       semanticLabel = null;

  /// The text, or null for [MonoText.rich].
  final String? data;

  /// The parts of a [MonoText.rich].
  final List<MonoSpan> spans;

  /// The style of the type scale. The display size, the titles, and body-strong have the strong weight.
  final MonoTextSize size;

  /// The color. Null gives the strong text color to the display size and to the titles, and the text color to the others.
  final MonoTextColor? color;

  /// True gives the strong weight to a text that is one name or one value.
  final bool strong;

  /// True gives each digit the same width, for a price or a count that changes or that is in a column.
  final bool tabular;

  /// The place in the line. The start is the right edge in a layout from right to left.
  final TextAlign? textAlign;

  /// The maximum number of lines. The text then ends with an ellipsis, and a screen reader reads all of it. While a link in
  /// the text has the focus of a keyboard, all the lines show.
  final int? maxLines;

  /// The language of the text, when it is not the language of the page. It selects the font and the script.
  final Locale? locale;

  /// A different text for a screen reader.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final isTitle = _isTitle(size);
    final weight = strong || isTitle || size == MonoTextSize.bodyStrong
        ? mono.fontWeight.strong
        : mono.fontWeight.regular;
    TextStyle styleOf(MonoSpan? span) => textStyleOf(
      context,
      size,
      color: (span?.color ?? color)?._of(mono) ?? (isTitle ? mono.color.fgStrong : mono.color.fg),
      weight: (span?.strong ?? false) ? mono.fontWeight.strong : weight,
      tabular: tabular || (span?.tabular ?? false),
      italic: span?.emphasis ?? false,
      locale: span?.locale ?? locale,
    );

    final layout = Directionality.of(context);
    final words = data ?? [for (final span in spans) span.text].join();
    final links = <LinkPart>[];
    var start = 0;
    final children = <InlineSpan>[];
    for (final span in spans) {
      final text = signedData(span.text);
      final end = start + text.length;
      var style = partStyleOf(context, styleOf(span));
      if (span._isLink) {
        links.add(LinkPart(start: start, end: end, label: span.semanticLabel ?? span.text, onPressed: span.onPressed));
        style = linkStyle(mono, style);
      }
      final label = span.semanticLabel ?? (text == span.text ? null : span.text);
      children.add(TextSpan(text: text, style: style, semanticsLabel: label, locale: span.locale));
      start = end;
    }
    final text = data == null ? null : signedData(data!);
    final linked = LinkedText(
      source: 'text',
      text: TextSpan(
        text: text,
        style: styleOf(null),
        semanticsLabel: text == data ? null : data,
        children: children.isEmpty ? null : children,
      ),
      links: links,
      semanticLabel: semanticLabel,
      locale: locale,
      direction: directionOf(words),
      align: sideOf(textAlign ?? alignOf(context), layout),
      maxLines: maxLines,
      scaler: isTitle ? titleScalerOf(context) : null,
    );
    // A copy does not have the marks.
    final hasMark = text != data || spans.any((span) => signedData(span.text) != span.text);
    return hasMark ? PlainCopy(child: linked) : linked;
  }
}

bool _isTitle(MonoTextSize size) => switch (size) {
  MonoTextSize.display || MonoTextSize.title1 || MonoTextSize.title2 || MonoTextSize.title3 => true,
  _ => false,
};

/// The title of a page or of a section. A screen reader can go from heading to heading.
class MonoHeading extends StatelessWidget {
  /// Makes a heading.
  const MonoHeading(
    this.data, {
    super.key,
    required this.level,
    this.size,
    this.textAlign,
    this.maxLines,
    this.locale,
    this.focusNode,
  }) : assert(level >= 1 && level <= 6, 'A heading has a level from 1 to 6');

  /// The title. Use sentence case.
  final String data;

  /// The place in the structure of the page: 1 for the title of the screen, and 2 for a section. It does not change the
  /// look.
  final int level;

  /// The style of the type scale. The default is title 1 for the level 1, and title 3 for the other levels.
  final MonoTextSize? size;

  /// The place in the line.
  final TextAlign? textAlign;

  /// The maximum number of lines.
  final int? maxLines;

  /// The language of the title, when it is not the language of the page.
  final Locale? locale;

  /// Gives the focus to the heading after a change of the screen: call `requestFocus` on it. The heading is not a Tab stop,
  /// and it shows no focus ring.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final text = Semantics(
      container: true,
      header: true,
      headingLevel: level,
      child: HeadingName(
        data,
        child: MonoText(
          data,
          size: size ?? (level == 1 ? MonoTextSize.title1 : MonoTextSize.title3),
          textAlign: textAlign,
          maxLines: maxLines,
          locale: locale,
        ),
      ),
    );
    final focusNode = this.focusNode;
    return focusNode == null ? text : Focus(focusNode: focusNode, skipTraversal: true, child: text);
  }
}

/// The color of a [MonoTextLink].
enum MonoTextLinkColor {
  /// The accent text color.
  accent,

  /// The secondary text color, for a link in a bar, for example Help.
  secondary,
}

/// A link alone on its line. It goes to a different place. For an action on the same screen, use a `MonoButton`.
///
/// For a link in a sentence, use [MonoSpan.link].
class MonoTextLink extends StatelessWidget {
  /// Makes a link. A null [onPressed] disables it.
  const MonoTextLink(
    this.data, {
    super.key,
    required this.onPressed,
    this.color = MonoTextLinkColor.accent,
    this.size = MonoTextSize.body,
    this.disabledReason,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.locale,
  });

  /// The words, which tell the place that opens.
  final String data;

  /// Opens the place. The moment press comes first.
  final VoidCallback? onPressed;

  /// The color.
  final MonoTextLinkColor color;

  /// The style of the type scale.
  final MonoTextSize size;

  /// The cause of the disabled state, for a screen reader.
  final String? disabledReason;

  /// The focus of the link.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// A different name for a screen reader.
  final String? semanticLabel;

  /// The language of the words, when it is not the language of the page, for example in a list of languages.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(
      context,
      size,
      color: switch (color) {
        MonoTextLinkColor.accent => mono.color.accentText,
        MonoTextLinkColor.secondary => mono.color.fg2,
      },
      locale: locale,
    );
    return Pressable(
      source: 'text',
      role: PressRole.link,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      label: semanticLabel ?? data,
      hint: onPressed == null ? joinSpoken(context, [disabledReason]) : null,
      targetAlignment: AlignmentDirectional.centerStart,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: mono.radius.xs,
        child: SmoothOpacity(
          opacity: linkOpacity(mono, state),
          child: DirectedText(
            data,
            align: alignOf(context),
            locale: locale,
            style: state.hovered ? linkStyle(mono, style, color: style.color) : style,
          ),
        ),
      ),
    );
  }
}
