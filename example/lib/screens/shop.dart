import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The samples of the demo screens: a shop with its products and its orders. The amounts are in cents.
const shopName = 'Sample shop';

/// The currency of the shop.
const currency = 'EUR';

/// The price of a delivery.
const deliveryPrice = 2000;

/// A product of the shop.
enum Product {
  bag('Woven tote bag', 'Woven tote bag, natural straw', 24000, 35),
  cup('Stoneware cup', 'Stoneware cup, blue glaze', 1800, 215),
  lamp('Table lamp', 'Table lamp, linen shade', 8900, 12),
  basket('Storage basket', 'Storage basket, dark reed', 4200, 145);

  const Product(this.title, this.description, this.price, this.hue);

  final String title;
  final String description;
  final int price;

  /// The hue of its photo.
  final double hue;

  /// The photo of the product.
  ImageProvider get photo => _ProductPhoto(this);
}

/// The state of an order with its badge.
enum OrderState {
  paid('Paid', MonoTone.info),
  ready('Ready for pickup', MonoTone.highlight),
  problem('Delivery problem', MonoTone.danger);

  const OrderState(this.label, this.tone);

  final String label;
  final MonoTone tone;
}

/// An order of a customer.
final class Order {
  const Order(this.number, this.customer, this.count, this.total, this.state, this.day);

  final String number;
  final String customer;
  final int count;
  final int total;
  final OrderState state;

  /// The day in December.
  final int day;

  DateTime get date => DateTime(2026, 12, day);

  String get items => count == 1 ? '1 item' : '$count items';
}

const orders = [
  Order('SK-1048', 'Sam Rivera', 2, 48000, OrderState.paid, 27),
  Order('SK-1043', 'Alex Kim', 1, 15000, OrderState.ready, 26),
  Order('SK-1041', 'Robin Meyer', 2, 26000, OrderState.problem, 24),
  Order('SK-1036', 'Noa Lind', 3, 13800, OrderState.paid, 22),
  Order('SK-1031', 'Kai Moreau', 1, 8900, OrderState.paid, 19),
  Order('SK-1029', 'Jo Silva', 4, 7200, OrderState.ready, 18),
];

/// The orders of the full month, for a table with pages.
final List<Order> allOrders = [
  ...orders,
  for (var i = 0; i < 38; i++)
    Order(
      'SK-${1028 - i}',
      orders[(i * 5 + 2) % orders.length].customer,
      i % 4 + 1,
      4200 + i * 37 % 29 * 1450,
      OrderState.values[i % 7 == 3 ? 2 : i % 2],
      18 - i ~/ 3,
    ),
];

/// The text of an amount in cents.
String price(BuildContext context, int cents) => MonoFormats.of(context).moneyMinor(cents, currency);

/// The photo of a product. The app draws it, thus no screen needs a network or a file.
class _ProductPhoto extends ImageProvider<_ProductPhoto> {
  const _ProductPhoto(this.product);

  final Product product;

  static const double _side = 900;

  @override
  Future<_ProductPhoto> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_ProductPhoto key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _draw())));

  Color _color(double saturation, double light) => HSLColor.fromAHSL(1, product.hue, saturation, light).toColor();

  ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const box = Rect.fromLTWH(0, 0, _side, _side);
    canvas
      ..drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_color(0.25, 0.9), _color(0.3, 0.74)],
          ).createShader(box),
      )
      ..drawRect(const Rect.fromLTWH(0, 690, _side, 210), Paint()..color = _color(0.22, 0.68))
      ..drawOval(
        const Rect.fromLTWH(190, 715, 520, 70),
        Paint()
          ..color = _color(0.3, 0.35).withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      );
    switch (product) {
      case Product.bag:
        _bag(canvas);
      case Product.cup:
        _cup(canvas);
      case Product.lamp:
        _lamp(canvas);
      case Product.basket:
        _basket(canvas);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_side.round(), _side.round());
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

  @override
  bool operator ==(Object other) => other is _ProductPhoto && other.product == product;

  @override
  int get hashCode => product.hashCode;
}
