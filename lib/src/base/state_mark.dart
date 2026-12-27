import 'package:flutter/widgets.dart';

import '../icons/icons.g.dart';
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
  const StateMark({super.key, required this.state, required this.size, this.iconSize, this.ground, this.child});

  /// The key of the check, for a test.
  @visibleForTesting
  static const Key checkKey = Key('state mark check');

  /// The state.
  final MarkState state;

  /// The size of the mark.
  final double size;

  /// The size of the check.
  final double? iconSize;

  /// The fill of a step that is not complete. Null shows the part below the mark.
  final Color? ground;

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
          color: isDone ? mono.color.accent : ground ?? mono.color.accent.withValues(alpha: 0),
          border: Border.all(
            color: state == MarkState.upcoming ? mono.color.lineStrong : mono.color.accent,
            width: state == MarkState.current ? 2 : 1,
          ),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: isDone
                ? CustomPaint(
                    key: checkKey,
                    size: Size.square(iconSize ?? size * 0.55),
                    painter: _CheckPainter(mono.color.accentFg),
                  )
                : child,
          ),
        ),
      ),
    );
  }
}

/// The check of the icon set with a thicker line, because it is small.
class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.color);

  final Color color;

  static const double _stroke = 3;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.width / MonoIconGrid.size, size.height / MonoIconGrid.size)
    ..drawPath(
      MonoIcons.check.toPath(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) => oldDelegate.color != color;
}
