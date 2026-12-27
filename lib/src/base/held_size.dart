import 'package:flutter/widgets.dart';

/// A box as large as the largest of its contents. Thus a control keeps its width when its label changes, for example to a
/// loading label or to a stronger weight.
class HeldSize extends StatelessWidget {
  /// Shows [child] in a box that has space for each widget of [others].
  const HeldSize({super.key, required this.others, this.alignment = Alignment.center, required this.child});

  /// The other contents. They do not show, their animations stop, and a screen reader does not read them.
  final List<Widget> others;

  /// The place of [child] in the box.
  final AlignmentGeometry alignment;

  /// The content that shows.
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: alignment,
    children: [
      for (final other in others)
        Visibility.maintain(
          visible: false,
          child: TickerMode(
            enabled: false,
            child: ExcludeSemantics(
              child: ExcludeFocus(child: IgnorePointer(child: other)),
            ),
          ),
        ),
      child,
    ],
  );
}
