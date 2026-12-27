import 'package:flutter/widgets.dart';

import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';

/// Cards in columns, with a gap of 16 px. The cards of a row have the same height.
///
/// From a text size of 160 %, the cards are in one column, and their sequence does not change.
class MonoCardGrid extends StatelessWidget {
  /// Puts [children] in [columns].
  const MonoCardGrid({super.key, this.columns = 2, required this.children})
    : assert(columns > 0, 'A grid has one column or more');

  /// The number of columns. Select it from the width of the window.
  final int columns;

  /// The cards.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final gap = context.mono.space.x4;
    final columns = isLargeText(context) ? 1 : this.columns;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        for (var first = 0; first < children.length; first += columns)
          if (columns == 1)
            children[first]
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (var index = first; index < first + columns; index++)
                    Expanded(child: index < children.length ? children[index] : const SizedBox.shrink()),
                ],
              ),
            ),
      ],
    );
  }
}
