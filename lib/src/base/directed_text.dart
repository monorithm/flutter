import 'package:flutter/widgets.dart';

import '../l10n/direction.dart';

/// A text of the user or of the app in the direction of its first strong letter, thus the ellipsis is at the correct end.
/// The text starts at the start side of the layout.
class DirectedText extends StatelessWidget {
  /// Shows [data].
  const DirectedText(
    this.data, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.align,
    this.textScaler,
    this.locale,
    this.semanticLabel,
  });

  /// The text.
  final String data;

  /// The style, from `textStyleOf`.
  final TextStyle? style;

  /// The maximum number of lines. Null shows the full text.
  final int? maxLines;

  /// The end of a text that is too long. Use an ellipsis only where a contract names it.
  final TextOverflow? overflow;

  /// The place in the layout, not in the direction of the text. Null gives the start: a text in a component does not take the
  /// alignment of the app around it, for example of a dialog with its content in the center.
  final TextAlign? align;

  /// A limit of the text size, for example `barScalerOf`.
  final TextScaler? textScaler;

  /// The language of the text, when it is not the language of the page.
  final Locale? locale;

  /// A different text for a screen reader.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final layout = Directionality.of(context);
    return Text(
      data,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textDirection: directionOf(data),
      textAlign: sideOf(align ?? TextAlign.start, layout),
      textScaler: textScaler,
      locale: locale,
      semanticsLabel: semanticLabel,
    );
  }
}

/// The place of a text of the app that has none: the one of the `DefaultTextStyle`, for example at the end of a column of
/// values, or the start.
TextAlign alignOf(BuildContext context) => DefaultTextStyle.of(context).textAlign ?? TextAlign.start;

/// The side of [align] in a [layout], for a text that has a different direction than the layout.
TextAlign sideOf(TextAlign align, TextDirection layout) {
  final isLtr = layout == TextDirection.ltr;
  return switch (align) {
    TextAlign.start => isLtr ? TextAlign.left : TextAlign.right, // ignore-rule: the owner
    TextAlign.end => isLtr ? TextAlign.right : TextAlign.left, // ignore-rule: the owner
    _ => align,
  };
}
