import 'dart:math' as math;

/// The path data of SVG as one list of numbers with absolute commands: the code of a command, then its numbers.
///
///   0 x y                   a new line that starts at a point
///   1 x y                   a straight line to a point
///   2 x1 y1 x2 y2 x y       a cubic curve
///   3                       the line closes
///
/// A quadratic curve and an arc become cubic curves. Each number has a maximum of 3 decimals.
List<double> pathOps(String data) => (_Reader(data)..read()).ops;

/// The codes of the commands. They are the same as in lib/src/icons/icon_data.dart.
const _move = 0.0, _line = 1.0, _cubic = 2.0, _close = 3.0;

final class _Reader {
  _Reader(this.data);

  final String data;
  final List<double> ops = [];
  int _at = 0;

  /// The current point, and the start of the current line.
  double _x = 0, _y = 0, _startX = 0, _startY = 0;

  /// The last control point, for the commands that continue a curve, and the kind of that curve.
  double _controlX = 0, _controlY = 0;
  String _curve = '';

  /// True after a close: the next command starts a new line at the same point.
  bool _closed = false;

  static final _number = RegExp(r'[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?');

  Never _stop(String reason) => throw FormatException('The path "$data" $reason', data, _at);

  void _skip() {
    while (_at < data.length && ' ,\t\r\n'.contains(data[_at])) {
      _at++;
    }
  }

  double _next() {
    _skip();
    final match = _number.matchAsPrefix(data, _at);
    if (match == null) _stop('has no number at $_at');
    _at = match.end;
    return double.parse(match[0]!);
  }

  /// A flag of an arc: one digit, and the next number can follow it with no space.
  bool _flag() {
    _skip();
    final digit = _at < data.length ? data[_at] : '';
    if (digit != '0' && digit != '1') _stop('has no flag at $_at');
    _at++;
    return digit == '1';
  }

  void read() {
    var command = '';
    while (true) {
      _skip();
      if (_at == data.length) return;
      if (RegExp('[A-Za-z]').hasMatch(data[_at])) {
        command = data[_at++];
      } else if (command == '' || command.toUpperCase() == 'Z') {
        _stop('has no command at $_at');
      } else if (command.toUpperCase() == 'M') {
        // The points after the first point of a move are straight lines.
        command = command == 'M' ? 'L' : 'l';
      }
      _command(command);
    }
  }

  void _command(String command) {
    final kind = command.toUpperCase();
    if (ops.isEmpty && kind != 'M') _stop('does not start with a move');
    // A command with a small letter is relative to the current point.
    final dx = command == kind ? 0.0 : _x;
    final dy = command == kind ? 0.0 : _y;
    var curve = '';
    switch (kind) {
      case 'M':
        _closed = false;
        _point(_move, _next() + dx, _next() + dy);
        _startX = _x;
        _startY = _y;
      case 'L':
        _lineTo(_next() + dx, _next() + dy);
      case 'H':
        _lineTo(_next() + dx, _y);
      case 'V':
        _lineTo(_x, _next() + dy);
      case 'C':
        curve = 'C';
        _cubicTo(_next() + dx, _next() + dy, _next() + dx, _next() + dy, _next() + dx, _next() + dy);
      case 'S':
        curve = 'C';
        final (x1, y1) = _mirrored('C');
        _cubicTo(x1, y1, _next() + dx, _next() + dy, _next() + dx, _next() + dy);
      case 'Q':
        curve = 'Q';
        _quadTo(_next() + dx, _next() + dy, _next() + dx, _next() + dy);
      case 'T':
        curve = 'Q';
        final (x1, y1) = _mirrored('Q');
        _quadTo(x1, y1, _next() + dx, _next() + dy);
      case 'A':
        _arcTo(_next().abs(), _next().abs(), _next(), _flag(), _flag(), _next() + dx, _next() + dy);
      case 'Z':
        _open();
        ops.add(_close);
        _closed = true;
        _x = _startX;
        _y = _startY;
      default:
        _stop('has the command $command');
    }
    _curve = curve;
  }

  /// The mirror of the last control point at the current point, if the last command was a curve of the same kind.
  (double, double) _mirrored(String kind) => _curve == kind ? (2 * _x - _controlX, 2 * _y - _controlY) : (_x, _y);

