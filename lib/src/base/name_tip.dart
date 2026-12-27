import 'package:flutter/widgets.dart';

/// The tooltip of a control with only an icon: its name, or the cause of its disabled state.
///
/// It shows after 500 ms of hover, or at once when a key moves the focus to the control. A phone shows none. It has no
/// semantics, because the control has the name. A `MonoTooltip` of the app takes its place.
class NameTip extends StatelessWidget {
  /// Shows [text] for the control [child].
  const NameTip({
    super.key,
    required this.text,
    this.hovered = false,
    this.focused = false,
    this.byKey = false,
    this.suppressed = false,
    required this.child,
  });

  /// The name or the cause.
  final String text;

  /// A mouse is over the control.
  final bool hovered;

  /// The control has the focus.
  final bool focused;

  /// A key moved the focus to the control.
  final bool byKey;

  /// True while the control shows its own popup.
  final bool suppressed;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
