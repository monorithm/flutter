import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';

/// The level of a sample tone at a time, from 0 to 1.
double _level(double seconds, int seed) =>
    math.min(1, (math.sin(seconds * 2.1 + seed) * 0.6 + math.sin(seconds * 0.7 + seed * 2) * 0.4).abs());

/// The peaks of a sample, as the media processing gives them.
List<double> samplePeaks(int seconds, int seed) => [
  for (var at = 0; at < 72; at++) _level((at + 0.5) / 72 * seconds, seed),
];

/// What a sample does.
enum SampleKind {
  /// It plays, with no sound.
  good,

  /// It never gets data.
  slow,

  /// It cannot play.
  broken,
}

/// An item that only counts its time. Thus the gallery needs no media library and no network.
mixin _Clock on MonoPlayback {
  SampleKind get kind;
  Duration get length;

  static const Duration _tick = Duration(milliseconds: 100);
  Timer? _timer;
  double _speed = 1;

  void begin() => state = switch (kind) {
    SampleKind.good => MonoPlaybackState(duration: length, loaded: length * 0.6),
    SampleKind.slow => const MonoPlaybackState(isWaiting: true),
    SampleKind.broken => const MonoPlaybackState(isFailed: true),
  };

  @override
  Future<void> load() async {
    state = const MonoPlaybackState(isWaiting: true);
    await Future<void>.delayed(const Duration(seconds: 1));
    begin();
  }

  @override
  void play() {
    state = state.copyWith(isPlaying: true, isEnded: false);
    _timer ??= Timer.periodic(_tick, (_) => _move());
  }

  void _move() {
    if (kind != SampleKind.good) return;
    final to = state.position + _tick * _speed;
    if (to < length) {
      state = state.copyWith(position: to, caption: captionAt(to));
    } else {
      pause();
      state = state.copyWith(position: length, isEnded: true);
    }
  }

  String captionAt(Duration time) => '';

  @override
  void pause() {
    _timer?.cancel();
    _timer = null;
    state = state.copyWith(isPlaying: false);
  }

  @override
  Future<void> seek(Duration position) async =>
      state = state.copyWith(position: position, isEnded: false, caption: captionAt(position));

  @override
  void setSpeed(double speed) => _speed = speed;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// A sample of a voice note.
class SampleSound extends MonoPlayback with _Clock {
  /// Makes a sample of [seconds].
  SampleSound(int seconds, {this.kind = SampleKind.good}) : length = Duration(seconds: seconds) {
    begin();
  }

  @override
  final SampleKind kind;

  @override
  final Duration length;
}

/// A sample of a video: a hill, a sky, and a sun that moves.
class SampleVideo extends MonoVideoPlayback with _Clock {
  /// Makes a sample of [seconds]. The texts of [captions] each have an equal part of the time.
  SampleVideo(
    int seconds, {
    this.kind = SampleKind.good,
    this.hue = 220,
    this.aspectRatio = 16 / 9,
    this.captions = const [],
  }) : length = Duration(seconds: seconds) {
    begin();
  }

  @override
  final SampleKind kind;

  @override
  final Duration length;

  /// The color of the sky.
  final double hue;

  @override
  final double aspectRatio;

  /// The texts.
  final List<String> captions;

  bool _hasCaptions = false;

  @override
  String captionAt(Duration time) => _hasCaptions && captions.isNotEmpty
      ? captions[(time.inMilliseconds * captions.length ~/ length.inMilliseconds).clamp(0, captions.length - 1)]
      : '';

  @override
  void setCaptions(bool on) {
    _hasCaptions = on;
    state = state.copyWith(caption: captionAt(state.position));
  }

  @override
  void setMuted(bool muted) {}

  @override
  Widget buildPicture(BuildContext context) => ListenableBuilder(
    listenable: this,
    builder: (context, _) => CustomPaint(
      size: Size.infinite,
      painter: SamplePicture(state.position.inMilliseconds / length.inMilliseconds, hue),
    ),
  );
}

/// The picture of a [SampleVideo] at one time.
class SamplePicture extends CustomPainter {
  /// Paints the picture at [time], from 0 to 1.
  const SamplePicture(this.time, this.hue);

  /// The time.
  final double time;

  /// The color.
  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    Color color(double saturation, double lightness) => HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();
    final Size(:width, :height) = size;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color(0.5, 0.42), color(0.45, 0.62)],
          ).createShader(Offset.zero & size),
      )
      ..drawCircle(Offset(width * time, height * 0.35), height * 0.11, Paint()..color = color(0.8, 0.92))
      ..drawPath(
        Path()
          ..moveTo(0, height * 0.72)
          ..quadraticBezierTo(width * 0.3, height * 0.52, width * 0.6, height * 0.72)
          ..quadraticBezierTo(width * 0.8, height * 0.86, width, height * 0.66)
          ..lineTo(width, height)
          ..lineTo(0, height)
          ..close(),
        Paint()..color = color(0.5, 0.14),
      );
  }

  @override
  bool shouldRepaint(SamplePicture oldDelegate) => oldDelegate.time != time || oldDelegate.hue != hue;
}

/// The first picture of a [SampleVideo].
@immutable
class SamplePoster extends ImageProvider<SamplePoster> {
  /// Draws the picture with the color [hue].
  const SamplePoster(this.hue, {this.width = 540, this.height = 960});

  /// The color.
  final double hue;

  /// The width, in pixels.
  final int width;

  /// The height, in pixels.
  final int height;

  @override
  Future<SamplePoster> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(SamplePoster key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _draw())));

  ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    SamplePicture(0.7, hue).paint(Canvas(recorder), Size(width.toDouble(), height.toDouble()));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  @override
  bool operator ==(Object other) =>
      other is SamplePoster && other.hue == hue && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(hue, width, height);
}
