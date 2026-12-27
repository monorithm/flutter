import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../media/sample_playback.dart';
import 'shop.dart';

/// The photo of a product. With a [tag], it moves from a card to the page that the card opens.
class ProductImage extends StatelessWidget {
  const ProductImage(
    this.photo, {
    super.key,
    required this.alt,
    this.ratio = MonoImageFrameRatio.square,
    this.radius = MonoImageFrameRadius.lg,
    this.tag,
  });

  final ProductPhoto photo;
  final String alt;
  final MonoImageFrameRatio ratio;
  final MonoImageFrameRadius radius;
  final Object? tag;

  @override
  Widget build(BuildContext context) =>
      MonoImageFrame(image: PhotoImage(photo), alt: alt, ratio: ratio, radius: radius, heroTag: tag);
}

/// A small photo at the start of a row that has the name of the product.
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail(this.photo, {super.key, this.size = 48});

  final ProductPhoto photo;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ExcludeSemantics(
      child: ProductImage(photo, alt: '', radius: MonoImageFrameRadius.md),
    ),
  );
}

/// The video of a post: the camera goes slowly to the product.
class ProductVideo extends SampleVideo {
  ProductVideo(this.photo) : super(12, aspectRatio: 9 / 16);

  final ProductPhoto photo;

  @override
  Widget buildPicture(BuildContext context) => ListenableBuilder(
    listenable: this,
    builder: (context, child) =>
        Transform.scale(scale: 1 + 0.25 * state.position.inMilliseconds / length.inMilliseconds, child: child),
    child: Image(image: PhotoImage(photo, isPortrait: true), fit: BoxFit.cover),
  );
}

/// Draws a photo, thus the demo needs no network and no file.
class PhotoImage extends ImageProvider<PhotoImage> {
  const PhotoImage(this.photo, {this.isPortrait = false});

  final ProductPhoto photo;
  final bool isPortrait;

  static const double _side = 900;

