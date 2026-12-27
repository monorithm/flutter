import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A photo that the gallery draws by itself. Thus no page needs a network or a file.
class SampleImage extends ImageProvider<SampleImage> {
  /// Makes a photo. A different [seed] gives different colors.
  const SampleImage(this.seed, {this.width = 800, this.height = 800});

  final int seed;
  final int width;
  final int height;

  @override
  Future<SampleImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(SampleImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _draw())));

  ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final box = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final hue = seed * 67.0 % 360;
    Color color(double turn, double light) => HSLColor.fromAHSL(1, (hue + turn) % 360, 0.45, light).toColor();
    canvas
      ..drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color(0, 0.72), color(40, 0.5)],
          ).createShader(box),
      )
      ..drawCircle(Offset(width * 0.7, height * 0.3), box.shortestSide * 0.14, Paint()..color = color(60, 0.85))
      ..drawPath(
        Path()
          ..moveTo(0, height * 0.75)
          ..quadraticBezierTo(width * 0.3, height * 0.5, width * 0.6, height * 0.75)
          ..quadraticBezierTo(width * 0.8, height * 0.9, width * 1.0, height * 0.7)
          ..lineTo(width * 1.0, height * 1.0)
          ..lineTo(0, height * 1.0)
          ..close(),
        Paint()..color = color(20, 0.32),
      );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  @override
  bool operator ==(Object other) =>
      other is SampleImage && other.seed == seed && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(seed, width, height);
}

/// A photo that does not load.
class BrokenImage extends ImageProvider<BrokenImage> {
  /// Makes the photo.
  const BrokenImage();

  @override
  Future<BrokenImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(BrokenImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Future<ImageInfo>.error(StateError('The sample photo does not load')));
}
