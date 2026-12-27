import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lets no pointer through when it is not open. As a difference to [IgnorePointer], a screen reader can still press the controls.
class PointerGate extends SingleChildRenderObjectWidget {
  /// Opens or closes [child] for the pointers.
  const PointerGate({super.key, required this.isOpen, super.child});

  /// True: the pointers operate the child.
  final bool isOpen;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPointerGate(isOpen: isOpen);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) =>
      (renderObject as _RenderPointerGate).isOpen = isOpen;
}

class _RenderPointerGate extends RenderProxyBox {
  _RenderPointerGate({required this.isOpen});

  bool isOpen;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      isOpen && super.hitTest(result, position: position);
}
