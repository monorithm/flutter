import 'package:flutter/widgets.dart';

import 'focus_ring.dart';
import 'last_input.dart';

/// A text that gets the focus only from the code, for example when the control before it goes away. It is not a Tab stop, and
/// its focus ring shows only after a key.
class FocusSpot extends StatefulWidget {
  /// Makes the text a place for the focus.
  const FocusSpot({super.key, required this.focusNode, required this.radius, required this.label, required this.child});

  /// The node. It must have `skipTraversal: true`.
  final FocusNode focusNode;

  /// The corner radius of the ring.
  final double radius;

  /// The text for a screen reader.
  final String? label;

  /// The look. A screen reader does not read it.
  final Widget child;

  @override
  State<FocusSpot> createState() => _FocusSpotState();
}

class _FocusSpotState extends State<FocusSpot> with FocusRingState {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: widget.label,
    child: Focus(
      focusNode: widget.focusNode,
      onFocusChange: focusChanged,
      child: ExcludeSemantics(
        child: FocusRing(show: showsRing, radius: widget.radius, child: widget.child),
      ),
    ),
  );
}
