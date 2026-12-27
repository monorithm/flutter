import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/drag.dart';

import '../common/common_tests.dart';

/// A box with the drag of the design. It writes each event of the drag in [log].
class _Box extends StatefulWidget {
  const _Box({super.key, this.axis = Axis.horizontal, required this.log});

  final Axis axis;
  final List<String> log;

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  OneFingerDrag? _rules;
  double _moved = 0;

  void _listen(DragGestureRecognizer drag) {
    _rules = drag as OneFingerDrag;
    drag
      ..onStart = ((_) {
        _moved = 0;
        widget.log.add('start');
      })
      ..onUpdate = ((details) => _moved += details.primaryDelta!)
      ..onEnd = (details) => widget.log.add(
        _rules!.isCancelled ? 'cancelled' : 'end ${_moved.round()} at ${details.primaryVelocity!.round()}',
      );
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      LaterFingersRecognizer: GestureRecognizerFactoryWithHandlers<LaterFingersRecognizer>(
        () => LaterFingersRecognizer(() => _rules?.isBusy ?? false),
        (_) {},
      ),
      if (widget.axis == Axis.horizontal)
        SidewaysDragRecognizer: GestureRecognizerFactoryWithHandlers<SidewaysDragRecognizer>(
          SidewaysDragRecognizer.new,
          _listen,
        )
      else
        UpDownDragRecognizer: GestureRecognizerFactoryWithHandlers<UpDownDragRecognizer>(
          UpDownDragRecognizer.new,
          _listen,
        ),
    },
    child: const SizedBox(
      key: Key('box'),
      width: 300,
      height: 100,
      child: ColoredBox(color: Color(0xff000000)),
    ),
  );
}

