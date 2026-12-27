import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// Fades from the old content to the new content when [id] changes. Nothing slides. The fade also plays with reduced motion.
class CrossFade extends StatefulWidget {
  /// Shows [child], which [id] identifies.
  const CrossFade({
    super.key,
    required this.id,
    this.duration,
    this.alignment = Alignment.center,
    this.fromScale = 1,
    required this.child,
  });

  /// The identity of the content. A change starts the fade.
  final Object? id;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The place of the two contents.
  final AlignmentGeometry alignment;

  /// The scale of the new content at the start of the fade. With reduced motion, it is always 1.
  final double fromScale;

  /// The content.
  final Widget child;

  @override
  State<CrossFade> createState() => _CrossFadeState();
}

class _CrossFadeState extends State<CrossFade> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, value: 1, animationBehavior: AnimationBehavior.preserve)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && _old != null) setState(() => _old = null);
        });
  Widget? _old;
  Object? _oldId;

  @override
  void didUpdateWidget(CrossFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    _old = oldWidget.child;
    _oldId = oldWidget.id;
    _controller
      ..duration = widget.duration ?? context.mono.duration.fast
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _controller, curve: context.mono.easing.standard);
    final start = reducedMotionOf(context) ? 1.0 : widget.fromScale;
    return Stack(
      alignment: widget.alignment,
      children: [
        if (_old case final old?)
          Positioned.fill(
            key: ValueKey(('old', _oldId)),
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: ExcludeFocus(
                  child: Align(
                    alignment: widget.alignment,
                    child: FadeTransition(opacity: ReverseAnimation(fade), child: old),
                  ),
                ),
              ),
            ),
          ),
        KeyedSubtree(
          key: ValueKey(('new', widget.id)),
          child: FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: Tween(begin: start, end: 1.0).animate(fade),
              child: widget.child,
            ),
          ),
        ),
      ],
    );
  }
}

/// The icon of a control that has more than one state, for example Play and Pause. The old icon fades out. The new icon
/// fades in and grows from 0.8. With reduced motion, the icons only fade.
class IconSwap extends StatelessWidget {
  /// Shows [icon] for the state [id].
  const IconSwap({super.key, required this.id, this.pop = false, required this.icon});

  /// The state.
  final Object? id;

  /// True only for the filled icon of Save, which grows from 0 with a spring.
  final bool pop;

  /// The icon of the state.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return CrossFade(
      id: id,
      duration: reducedMotionOf(context) ? mono.duration.press : mono.duration.fast,
      fromScale: pop ? 0 : mono.scale.iconIn,
      child: icon,
    );
  }
}
