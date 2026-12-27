import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import 'focus_ring.dart';
import 'motion.dart';

/// The box of a checkbox with a check, a dash, or nothing. It has no semantics and no press.
class CheckMark extends StatelessWidget {
  /// Shows [value]: true for a check, false for nothing, null for a dash.
  const CheckMark({super.key, required this.value, this.invalid = false, this.enabled = true, this.ring = false});

  /// The state.
  final bool? value;

  /// True shows the border of an error.
  final bool invalid;

  /// False shows the disabled opacity.
  final bool enabled;

  /// True shows the focus ring.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CheckboxGeometry(mono);
    final isOn = value != false;
    final corners = BorderRadius.circular(geometry.boxRadius);
    return FocusRing(
      show: ring,
      corners: corners,
      child: Opacity(
        opacity: enabled ? 1 : mono.opacity.disabled,
        child: SmoothBox(
          decoration: BoxDecoration(
            color: isOn ? mono.color.accent : mono.color.surface,
            borderRadius: corners,
            border: Border.all(
              color: invalid && enabled
                  ? mono.color.danger
                  : isOn
                  ? mono.color.accent
                  : mono.color.fieldLine,
              width: geometry.boxBorder,
            ),
          ),
          child: SizedBox.square(
            dimension: geometry.boxSize,
            child: SpringValue(
              value: isOn ? 1 : 0,
              spring: mono.spring.control,
              builder: (context, shown, _) => CustomPaint(
                painter: _MarkPainter(shown.clamp(0, 1), value == null, mono.color.accentFg, geometry.markStroke),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.shown, this.isDash, this.color, this.stroke);

  final double shown;
  final bool isDash;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown <= 0) return;
    final unit = size.width;
    final path = Path();
    if (isDash) {
      path
        ..moveTo(unit * 0.28, unit * 0.5)
        ..lineTo(unit * 0.72, unit * 0.5);
    } else {
      path
        ..moveTo(unit * 0.26, unit * 0.52)
        ..lineTo(unit * 0.43, unit * 0.69)
        ..lineTo(unit * 0.75, unit * 0.34);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * shown), paint);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.shown != shown ||
      oldDelegate.isDash != isDash ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}
