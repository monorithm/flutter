import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// Makes a control smaller while the pointer is down on it. With reduced motion, the size does not change.
class PressScale extends StatelessWidget {
  /// Scales [child] while [pressed] is true.
  const PressScale({super.key, required this.pressed, this.scale, required this.child});

  /// The pressed state of the control.
  final bool pressed;

  /// The scale. The default is `scale.press`. An icon button uses `scale.pressIcon`.
  final double? scale;

  /// The look of the control.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Smooth<double>(
      value: pressed && !reducedMotionOf(context) ? scale ?? mono.scale.press : 1,
      lerp: (a, b, t) => a! + (b! - a) * t,
      duration: mono.duration.press,
      builder: (context, value, child) => Transform.scale(scale: value, child: child),
      child: child,
    );
  }
}
