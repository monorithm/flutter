import 'package:flutter/widgets.dart';

import '../l10n/direction.dart';
import '../l10n/true_minus.dart';
import 'plain_copy.dart';

/// A text of the user or of the app in the direction of its first strong letter, thus the ellipsis is at the correct end.
/// The text starts at the start side of the layout.
///
/// The minus sign of a number stays on the line of the number, see [signedText].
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
    return signedText(
      data,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      direction: directionOf(data),
      align: sideOf(align ?? TextAlign.start, layout),
      textScaler: textScaler,
      locale: locale,
      semanticLabel: semanticLabel,
    );
  }
}

/// [data] with the mark that keeps a minus sign and its number on one line. Give [data] as the label of the span.
///
/// A text that has the mark is from a component that gives its own label. It stays.
String signedData(String data) => data.contains('\u2060') ? data : keptTogether(data);

/// A [Text] in which a line does not end between the minus sign and its number. If not, the next line starts with a positive
/// amount, and the user reads a payment in place of a refund.
///
/// The mark that keeps the two together is only in the drawing. A screen reader, a copy, and `find.text` of a test get [data].
Widget signedText(
  String data, {
  TextStyle? style,
  int? maxLines,
  TextOverflow? overflow,
  TextDirection? direction,
  TextAlign? align,
  TextScaler? textScaler,
  Locale? locale,
  String? semanticLabel,
}) {
  final kept = signedData(data);
  if (kept == data) {
    return Text(
      data,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textDirection: direction,
      textAlign: align,
      textScaler: textScaler,
      locale: locale,
      semanticsLabel: semanticLabel,
    );
  }
  return PlainCopy(
    child: Text.rich(
      TextSpan(text: kept, semanticsLabel: data),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textDirection: direction,
      textAlign: align,
      textScaler: textScaler,
      locale: locale,
      semanticsLabel: semanticLabel,
    ),
  );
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
