import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// A height that opens and closes. With reduced motion, the height changes at once and the content fades.
///
/// The closed content is not in the tree, unless [keepsContent] is true. Then it has no focus and no semantics.
class Reveal extends StatefulWidget {
  /// Shows [child] while [open] is true.
  const Reveal({super.key, required this.open, this.keepsContent = false, required this.child});

  /// The state.
  final bool open;

  /// True keeps the state of the content while it is closed.
  final bool keepsContent;

  /// The content.
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener((_) => setState(() {}));
  final GlobalKey _content = GlobalKey();

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    final mono = context.mono;
    final height = (_content.currentContext?.findRenderObject() as RenderBox?)?.size.height ?? 0;
    final time = reducedMotionOf(context)
        ? (widget.open ? mono.timing.reducedIn : mono.timing.reducedOut)
        : travelTime(mono, height);
    _controller
      ..duration = time
      ..reverseDuration = time;
    widget.open ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final closed = _controller.isDismissed;
    if (closed && !widget.keepsContent) return const SizedBox.shrink();
    final motion = CurvedAnimation(parent: _controller, curve: context.mono.easing.easeInOut);
    final content = KeyedSubtree(key: _content, child: widget.child);
    return ExcludeFocus(
      excluding: !widget.open,
      child: ExcludeSemantics(
        excluding: !widget.open,
        child: reducedMotionOf(context)
            ? Offstage(
                offstage: closed,
                child: FadeTransition(opacity: _controller, child: content),
              )
            : ClipRect(
                child: AnimatedBuilder(
                  animation: motion,
                  builder: (context, child) =>
                      Align(alignment: AlignmentDirectional.topStart, heightFactor: motion.value, child: child),
                  child: content,
                ),
              ),
      ),
    );
  }
}
