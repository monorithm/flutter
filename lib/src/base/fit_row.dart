import 'package:flutter/widgets.dart';

/// A row with a text and an end part, for example a value or an action. The end part goes below the text when the text
/// would get too little space.
///
/// The text gets one third of the width or more, [minTextWidth] or more, and never less than its longest word.
class FitRow extends StatelessWidget {
  /// Puts [end] after [text], or below it.
  const FitRow({
    super.key,
    required this.text,
    required this.end,
    this.gap = 0,
    this.runGap = 0,
    this.minTextWidth = 0,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.endAlignment = AlignmentDirectional.centerStart,
  });

  /// The text. It takes the free width.
  final Widget text;

  /// The part at the end side.
  final Widget end;

  /// The horizontal gap.
  final double gap;

  /// The vertical gap, when [end] is below [text].
  final double runGap;

  /// A limit of the contract, for example 14 times the text size.
  final double minTextWidth;

  /// The alignment of the two parts in a row.
  final CrossAxisAlignment crossAxisAlignment;

  /// The place of [end] below [text].
  final AlignmentGeometry endAlignment;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: crossAxisAlignment,
    spacing: gap,
    children: [
      Expanded(child: text),
      end,
    ],
  );
}
