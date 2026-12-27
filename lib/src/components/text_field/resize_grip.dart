import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';

/// A grip at the end of the bottom edge of a box. A mouse makes the box higher with it.
class ResizeGrip extends StatefulWidget {
  /// Puts the grip on [child].
  const ResizeGrip({super.key, required this.onResize, required this.child});

  /// Gets the new height.
  final ValueChanged<double> onResize;

  /// The box.
  final Widget child;

  @override
  State<ResizeGrip> createState() => _ResizeGripState();
}

class _ResizeGripState extends State<ResizeGrip> {
  double _height = 0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      PositionedDirectional(
        end: 0,
        bottom: 0,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeUpDown,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragStart: (_) => _height = context.size!.height,
            onVerticalDragUpdate: (details) => widget.onResize(_height += details.delta.dy),
            child: CustomPaint(
              size: Size.square(context.mono.space.x4),
              painter: _GripPainter(context.mono.color.fgMuted, Directionality.of(context)),
            ),
          ),
        ),
      ),
    ],
  );
}

class _GripPainter extends CustomPainter {
  const _GripPainter(this.color, this.direction);

  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final edge = size.width - 4;
    canvas
      ..drawLine(Offset(4, edge), Offset(edge, 4), paint)
      ..drawLine(Offset(8, edge), Offset(edge, 8), paint);
  }

  @override
  bool shouldRepaint(_GripPainter old) => old.color != color || old.direction != direction;
}
