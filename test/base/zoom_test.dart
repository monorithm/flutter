import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/zoom.dart';

void main() {
  const stage = Size(400, 800);
  const fitted = Size(400, 500);

  /// The part of the photo that is at [point].
  Offset partAt(Offset point, Zoom zoom) => (point - zoom.move) / zoom.scale;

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
    for (final value in [-30.0, 0.0, 40.0, 100.0, 130.0]) {
      expect(Zoom.unband(Zoom.band(value, 0, 100), 0, 100), closeTo(value, 0.001));
    }
    final zoom = const Zoom(scale: 2, move: Offset(230, 0)).stretched(fitted, stage);
    expect(zoom.move.dx, 210);
    expect(const Zoom(scale: 0.7).stretched(fitted, stage).scale, closeTo(0.9, 0.001));
  });

  test('a new scale keeps the part of the photo below the point', () {
    const point = Offset(100, -50);
    const before = Zoom(scale: 1.5, move: Offset(20, 10));
    final after = before.at(point, 3);
    expect((partAt(point, after) - partAt(point, before)).distance, lessThan(0.001));
  });

  test('past 4 times, the part of the photo below the fingers stays there, also at the release', () {
    const point = Offset(80, 60);
    // A pinch from the complete photo to 6 times.
    final fingers = Zoom.rest.at(point, 6);
    final shows = fingers.stretched(fitted, stage, point: point);
    expect(shows.scale, closeTo(4 + 2 / 3, 0.001));
    expect((partAt(point, shows) - point).distance, lessThan(0.001));
    final after = fingers.settled(fitted, stage, point: point);
    expect(after.scale, 4);
    expect((after.move - const Offset(-240, -180)).distance, lessThan(0.001));
  });

  test('fingers that take the photo past a limit do not move it', () {
    const point = Offset(-70, 110);
    for (final shows in const [
      Zoom.rest,
      Zoom(scale: 2, move: Offset(30, -20)),
      Zoom(scale: 2, move: Offset(230, -130)),
      Zoom(scale: 4.4, move: Offset(-650, 90)),
      Zoom(scale: 0.8, move: Offset(12, 9)),
    ]) {
      final again = shows.unstretched(fitted, stage, point: point).stretched(fitted, stage, point: point);
      expect(again.scale, closeTo(shows.scale, 0.0001), reason: '$shows');
      expect((again.move - shows.move).distance, lessThan(0.001), reason: '$shows');
    }
    // In its limits, the photo has the same zoom.
    const inLimits = Zoom(scale: 2, move: Offset(30, -20));
    expect(inLimits.unstretched(fitted, stage, point: point), inLimits);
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

  test('a scale just above 1 looks like the complete photo', () {
    expect(const Zoom(scale: 0.8).isNearRest, isTrue);
    expect(const Zoom(scale: 1.04).isNearRest, isTrue);
    expect(const Zoom(scale: 1.05).isNearRest, isFalse);
  });
}
