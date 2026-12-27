import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import 'motion.dart';

/// The bar of a value from 0 to 1, for a progress and a meter. The fill grows from the start side with `spring.control`.
///
/// It has no semantics: the component tells its name and its value.
class ValueTrack extends StatelessWidget {
  /// Fills [value] of the track.
  const ValueTrack({super.key, required this.value, this.fill, this.track, this.height});

  /// The part that is full, from 0 to 1.
  final double value;

  /// The color of the fill. The default is `color.accent`.
  final Color? fill;

  /// The color of the track. The default is `color.selected`.
  final Color? track;

  /// The height. The default is 6 px.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final high = height ?? ProgressGeometry(mono).trackHeight;
    return ExcludeSemantics(
      child: SizedBox(
        height: high,
        width: double.infinity,
        child: SpringValue(
          value: value.clamp(0, 1),
          spring: mono.spring.control,
          builder: (context, value, _) => CustomPaint(
            painter: _TrackPainter(
              value.clamp(0, 1),
              fill ?? mono.color.accent,
              track ?? mono.color.selected,
              Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.value, this.fill, this.track, this.direction);

  final double value;
  final Color fill;
  final Color track;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    canvas
      ..save()
      ..clipRRect(shape)
      ..drawRect(Offset.zero & size, Paint()..color = track);
    final width = size.width * value;
    final left = direction == TextDirection.ltr ? 0.0 : size.width - width;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, 0, width, size.height), Radius.circular(size.height / 2)),
        Paint()..color = fill,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.fill != fill ||
      oldDelegate.track != track ||
      oldDelegate.direction != direction;
}