  @override
  Future<PhotoImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PhotoImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _draw())));

  Color _color(double saturation, double light) => HSLColor.fromAHSL(1, photo.hue, saturation, light).toColor();

  ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final height = isPortrait ? _side * 16 / 9 : _side;
    final top = (height - _side) / 2;
    final wall = Rect.fromLTWH(0, 0, _side, height);
    canvas
      ..drawRect(
        wall,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_color(0.25, 0.9), _color(0.3, 0.74)],
          ).createShader(wall),
      )
      ..translate(0, top)
      ..drawRect(Rect.fromLTRB(0, isPortrait ? 560 : 690, _side, height), Paint()..color = _color(0.22, 0.68));
    // In a video, the product leaves space for the texts and for the actions.
    if (isPortrait) {
      canvas
        ..translate(80, 0)
        ..scale(0.75);
    }
    canvas.drawOval(
      const Rect.fromLTWH(190, 715, 520, 70),
      Paint()
        ..color = _color(0.3, 0.35).withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    switch (photo) {
      case ProductPhoto.bag:
        _bag(canvas);
      case ProductPhoto.cup:
        _cup(canvas);
      case ProductPhoto.lamp:
        _lamp(canvas);
      case ProductPhoto.basket:
        _basket(canvas);
      case ProductPhoto.vase:
        _vase(canvas);
      case ProductPhoto.cushion:
        _cushion(canvas);
      case ProductPhoto.bowl:
        _bowl(canvas);
      case ProductPhoto.stool:
        _stool(canvas);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_side.round(), height.round());
    picture.dispose();
    return image;
  }

  Paint _body(Rect rect) =>
      Paint()..shader = LinearGradient(colors: [_color(0.5, 0.62), _color(0.5, 0.42)]).createShader(rect);

  Paint _stroke(double width, double light) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width
    ..color = _color(0.5, light);

  void _weave(Canvas canvas, Path shape, Rect rect, double step) {
    canvas
      ..save()
      ..clipPath(shape);
    final line = _stroke(5, 0.36)..color = _color(0.5, 0.36).withValues(alpha: 0.35);
    for (var y = rect.top + step; y < rect.bottom; y += step) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
    }
    for (var x = rect.left + step; x < rect.right; x += step) {
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line);
    }
    canvas.restore();
  }

  void _bag(Canvas canvas) {
    const rect = Rect.fromLTWH(210, 360, 480, 390);
    final shape = Path()
      ..moveTo(210, 360)
      ..lineTo(690, 360)
      ..lineTo(650, 720)
      ..quadraticBezierTo(646, 750, 616, 750)
      ..lineTo(284, 750)
      ..quadraticBezierTo(254, 750, 250, 720)
      ..close();
    canvas
      ..drawArc(const Rect.fromLTWH(320, 170, 260, 400), math.pi, math.pi, false, _stroke(26, 0.34))
      ..drawPath(shape, _body(rect));
    _weave(canvas, shape, rect, 34);
    canvas.drawLine(const Offset(214, 372), const Offset(686, 372), _stroke(22, 0.34));
  }

  void _cup(Canvas canvas) {
    const rect = Rect.fromLTWH(270, 400, 330, 350);
    canvas
      ..drawArc(const Rect.fromLTWH(530, 460, 180, 200), -math.pi / 2, math.pi, false, _stroke(38, 0.48))
      ..drawRRect(
        RRect.fromRectAndCorners(rect, bottomLeft: const Radius.circular(90), bottomRight: const Radius.circular(90)),
        _body(rect),
      )
      ..drawOval(const Rect.fromLTWH(270, 365, 330, 70), Paint()..color = _color(0.45, 0.7))
      ..drawOval(const Rect.fromLTWH(292, 377, 286, 48), Paint()..color = _color(0.5, 0.26));
  }

  void _lamp(Canvas canvas) {
    const shade = Rect.fromLTWH(250, 200, 400, 260);
    canvas
      ..drawLine(const Offset(450, 440), const Offset(450, 720), _stroke(24, 0.3))
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(340, 715, 220, 34), const Radius.circular(17)),
        Paint()..color = _color(0.5, 0.3),
      )
      ..drawPath(
        Path()
          ..moveTo(340, 200)
          ..lineTo(560, 200)
          ..lineTo(650, 460)
          ..lineTo(250, 460)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_color(0.6, 0.72), _color(0.8, 0.84)],
          ).createShader(shade),
      );
  }

  void _basket(Canvas canvas) {
    const rect = Rect.fromLTWH(200, 430, 500, 320);
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(30),
          topRight: const Radius.circular(30),
          bottomLeft: const Radius.circular(110),
          bottomRight: const Radius.circular(110),
        ),
      );
    canvas.drawPath(shape, _body(rect));
    _weave(canvas, shape, rect, 28);
    canvas.drawLine(const Offset(220, 445), const Offset(680, 445), _stroke(30, 0.32));
  }

  void _vase(Canvas canvas) {
    final shape = Path()
      ..moveTo(390, 260)
      ..cubicTo(410, 380, 280, 430, 280, 570)
      ..cubicTo(280, 690, 350, 750, 380, 750)
      ..lineTo(520, 750)
      ..cubicTo(550, 750, 620, 690, 620, 570)
      ..cubicTo(620, 430, 490, 380, 510, 260)
      ..close();
    final leaf = Paint()..color = const HSLColor.fromAHSL(1, 110, 0.25, 0.42).toColor();
    for (final turn in [-0.42, 0.0, 0.42]) {
      canvas
        ..save()
        ..translate(450, 270)
        ..rotate(turn)
        ..drawLine(Offset.zero, const Offset(0, -110), _stroke(8, 0.4)..color = leaf.color)
        ..drawOval(const Rect.fromLTWH(-24, -190, 48, 110), leaf)
        ..restore();
    }
    canvas
      ..drawPath(shape, _body(const Rect.fromLTWH(280, 260, 340, 490)))
      ..drawOval(const Rect.fromLTWH(388, 244, 124, 32), Paint()..color = _color(0.45, 0.32));
  }

  void _cushion(Canvas canvas) {
    final shape = Path()
      ..moveTo(230, 300)
      ..quadraticBezierTo(450, 350, 670, 300)
      ..quadraticBezierTo(630, 525, 670, 750)
      ..quadraticBezierTo(450, 710, 230, 750)
      ..quadraticBezierTo(270, 525, 230, 300)
      ..close();
    canvas
      ..drawPath(shape, _body(const Rect.fromLTWH(230, 300, 440, 450)))
      ..drawPath(shape, _stroke(10, 0.36)..strokeJoin = StrokeJoin.round);
    for (final x in [360.0, 450.0, 540.0]) {
      canvas.drawLine(
        Offset(x, 345),
        Offset(x, 712),
        _stroke(6, 0.36)..color = _color(0.5, 0.36).withValues(alpha: 0.3),
      );
    }
  }

  void _bowl(Canvas canvas) {
    final shape = Path()
      ..moveTo(190, 470)
      ..cubicTo(200, 660, 330, 750, 390, 750)
      ..lineTo(510, 750)
      ..cubicTo(570, 750, 700, 660, 710, 470)
      ..close();
    canvas
      ..drawPath(shape, _body(const Rect.fromLTWH(190, 470, 520, 280)))
      ..drawOval(const Rect.fromLTWH(190, 415, 520, 110), Paint()..color = _color(0.45, 0.7))
      ..drawOval(const Rect.fromLTWH(216, 429, 468, 82), Paint()..color = _color(0.5, 0.3));
  }

  void _stool(Canvas canvas) {
    canvas
      ..drawLine(const Offset(450, 420), const Offset(450, 700), _stroke(30, 0.3))
      ..drawLine(const Offset(330, 420), const Offset(270, 740), _stroke(34, 0.4))
      ..drawLine(const Offset(570, 420), const Offset(630, 740), _stroke(34, 0.4))
      ..drawLine(const Offset(302, 600), const Offset(598, 600), _stroke(18, 0.36))
      ..drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(230, 360, 440, 64), const Radius.circular(32)),
        _body(const Rect.fromLTWH(230, 360, 440, 64)),
      );
  }

  @override
  bool operator ==(Object other) => other is PhotoImage && other.photo == photo && other.isPortrait == isPortrait;

  @override
  int get hashCode => Object.hash(photo, isPortrait);
}
