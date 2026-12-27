import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/icons/icon_data.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';

import 'ir.dart';
import 'members.g.dart';

/// The path of the path data [data] of SVG. The arcs are the arcs of the engine and not cubic curves, thus this is a
/// check of the emitter that does not use its code.
Path _svg(String data) {
  final path = Path();
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  // The last control point of a cubic curve.
  double? controlX, controlY;
  for (final match in RegExp(r'([A-Za-z])([^A-Za-z]*)').allMatches(data)) {
    final numbers = [for (final n in RegExp(r'-?(\d+\.?\d*|\.\d+)').allMatches(match[2]!)) double.parse(n[0]!)];
    var command = match[1]!;
    final count = switch (command.toUpperCase()) {
      'M' || 'L' => 2,
      'H' || 'V' => 1,
      'C' => 6,
      'S' => 4,
      'A' => 7,
      'Z' => 0,
      _ => fail('$data has the command $command'),
    };
    if (count == 0) {
      path.close();
      x = startX;
      y = startY;
      controlX = controlY = null;
      continue;
    }
    expect(numbers.length % count, 0, reason: data);
    for (var i = 0; i < numbers.length; i += count) {
      final n = numbers.sublist(i, i + count);
      final relative = command == command.toLowerCase();
      final dx = relative ? x : 0.0, dy = relative ? y : 0.0;
      double? nextX, nextY;
      switch (command.toUpperCase()) {
        case 'M':
          startX = x = n[0] + dx;
          startY = y = n[1] + dy;
          path.moveTo(x, y);
          command = relative ? 'l' : 'L';
        case 'L':
          path.lineTo(x = n[0] + dx, y = n[1] + dy);
        case 'H':
          path.lineTo(x = n[0] + dx, y);
        case 'V':
          path.lineTo(x, y = n[0] + dy);
        case 'C':
          nextX = n[2] + dx;
          nextY = n[3] + dy;
          path.cubicTo(n[0] + dx, n[1] + dy, nextX, nextY, x = n[4] + dx, y = n[5] + dy);
        case 'S':
          nextX = n[0] + dx;
          nextY = n[1] + dy;
          final firstX = 2 * x - (controlX ?? x);
          final firstY = 2 * y - (controlY ?? y);
          path.cubicTo(firstX, firstY, nextX, nextY, x = n[2] + dx, y = n[3] + dy);
        case 'A':
          path.arcToPoint(
            Offset(x = n[5] + dx, y = n[6] + dy),
            radius: Radius.elliptical(n[0], n[1]),
            rotation: n[2],
            largeArc: n[3] == 1,
            clockwise: n[4] == 1,
          );
      }
      controlX = nextX;
      controlY = nextY;
    }
  }
  return path;
}

/// One line of a path: its length on the grid, and points at equal parts of it.
typedef _Line = ({double length, bool isClosed, List<Offset> points});

/// The lines of [path]. The engine measures a curve with an error of approximately one half of a pixel. Thus the
/// measure uses a path that is 200 times as large.
List<_Line> _lines(Path path, {int parts = 24}) => [
  for (final metric in path.transform((Matrix4.identity()..scaleByDouble(200, 200, 1, 1)).storage).computeMetrics())
    (
      length: metric.length / 200,
      isClosed: metric.isClosed,
      points: [for (var i = 0; i <= parts; i++) metric.getTangentForOffset(metric.length * i / parts)!.position / 200],
    ),
];