void main() {
  final box = find.byKey(const Key('box'));

  group('the velocity of a release', () {
    /// The velocity in px/ms of a movement with one sample for each frame of [hz].
    double velocity(double Function(double time) place, {double hz = 120, double time = 200}) {
      final tracker = ReleaseVelocityTracker.withKind(PointerDeviceKind.touch);
      for (var now = 0.0; now <= time + 0.001; now += 1000 / hz) {
        tracker.addPosition(Duration(microseconds: (now * 1000).round()), Offset(place(now), 0));
      }
      return tracker.getVelocity().pixelsPerSecond.dx / 1000;
    }

    testWidgets('a constant movement has the same velocity at each rate', (tester) async {
      for (final hz in [20.0, 40.0, 60.0, 120.0, 240.0]) {
        expect(velocity((time) => 1.2 * time, hz: hz), closeTo(1.2, 0.001), reason: '$hz Hz');
      }
    });

    testWidgets('a movement that becomes slower has the velocity of its end', (tester) async {
      // The slope of 2 t - 0.004 t^2 at 150 ms is 0.8.
      expect(velocity((time) => 2 * time - 0.004 * time * time, time: 150), closeTo(0.8, 0.001));
    });

    testWidgets('only the last 40 ms count, with 4 samples or more', (tester) async {
      expect(velocity((time) => time < 100 ? 4 * time : 400 + 0.3 * (time - 100)), closeTo(0.3, 0.001));
      expect(velocity((time) => time < 100 ? 3 * time : 300), closeTo(0, 0.001), reason: 'A stop gives no fling');
    });

    testWidgets('the limit is 8 px/ms in each direction', (tester) async {
      expect(velocity((time) => 20 * time), 8);
      expect(velocity((time) => -20 * time), -8);
    });

    testWidgets('after a pause of 40 ms it is 0', (tester) async {
      final tracker = ReleaseVelocityTracker.withKind(PointerDeviceKind.touch);
      expect(tracker.getVelocity(), Velocity.zero, reason: 'No sample');
      for (var now = 0; now < 100; now += 10) {
        tracker.addPosition(Duration(milliseconds: now), Offset(2.0 * now, 0));
      }
      await tester.pump(const Duration(milliseconds: 39));
      expect(tracker.getVelocity().pixelsPerSecond.dx, closeTo(2000, 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(tracker.getVelocity(), Velocity.zero);
    });

    testWidgets('a slow release keeps its velocity', (tester) async {
      final log = <String>[];
      await tester.pumpMono(_Box(log: log));
      final finger = await tester.startGesture(tester.getCenter(box));
      for (var i = 1; i <= 20; i++) {
        await finger.moveBy(const Offset(1, 0), timeStamp: Duration(milliseconds: 10 * i));
        await tester.pump(const Duration(milliseconds: 10));
      }
      await finger.up();
      // The SDK gives 0 below 8 px in the last samples.
      expect(log, ['start', 'end 12 at 100']);
    });
  });

  testWidgets('a drag of a finger starts after 8 px, and of a mouse after 4 px', (tester) async {
    for (final (kind, slop) in [
      (PointerDeviceKind.touch, 8.0),
      (PointerDeviceKind.stylus, 8.0),
      (PointerDeviceKind.mouse, 4.0),
    ]) {
      final log = <String>[];
      await tester.pumpMono(_Box(key: ValueKey(kind), log: log));
      final pointer = await tester.startGesture(tester.getCenter(box), kind: kind);
      await pointer.moveBy(Offset(slop - 0.5, 0));
      expect(log, isEmpty, reason: '$kind: a press is not a drag');
      await pointer.moveBy(const Offset(0.5, 0));
      expect(log, ['start'], reason: '$kind');
      await pointer.moveBy(const Offset(-30, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await pointer.up();
      expect(log.last, 'end -30 at 0', reason: 'The slop does not count');
    }
  });

  testWidgets('a drag of a sheet with a mouse starts after 8 px', (tester) async {
    final log = <String>[];
    await tester.pumpMono(_Box(axis: Axis.vertical, log: log));
    final mouse = await tester.startGesture(tester.getCenter(box), kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(0, 7));
    expect(log, isEmpty);
    await mouse.moveBy(const Offset(0, 1));
    expect(log, ['start']);
    await mouse.up();
  });

  testWidgets('a drag locks to the axis of the larger movement', (tester) async {
    for (final axis in Axis.values) {
      Offset move(double own, double other) => axis == Axis.horizontal ? Offset(own, other) : Offset(other, own);
      final log = <String>[];
      await tester.pumpMono(_Box(key: ValueKey(axis), axis: axis, log: log));
      var finger = await tester.startGesture(tester.getCenter(box));
      await finger.moveBy(move(8, 9));
      await finger.moveBy(move(60, 0));
      await finger.up();
      expect(log, isEmpty, reason: '$axis: the first movement is on the other axis');
      finger = await tester.startGesture(tester.getCenter(box));
      await finger.moveBy(move(9, 8));
      await finger.moveBy(move(0, 60));
      await finger.up();
      expect(log.first, 'start', reason: '$axis');
    }
  });

  testWidgets('in a list, a scroll wins for a vertical movement and the drag for a horizontal one', (tester) async {
    final log = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          _Box(log: log),
          const SizedBox(height: 2000),
        ],
      ),
    );
    Future<void> move(Offset step) async {
      final finger = await tester.startGesture(tester.getCenter(box));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(step);
      }
      await tester.pump(const Duration(milliseconds: 50));
      await finger.up();
      await tester.pumpAndSettle();
    }

    await move(const Offset(5, 4));
    expect(scroll.offset, 0);
    expect(log.first, 'start');
    log.clear();
    await move(const Offset(4, -5));
    expect(log, isEmpty);
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('a second finger changes nothing, also in a list', (tester) async {
    final log = <String>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpMono(
      ListView(
        controller: scroll,
        children: [
          _Box(log: log),
          const SizedBox(height: 2000),
        ],
      ),
    );
    final first = await tester.startGesture(tester.getCenter(box), pointer: 7);
    await first.moveBy(const Offset(10, 0));
    final second = await tester.startGesture(tester.getCenter(box) + const Offset(80, 0), pointer: 8);
    await second.moveBy(const Offset(-20, -60));
    await second.moveBy(const Offset(-20, -60));
    await first.moveBy(const Offset(25, 0));
    await second.up();
    await first.moveBy(const Offset(25, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await first.up();
    expect(log, ['start', 'end 50 at 0']);
    expect(scroll.offset, 0);
    // The next drag operates again.
    log.clear();
    final next = await tester.startGesture(tester.getCenter(box), pointer: 9);
    await next.moveBy(const Offset(10, 0));
    await next.up();
    expect(log.first, 'start');
  });

  testWidgets('a cancel of the system is not a release', (tester) async {
    final log = <String>[];
    await tester.pumpMono(_Box(log: log));
    final finger = await tester.startGesture(tester.getCenter(box));
    await finger.moveBy(const Offset(40, 0));
    await finger.cancel();
    expect(log, ['start', 'cancelled']);
    log.clear();
    await tester.drag(box, const Offset(40, 0));
    expect(log.last, startsWith('end'), reason: 'The next drag is not cancelled');
  });

  testWidgets('a scroll with a trackpad is not a drag', (tester) async {
    final log = <String>[];
    await tester.pumpMono(_Box(log: log));
    final trackpad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await trackpad.panZoomStart(tester.getCenter(box));
    await trackpad.panZoomUpdate(tester.getCenter(box), pan: const Offset(60, 0));
    await trackpad.panZoomEnd();
    expect(log, isEmpty);
  });
}
