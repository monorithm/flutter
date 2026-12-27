import 'package:flutter/widgets.dart';

import '../icons/icons.g.dart';
import '../icons/mono_icon.dart';
import '../theme/mono_theme.dart';
import 'motion.dart';

/// The state of a step in a sequence.
enum MarkState {
  /// The step is complete.
  done,

  /// The step that the user is at.
  current,

  /// A step that comes later.
  upcoming,
}

/// The round mark of a step: a check on the accent fill, a ring of 2 px, or a ring of 1 px. It has no semantics.
class StateMark extends StatelessWidget {
  /// Shows [state].
  const StateMark({super.key, required this.state, required this.size, this.iconSize, this.child});

  /// The state.
  final MarkState state;

  /// The size of the mark.
  final double size;

  /// The size of the check.
  final double? iconSize;

  /// The content of a step that is not complete, for example its number.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final isDone = state == MarkState.done;
    return ExcludeSemantics(
      child: SmoothBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDone ? mono.color.accent : mono.color.accent.withValues(alpha: 0),
          border: Border.all(
            color: state == MarkState.upcoming ? mono.color.lineStrong : mono.color.accent,
            width: state == MarkState.current ? 2 : 1,
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: isDone
                ? MonoIcon(MonoIcons.check, size: iconSize ?? size * 0.55, color: mono.color.accentFg)
                : child,
          ),
        ),
      ),
    );
  }
}