  /// Starts a new line after a close.
  void _open() {
    if (!_closed) return;
    _closed = false;
    _point(_move, _x, _y);
  }

  void _add(double value) {
    if (!value.isFinite) _stop('has a number that is too large');
    final rounded = double.parse(value.toStringAsFixed(3));
    // A zero has no sign.
    ops.add(rounded == 0 ? 0 : rounded);
  }

  void _point(double code, double x, double y) {
    ops.add(code);
    _add(x);
    _add(y);
    _x = x;
    _y = y;
  }

  void _lineTo(double x, double y) {
    _open();
    _point(_line, x, y);
  }

  void _cubicTo(double x1, double y1, double x2, double y2, double x, double y) {
    _open();
    ops.add(_cubic);
    [x1, y1, x2, y2, x, y].forEach(_add);
    _controlX = x2;
    _controlY = y2;
    _x = x;
    _y = y;
  }

  void _quadTo(double x1, double y1, double x, double y) {
    _cubicTo(_x + (x1 - _x) * 2 / 3, _y + (y1 - _y) * 2 / 3, x + (x1 - x) * 2 / 3, y + (y1 - y) * 2 / 3, x, y);
    _controlX = x1;
    _controlY = y1;
  }

  /// An arc as cubic curves with a maximum of 90 degrees each. The method is in the notes of the SVG standard: the center
  /// of the ellipse comes from the two end points.
  void _arcTo(double rx, double ry, double rotation, bool large, bool sweep, double x, double y) {
    final startX = _x, startY = _y;
    if (startX == x && startY == y) return;
    if (rx == 0 || ry == 0) return _lineTo(x, y);
    final phi = rotation * math.pi / 180;
    final cosPhi = math.cos(phi), sinPhi = math.sin(phi);
    // The middle of the two points, on the axes of the ellipse.
    final midX = (startX - x) / 2, midY = (startY - y) / 2;
    final px = cosPhi * midX + sinPhi * midY;
    final py = cosPhi * midY - sinPhi * midX;
    // An ellipse that is too small for the two points becomes larger.
    final size = px * px / (rx * rx) + py * py / (ry * ry);
    final radiusX = size > 1 ? rx * math.sqrt(size) : rx;
    final radiusY = size > 1 ? ry * math.sqrt(size) : ry;
    final a = radiusX * radiusX, b = radiusY * radiusY;
    final distance = a * py * py + b * px * px;
    final factor = math.sqrt(math.max(0, (a * b - distance) / distance)) * (large == sweep ? -1 : 1);
    // The center, on the axes of the ellipse, then on the grid.
    final cx = factor * radiusX * py / radiusY;
    final cy = -factor * radiusY * px / radiusX;
    final centerX = cosPhi * cx - sinPhi * cy + (startX + x) / 2;
    final centerY = sinPhi * cx + cosPhi * cy + (startY + y) / 2;
    final from = math.atan2((py - cy) / radiusY, (px - cx) / radiusX);
    final to = math.atan2((-py - cy) / radiusY, (-px - cx) / radiusX);
    var angle = to - from;
    if (sweep && angle < 0) angle += 2 * math.pi;
    if (!sweep && angle > 0) angle -= 2 * math.pi;

    final count = (angle.abs() / (math.pi / 2) - 1e-9).ceil();
    final step = angle / count;
    final handle = 4 / 3 * math.tan(step / 4);
    (double, double) at(double ux, double uy) => (
      centerX + radiusX * ux * cosPhi - radiusY * uy * sinPhi,
      centerY + radiusX * ux * sinPhi + radiusY * uy * cosPhi,
    );
    for (var i = 0; i < count; i++) {
      final t1 = from + step * i, t2 = from + step * (i + 1);
      final cos1 = math.cos(t1), sin1 = math.sin(t1);
      final cos2 = math.cos(t2), sin2 = math.sin(t2);
      final (x1, y1) = at(cos1 - handle * sin1, sin1 + handle * cos1);
      final (x2, y2) = at(cos2 + handle * sin2, sin2 - handle * cos2);
      // The last point is the end point of the arc, with no error of the calculation.
      final (endX, endY) = i == count - 1 ? (x, y) : at(cos2, sin2);
      _cubicTo(x1, y1, x2, y2, endX, endY);
    }
  }
}
