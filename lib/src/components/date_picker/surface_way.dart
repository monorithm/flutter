import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The way of Tab in a surface next to a field: through its controls, and then out of it.
class SurfaceWay extends StatefulWidget {
  /// Puts the way around [child]. With no [onLeave], Tab stays in the surface, for example in a sheet.
  const SurfaceWay({super.key, required this.onLeave, required this.child});

  /// Called for Tab at the last control, and for Shift and Tab at the first one.
  final void Function({required bool forward})? onLeave;

  /// The content.
  final Widget child;

  @override
  State<SurfaceWay> createState() => _SurfaceWayState();
}

class _SurfaceWayState extends State<SurfaceWay> {
  final FocusNode _node = FocusNode(debugLabel: 'surface', skipTraversal: true, canRequestFocus: false);

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (widget.onLeave == null || event.logicalKey != LogicalKeyboardKey.tab || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus;
    // A surface that opened from this one has its own way.
    if (focused == null || focused.nearestScope != node.nearestScope) return KeyEventResult.ignored;
    final forward = !HardwareKeyboard.instance.isShiftPressed;
    final policy = FocusTraversalGroup.of(context);
    final end = forward
        ? policy.findLastFocus(node, ignoreCurrentFocus: true)
        : policy.findFirstFocus(node, ignoreCurrentFocus: true);
    if (focused != end) return KeyEventResult.ignored;
    widget.onLeave!(forward: forward);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, includeSemantics: false, onKeyEvent: _onKey, child: widget.child);
}
