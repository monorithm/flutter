import 'package:flutter/widgets.dart';

/// A part of a page with its own text direction, for example a calendar from right to left in a page from left to right.
///
/// A screen reader also reads the controls of the part in this direction. With only a [Directionality], it uses the direction of
/// the page, and it reads the last control of a line first.
class DirectedPart extends StatelessWidget {
  /// Shows [child] in [textDirection].
  const DirectedPart({super.key, required this.textDirection, required this.child});

  /// The direction of the part.
  final TextDirection textDirection;

  /// The part.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasOwn = textDirection != Directionality.maybeOf(context);
    return Semantics(
      container: hasOwn,
      explicitChildNodes: hasOwn,
      textDirection: hasOwn ? textDirection : null,
      child: Directionality(textDirection: textDirection, child: child),
    );
  }
}
