import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';

/// The look of the timeline on a picture: the played part, the loaded part, the remaining part, and the knob. It starts at the
/// left in each language.
class VideoTimeline extends StatelessWidget {
  /// Shows [played] and [loaded] as parts of the length, from 0 to 1.
  const VideoTimeline({super.key, required this.played, required this.loaded, required this.ring});

  /// The played part.
  final double played;

  /// The loaded part.
  final double loaded;

  /// True shows the focus ring.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = VideoPlayerGeometry(mono);
    return FocusRing(
      show: ring,
      radius: mono.radius.sm,
      form: FocusRingForm.media,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, geometry.timelineHeight),
          painter: _TimelinePainter(
            played: played,
            loaded: loaded,
            colors: (track: color.mediaTrack, loaded: color.mediaBuffered, played: color.mediaFg),
            height: geometry.timelineTrack,
            knob: geometry.timelineKnob,
          ),
        ),
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.played,
    required this.loaded,
    required this.colors,
    required this.height,
    required this.knob,
  });

  final double played;
  final double loaded;
  final ({Color track, Color loaded, Color played}) colors;
  final double height;
  final double knob;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Rect.fromLTWH(0, (size.height - height) / 2, size.width, height);
    Rect part(double part) => Rect.fromLTWH(0, line.top, size.width * part, height);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(line, Radius.circular(height / 2)))
      ..drawRect(line, Paint()..color = colors.track)
      ..drawRect(part(loaded), Paint()..color = colors.loaded)
      ..drawRect(part(played), Paint()..color = colors.played)
      ..restore()
      ..drawCircle(Offset(size.width * played, size.height / 2), knob / 2, Paint()..color = colors.played);
  }

  @override
  bool shouldRepaint(_TimelinePainter oldDelegate) =>
      oldDelegate.played != played ||
      oldDelegate.loaded != loaded ||
      oldDelegate.colors != colors ||
      oldDelegate.height != height ||
      oldDelegate.knob != knob;
}
