import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';

/// The place and the color of a focus ring.
enum FocusRingForm {
  /// Around the control, with a gap.
  outside,

  /// On the inner side of the edge, for example for a row that fills its list.
  inside,

  /// White with a dark gap, for a control on a photo or on a video.
  media,
}

/// The focus ring of the design. It takes no space. A clip around the control cuts it: use [FocusRingForm.inside] there.
class FocusRing extends StatelessWidget {
  /// Shows a ring around [child] while [show] is true.
  const FocusRing({
    super.key,
    required this.show,
    this.radius = 0,
    this.corners,
    this.form = FocusRingForm.outside,
    required this.child,
  });

  /// True while the control has the focus and the last input is a key (see `FocusRingState`).
  final bool show;

  /// The radius of the control, not of the ring.
  final double radius;

  /// Different corners of the control. It replaces [radius].
  final BorderRadius? corners;

  /// The place of the ring.
  final FocusRingForm form;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return CustomPaint(
      foregroundPainter: show
          ? _RingPainter(
              color: form == FocusRingForm.media ? const Color(0xffffffff) : mono.color.ring,
              gap: form == FocusRingForm.media ? const Color(0xff000000) : null,
              width: mono.focus.ringWidth,
              offset: form == FocusRingForm.inside ? -mono.focus.ringWidth : mono.focus.ringOffset,
              corners: corners ?? BorderRadius.circular(radius),
            )
          : null,
      child: child,
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.color,
    required this.gap,
    required this.width,
    required this.offset,
    required this.corners,
  });

  final Color color;
  final Color? gap;
  final double width;
  final double offset;
  final BorderRadius corners;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = corners.toRRect(Offset.zero & size);
    final inner = edge.inflate(offset);
    if (gap case final gap?) canvas.drawDRRect(inner, edge, Paint()..color = gap);
    canvas.drawDRRect(inner.inflate(width), inner, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.gap != gap ||
      oldDelegate.width != width ||
      oldDelegate.offset != offset ||
      oldDelegate.corners != corners;
}
