import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';

/// The number of bars in a wide waveform. A small one shows each second, fourth, or eighth bar.
const int waveBars = 72;

/// The height of each bar, from 0 to 1. A bar has the largest peak of its part of the item.
List<double> barsOf(List<double> peaks) {
  final length = peaks.length;
  if (length == 0) return const [];
  return [
    for (var bar = 0; bar < waveBars; bar++)
      _largest(peaks, bar * length ~/ waveBars, math.max(bar * length ~/ waveBars + 1, (bar + 1) * length ~/ waveBars)),
  ];
}

double _largest(List<double> peaks, int from, int to) {
  var top = 0.0;
  for (var at = from; at < to; at++) {
    final peak = peaks[at];
    if (peak > top && peak < double.infinity) top = peak;
  }
  return math.min(top, 1);
}

/// The look of the waveform: the played part in the strong color, and the remaining part in the faint color. With no bars, it
/// is one line. It starts at the left in each language.
class AudioWaveform extends StatelessWidget {
  /// Shows [bars], or a line for an empty list.
  const AudioWaveform({super.key, required this.bars, required this.place, this.isQuiet = false});

  /// The heights from [barsOf].
  final List<double> bars;

  /// The played part, from 0 to 1.
  final double place;

  /// True: a line that is at its start has the quiet color.
  final bool isQuiet;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, AudioPlayerGeometry(mono).waveformHeight),
        painter: _WavePainter(
          geometry: AudioPlayerGeometry(mono),
          bars: bars,
          place: place,
          played: color.fgStrong,
          remaining: isQuiet && bars.isEmpty && place == 0 ? color.selected : color.fgFaint,
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.geometry,
    required this.bars,
    required this.place,
    required this.played,
    required this.remaining,
  });

  final AudioPlayerGeometry geometry;
  final List<double> bars;
  final double place;
  final Color played;
  final Color remaining;

  @override
  void paint(Canvas canvas, Size size) {
    final played = Paint()..color = this.played;
    final remaining = Paint()..color = this.remaining;
    if (bars.isEmpty) {
      final line = Rect.fromLTWH(
        0,
        (size.height - geometry.waveformLineHeight) / 2,
        size.width,
        geometry.waveformLineHeight,
      );
      canvas
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(line, Radius.circular(line.height / 2)))
        ..drawRect(line, remaining)
        ..drawRect(Rect.fromLTWH(line.left, line.top, line.width * place, line.height), played)
        ..restore();
      return;
    }
    final step = size.width >= geometry.waveformWideFromWidth
        ? 1
        : size.width >= geometry.waveformCompactBelowWidth
        ? 2
        : size.width >= geometry.waveformSmallBelowWidth
        ? 4
        : 8;
    final count = bars.length ~/ step;
    final gap = geometry.waveformBarGap;
    final width = math.max(geometry.waveformBarMinWidth, (size.width - (count - 1) * gap) / count);
    for (var at = 0; at < count; at++) {
      final bar = at * step;
      final height = math.max(geometry.waveformBarMinHeight, bars[bar] * size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at * (width + gap), (size.height - height) / 2, width, height),
          Radius.circular(width / 2),
        ),
        (bar + 0.5) / bars.length <= place ? played : remaining,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      !identical(oldDelegate.bars, bars) ||
      oldDelegate.place != place ||
      oldDelegate.played != played ||
      oldDelegate.remaining != remaining ||
      oldDelegate.geometry.tokens != geometry.tokens;
}
