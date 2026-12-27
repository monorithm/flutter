import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/zoom.dart';

void main() {
  const stage = Size(400, 800);
  const fitted = Size(400, 500);

  test('a photo shows complete in its stage', () {
    expect(Zoom.fit(const Size(800, 1000), stage), fitted);
    expect(Zoom.fit(const Size(100, 1000), stage), const Size(80, 800));
    expect(Zoom.fit(Size.zero, stage), stage, reason: 'The photo is not loaded');
  });

  test('the zoom has the limits 1 and 4, and the photo stays in view', () {
    expect(const Zoom(scale: 0.5, move: Offset(40, 40)).settled(fitted, stage), Zoom.rest);
    expect(const Zoom(scale: 9).settled(fitted, stage).scale, 4);
    // At 2 times, the photo is 800 x 1000: it can move by 200 to each side, and by 100 up and down.
    final zoom = const Zoom(scale: 2, move: Offset(900, -900)).settled(fitted, stage);
    expect(zoom, const Zoom(scale: 2, move: Offset(200, -100)));
  });

  test('past a limit, the photo moves by a third', () {
    expect(Zoom.band(130, 0, 100), 110);
    expect(Zoom.band(-30, 0, 100), -10);
    final zoom = const Zoom(scale: 2, move: Offset(230, 0)).stretched(fitted, stage);
    expect(zoom.move.dx, 210);
    expect(const Zoom(scale: 0.7).stretched(fitted, stage).scale, closeTo(0.9, 0.001));
  });

  test('a new scale keeps the part of the photo below the point', () {
    const point = Offset(100, -50);
    const before = Zoom(scale: 1.5, move: Offset(20, 10));
    final after = before.at(point, 3);
    Offset part(Zoom zoom) => (point - zoom.move) / zoom.scale;
    expect((part(after) - part(before)).distance, lessThan(0.001));
  });

  test('each step is 1.5 times, and the last step gives the complete photo', () {
    var zoom = Zoom.rest;
    for (var i = 0; i < 5; i++) {
      zoom = zoom.larger;
    }
    expect(zoom.scale, 4);
    for (var i = 0; i < 5; i++) {
      zoom = zoom.smaller;
    }
    expect(zoom.scale, 1);
    expect(
      Zoom.lerp(Zoom.rest, const Zoom(scale: 3, move: Offset(10, 0)), 0.5),
      const Zoom(scale: 2, move: Offset(5, 0)),
    );
  });
}
