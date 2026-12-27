import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import 'focus_ring.dart';
import 'motion.dart';

/// The box of a checkbox with a check, a dash, or nothing. It has no semantics and no press.
///
/// The mark grows from the center with a spring, and it goes out the same way. With reduced motion, it shows at once.
class CheckMark extends StatefulWidget {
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
  State<CheckMark> createState() => _CheckMarkState();
}

class _CheckMarkState extends State<CheckMark> {
  // The mark that goes out stays a dash or a check until it is gone.
  late bool _isDash = widget.value == null;

  @override
  void didUpdateWidget(CheckMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != false) _isDash = widget.value == null;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CheckboxGeometry(mono);
    final CheckMark(:value, :invalid, :enabled, :ring) = widget;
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
              builder: (context, scale, child) => Transform.scale(scale: math.max(0, scale), child: child),
              child: Padding(
                padding: EdgeInsets.all(geometry.boxBorder),
                child: CustomPaint(painter: _MarkPainter(_isDash, mono.color.accentFg, geometry.markStroke)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.isDash, this.color, this.stroke);

  final bool isDash;
  final Color color;
  final double stroke;

  // The points of the mark in the box, as a part of its side.
  static const List<Offset> _dash = [Offset(0.28125, 0.5), Offset(0.71875, 0.5)];
  static const List<Offset> _check = [Offset(0.25, 0.53125), Offset(0.421875, 0.6875), Offset(0.75, 0.328125)];

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()..addPolygon([for (final point in isDash ? _dash : _check) point.scale(size.width, size.height)], false),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.isDash != isDash || oldDelegate.color != color || oldDelegate.stroke != stroke;
}
