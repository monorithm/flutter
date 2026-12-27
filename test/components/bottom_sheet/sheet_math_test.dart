import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_motion.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_snap.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

List<SheetPoint> points({
  double screen = 800,
  double top = 784,
  double content = 2000,
  double least = 0,
  double keyboard = 0,
  bool persistent = false,
  bool single = false,
}) => sheetPoints(
  screen: screen,
  top: top,
  content: content,
  half: 0.5,
  least: least,
  peek: 140,
  keyboard: keyboard,
  persistent: persistent,
  single: single,
);

List<double> places(List<SheetPoint> points) => [for (final point in points) point.x];

double target(double x, double velocity, {bool closable = true, bool persistent = false}) => releaseTarget(
  x: x,
  velocity: velocity,
  points: points(persistent: persistent),
  closable: closable,
);

void main() {
  test(
    'bottom-sheet/snap-values, bottom-sheet/modal-snaps: Half is 50 % of the screen, Full is the screen less the gap',
    () {
      expect(points(), [(snap: MonoSheetSnap.half, x: 400.0), (snap: MonoSheetSnap.full, x: 784.0)]);
    },
  );

  test('bottom-sheet/persistent-snaps: a persistent sheet also has Peek, 140 px high', () {
    expect(places(points(persistent: true)), [140, 400, 784]);
    expect(points(persistent: true).first.snap, MonoSheetSnap.peek);
  });

  test('bottom-sheet/short-content: a sheet is never higher than its content', () {
    expect(places(points(content: 300)), [300]);
    expect(places(points(content: 443)), [443]);
    expect(places(points(content: 444)), [400, 444]);
    expect(places(points(content: 600)), [400, 600]);
    expect(places(points(content: 300, persistent: true)), [300]);
    expect(places(points(content: 700, single: true)), [700]);
    expect(places(points(content: 2000, single: true)), [784]);
  });

  test(
    'bottom-sheet/keyboard-order: a short sheet goes up by the height of the keyboard, but not above the top gap',
    () {
      expect(places(points(content: 300, keyboard: 250)), [550]);
      expect(places(points(content: 300, keyboard: 700)), [784]);
      expect(places(points(keyboard: 300)), [400, 784]);
    },
  );

  test('bottom-sheet/snap-values: Half and Peek show the header, one row, and the footer, also above the keyboard', () {
    expect(places(points(least: 176, persistent: true)), [176, 400, 784]);
    expect(places(points(least: 430)), [430, 784]);
    expect(places(points(least: 176, keyboard: 300)), [476, 784]);
    expect(places(points(least: 176, keyboard: 300, persistent: true)), [476, 476, 784]);
    // The keyboard changes the places, but not the number and the names of the points.
    expect(points(least: 176, keyboard: 650, persistent: true), [
      (snap: MonoSheetSnap.peek, x: 784.0),
      (snap: MonoSheetSnap.half, x: 784.0),
      (snap: MonoSheetSnap.full, x: 784.0),
    ]);
    expect(places(points(content: 460, least: 420, keyboard: 300)), [760]);
    expect(places(points(content: 470, least: 420, keyboard: 300)), [720, 770]);
  });

  test('a very low window has one snap point', () {
    expect(places(points(screen: 30, top: 14)), [14]);
    expect(places(points(screen: 10, top: -6)), [0]);
  });

  test('bottom-sheet/projection: the snap point nearest to P = x + v * 0.4995 s', () {
    // Half and Full are at 400 and 784, thus the middle is at 592.
    expect(target(500, 0), 400);
    expect(target(600, 0), 784);
    expect(target(500, 200), 784);
    expect(target(500, 180), 400);
    expect(target(400, -190), 400);
    expect(target(400, -210), 0);
  });

  test('bottom-sheet/fling: a fling goes to the next snap point in its direction, or farther', () {
    expect(target(410, 501), 784);
    expect(target(350, 501), 784);
    expect(target(390, 510), 784);
    expect(target(100, 501), 400);
    expect(target(780, -501), 400);
    expect(target(780, -2000), 0);
    expect(target(390, -501), 0);
    expect(target(780, -2000, closable: false), 400);
    expect(target(390, -501, closable: false, persistent: true), 140);
  });

  test('bottom-sheet/close-line: at 25 % of the distance below Half. With Half at 300 px, it is at 225 px', () {
    expect(closeLineOf(300), 225);
    double release(double x) => releaseTarget(x: x, velocity: 0, points: points(screen: 600, top: 584), closable: true);
    expect(release(226), 300);
    expect(release(224), 0);
  });

  test('bottom-sheet/rubber-band: past the limit, the sheet moves one third of the distance', () {
    expect(bandOf(784, upper: 784), 784);
    expect(bandOf(814, upper: 784), 794);
    expect(bandOf(110, upper: 784, lower: 140), 130);
    expect(bandOf(110, upper: 784), 110);
    expect(bandOf(-20, upper: 784), 0);
  });

  test('bottom-sheet/catch: the place of the finger is the opposite of the rubber band', () {
    for (final x in [20.0, 139.0, 140.0, 141.0, 500.0, 784.0, 785.0, 840.0]) {
      expect(bandOf(rawOf(x, upper: 784, lower: 140), upper: 784, lower: 140), closeTo(x, 1e-9));
      expect(bandOf(rawOf(x, upper: 784), upper: 784), closeTo(x, 1e-9));
    }
    expect(rawOf(794, upper: 784), closeTo(814, 1e-9));
    expect(rawOf(130, upper: 784, lower: 140), closeTo(110, 1e-9));
  });

  test('bottom-sheet/release: spring-sheet has the stiffness 400, the damping 40, the mass 1, and no bounce', () {
    final spring = const MonoTokens(density: MonoDensity.touch).spring.sheet;
    expect((spring.stiffness, spring.damping, spring.mass), (400, 40, 1));
    expect(SpringSimulation(spring, 0, 1, 0).type, SpringType.criticallyDamped);
    final motion = SheetMotion.spring(spring, from: 100, to: 0);
    for (var time = 0.0; time < 0.5; time += 0.01) {
      expect(motion.x(time), greaterThanOrEqualTo(0));
    }
    expect(SheetMotion.spring(spring, from: 100, to: 0, velocity: -900).velocity(0), closeTo(-900, 0.001));
  });

  test('bottom-sheet/moment-snap: for a move of 100 px, the contact is at 333 ms and the settle time is 372 ms', () {
    final spring = const MonoTokens(density: MonoDensity.touch).spring.sheet;
    final motion = SheetMotion.spring(spring, from: 100, to: 0);
    expect(motion.contact, closeTo(0.333, 0.0015));
    expect(motion.end, closeTo(0.372, 0.0015));
    expect(motion.x(motion.end), 0);
    // A sheet that goes away from its place first has its contact when it comes back.
    final away = SheetMotion.spring(spring, from: 0, to: 0, velocity: -1000);
    expect(away.contact, greaterThan(0.1));
    expect(SheetMotion.spring(spring, from: 0, to: 0).end, 0);
  });
}