/// Checks that [path] has the same form as the path data [data], and that it is in the live area of the grid.
void _expectPath(String name, Path path, String data) {
  final actual = _lines(path);
  final expected = _lines(_svg(data));
  expect(actual, hasLength(expected.length), reason: name);
  expect(actual, isNotEmpty, reason: name);
  const low = (MonoIconGrid.size - MonoIconGrid.live) / 2;
  const high = MonoIconGrid.size - low;
  for (final (i, line) in actual.indexed) {
    expect(line.isClosed, expected[i].isClosed, reason: name);
    expect(line.length, closeTo(expected[i].length, 0.02), reason: name);
    for (final (j, point) in line.points.indexed) {
      expect((point - expected[i].points[j]).distance, lessThan(0.02), reason: '$name: the point $j of the line $i');
      expect(point.dx, inInclusiveRange(low - 0.01, high + 0.01), reason: name);
      expect(point.dy, inInclusiveRange(low - 0.01, high + 0.01), reason: name);
    }
  }
  // The control points are near the grid. The bounds of the engine include them.
  final bounds = path.getBounds();
  expect(bounds.left, greaterThanOrEqualTo(-0.5), reason: name);
  expect(bounds.top, greaterThanOrEqualTo(-0.5), reason: name);
  expect(bounds.right, lessThanOrEqualTo(24.5), reason: name);
  expect(bounds.bottom, lessThanOrEqualTo(24.5), reason: name);
}

void main() {
  final source = irFile('icons.json');
  final icons = {for (final icon in (source['icons'] as List).cast<Json>()) icon['name'] as String: icon};

  test('icons/count: each icon of the pinned IR is in the catalog', () {
    expect(icons.length, greaterThan(100));
    expect(MonoIconGrid.size, source['grid']);
    expect(MonoIconGrid.live, source['live']);
    expect(MonoIconGrid.stroke, source['stroke']);
    expect(iconMembers.keys, orderedEquals(icons.keys));
    expect(MonoIconCatalog.all.map((icon) => icon.name), orderedEquals(icons.keys));
    for (final (i, icon) in iconMembers.values.indexed) {
      expect(MonoIconCatalog.all[i], same(icon));
    }
  });

  test('icons/flags: the mirror, the fill, the cut, and the other drawing', () {
    for (final MapEntry(key: name, value: icon) in iconMembers.entries) {
      final entry = icons[name]!;
      expect(icon.name, name);
      expect(icon.mirror, entry['mirror'] == 'yes', reason: name);
      expect(icon.fill, entry['fill'], reason: name);
      expect(icon.cut != null, entry.containsKey('cut'), reason: name);
      expect(icon.rtlOps != null, entry['mirror'] == 'redraw', reason: name);
    }
    expect(MonoIcons.back.mirror, isTrue);
    expect(MonoIcons.chevron.mirror, isFalse);
    expect(MonoIcons.saveFilled.fill, isTrue);
    expect(MonoIcons.home.fill, isNull);
  });

  test('icons/path: each path has the form of the path of the design', () {
    for (final MapEntry(key: name, value: icon) in iconMembers.entries) {
      final entry = icons[name]!;
      _expectPath(name, icon.toPath(), entry['path'] as String);
      if (entry['rtlPath'] case final String data) {
        _expectPath('$name for right-to-left', icon.toRtlPath(), data);
      } else {
        expect(icon.toRtlPath(), same(icon.toPath()), reason: name);
      }
      if (entry['cut'] case final String data) {
        _expectPath('$name, the cut', icon.toCutPath()!, data);
      } else {
        expect(icon.toCutPath(), isNull, reason: name);
      }
    }
  });

  test('icons/cache: an icon makes its path one time', () {
    expect(MonoIcons.home.toPath(), same(MonoIcons.home.toPath()));
    expect(MonoIcons.home.toPath(), isNot(same(MonoIcons.menu.toPath())));
  });

  test('icons/decimals: a number has a maximum of 3 decimals', () {
    for (final icon in MonoIconCatalog.all) {
      for (final n in [...icon.ops, ...?icon.cut, ...?icon.rtlOps]) {
        expect(n, double.parse(n.toStringAsFixed(3)), reason: icon.name);
      }
    }
  });

  test('icons/circle: the arcs of a circle stay round', () {
    // The clock has a circle with the radius 9 in the center of the grid.
    final circle = _lines(MonoIcons.clock.toPath(), parts: 90).first;
    expect(circle.length, closeTo(2 * math.pi * 9, 0.01));
    for (final point in circle.points) {
      expect((point - const Offset(12, 12)).distance, closeTo(9, 0.005));
    }
  });

  test('icons/unknown: a list with an unknown command is an error', () {
    expect(() => const MonoIconData('x', [9]).toPath(), throwsArgumentError);
  });
}
