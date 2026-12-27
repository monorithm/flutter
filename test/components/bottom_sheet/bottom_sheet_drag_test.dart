import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_frame.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_header.dart';

import '../../common/common_tests.dart';
import 'sheet_tester.dart';

const Offset onHandle = Offset(195, 844 - half + 10);
const Offset onContent = Offset(100, 844 - half + 200);

double rowTop(WidgetTester tester, [int row = 1]) => tester.getTopLeft(find.text('Row $row')).dy;

double scrolled(WidgetTester tester) => tester.engine.content!.scrolled;

Future<void> toFull(WidgetTester tester) async {
  tester.engine.goTo(MonoSheetSnap.full);
  await tester.pumpAndSettle();
  expect(tester.sheetX, full);
}

void main() {
  group('the area and the start', () {
    testWidgets('bottom-sheet/drag-area: a drag on the handle and on the header moves the sheet at each snap point', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      for (final x in [half, full]) {
        for (final place in [
          Offset(195, 844 - x + 10),
          Offset(20, 844 - x + 4),
          Offset(30, 844 - x + 40),
          Offset(250, 844 - x + 60),
        ]) {
          final finger = await tester.dragBy(place, [8, 20], ends: false);
          expect(tester.sheetX, x - 20, reason: '$place');
          await tester.pump(const Duration(milliseconds: 60));
          await finger.up();
          await tester.pumpAndSettle();
          expect(tester.sheetX, x);
        }
        await toFull(tester);
      }
    });

    testWidgets('bottom-sheet/slop: a drag starts after 8 px, and a shorter move is a tap', (tester) async {
      for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
        final rows = <int>[];
        final moments = await tester.openSheet(SheetOpener(child: Rows(onPressed: rows.add)));
        final finger = await tester.startGesture(tester.getCenter(find.text('Row 2')), kind: kind);
        await finger.moveBy(const Offset(0, 7));
        expect(tester.sheetX, half);
        await finger.up();
        expect(rows, [2]);
        expect(namesOf(moments), isEmpty);
        await tester.dragBy(tester.getCenter(find.text('Row 2')), [7, 2, 3]);
        await tester.pumpAndSettle();
        expect(rows, [2], reason: 'A drag presses nothing');
        expect(namesOf(moments), ['dragStart', 'snap']);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('bottom-sheet/axis-lock: a move that is more horizontal does not move the sheet', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      for (final place in [onHandle, onContent]) {
        final finger = await tester.startGesture(place);
        await finger.moveBy(const Offset(10, 9));
        await finger.moveBy(const Offset(0, 100));
        expect(tester.sheetX, half);
        await finger.up();
        await tester.pumpAndSettle();
      }
      expect(moments, isEmpty);
      final finger = await tester.startGesture(onContent);
      await finger.moveBy(const Offset(9, 10));
      await finger.moveBy(const Offset(100, 10));
      expect(tester.sheetX, half - 12);
      await finger.up();
    });

    testWidgets('bottom-sheet/tracking: the sheet moves the distance of the finger, less the 8 px of the slop', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      final finger = await tester.startGesture(onHandle);
      // A fast finger: the first event is past the slop.
      await finger.moveBy(const Offset(0, -28));
      expect(tester.sheetX, half + 20);
      await finger.moveBy(const Offset(0, -33.5));
      expect(tester.sheetX, half + 53.5);
      expect(tester.getTopLeft(find.byType(SheetFrame)).dy, 0);
      await tester.pump();
      expect(rowTop(tester), 844 - half - 53.5 + headerHeight + spaceAbove);
      await finger.moveBy(const Offset(0, 73.5));
      expect(tester.sheetX, half - 20);
      await finger.up();
    });

    testWidgets('bottom-sheet/tracking: a new snap point of the app wins, and the sheet does not go up and down', (
      tester,
    ) async {
      Widget results(MonoSheetSnap snap) =>
          MonoPersistentSheet(title: 'Results', snap: snap, content: const Rows(), child: const SizedBox());
      await tester.pumpMono(results(MonoSheetSnap.half));
      final finger = await tester.dragBy(onHandle, [-8, -50], ends: false, pause: false);
      expect(tester.sheetX, half + 50);
      await tester.pumpMono(results(MonoSheetSnap.peek), settle: false);
      var before = tester.sheetX;
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(0, -5));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.sheetX, lessThan(before));
        before = tester.sheetX;
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.sheetX, 140);
    });

    testWidgets('bottom-sheet/tracking: a finger whose drag ended does not move the sheet of a new finger', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      final first = await tester.dragBy(onHandle, [-8, -50], ends: false, pause: false);
      tester.engine.goTo(MonoSheetSnap.half);
      await tester.pumpAndSettle();
      final second = await tester.dragBy(onContent, [-8, -30], ends: false, pause: false);
      expect(tester.sheetX, half + 30);
      await first.moveBy(const Offset(0, -90));
      expect(tester.sheetX, half + 30);
      await first.up();
      await second.moveBy(const Offset(0, -10));
      expect(tester.sheetX, half + 40);
      await second.up();
      await tester.pumpAndSettle();
      expect(tester.sheetX, anyOf(half, full));
    });

    testWidgets('bottom-sheet/tracking: a new height of the content does not move the sheet away from the finger', (
      tester,
    ) async {
      final rows = ValueNotifier(12);
      addTearDown(rows.dispose);
      await tester.openSheet(
        SheetOpener(
          initialSnap: MonoSheetSnap.full,
          child: ValueListenableBuilder(
            valueListenable: rows,
            builder: (_, count, _) => Rows(count: count),
          ),
        ),
      );
      final low = tester.sheetX;
      final place = Offset(195, 844 - low + 10);
      // Past Full, the finger is farther than the sheet.
      final finger = await tester.dragBy(place, [-8, -60], ends: false, pause: false);
      expect(tester.sheetX, low + 20);
      rows.value = 40;
      await tester.pump();
      await finger.moveBy(const Offset(0, -3));
      expect(tester.sheetX, low + 23);
      await finger.cancel();
      rows.value = 12;
      await tester.pumpAndSettle();
      expect(tester.sheetX, low);
      // The finger is down, and it did not move yet.
      final second = await tester.startGesture(place);
      rows.value = 13;
      await tester.pumpAndSettle();
      expect(tester.sheetX, low + 50);
      await second.moveBy(const Offset(0, 8));
      await second.moveBy(const Offset(0, 10));
      expect(tester.sheetX, low + 40);
      await second.up();
    });

    testWidgets('a second finger changes nothing', (tester) async {
      await tester.openSheet(const SheetOpener());
      final first = await tester.dragBy(onHandle, [8, 20], ends: false, pause: false);
      final second = await tester.dragBy(onContent, [8, 90], ends: false, pause: false);
      expect(tester.sheetX, half - 20);
      await second.up();
      expect(tester.sheetX, half - 20);
      await first.moveBy(const Offset(0, 5));
      expect(tester.sheetX, half - 25);
      await tester.pump(const Duration(milliseconds: 60));
      await first.up();
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
    });
  });

  group('the release', () {
    testWidgets('bottom-sheet/snap-only: a release goes to a snap point', (tester) async {
      await tester.openSheet(const SheetOpener());
      expect(tester.sheetX, half);
      for (final (distance, end) in [(-190.0, half), (-220.0, full), (190.0, full), (220.0, half), (90.0, half)]) {
        final place = Offset(195, 844 - tester.sheetX + 10);
        await tester.dragBy(place, [distance.sign * 8, distance]);
        await tester.pumpAndSettle();
        expect(tester.sheetX, end, reason: 'after $distance');
      }
    });

    testWidgets(
      'bottom-sheet/gestures: a drag or a fling up from Half goes to Full, and down goes to Half and closes',
      (tester) async {
        final snaps = <MonoSheetSnap>[];
        await tester.openSheet(SheetOpener(onSnapChanged: snaps.add));
        await tester.flingFrom(onContent, const Offset(0, -60), 900);
        await tester.pumpAndSettle();
        expect(tester.sheetX, full);
        await tester.flingFrom(const Offset(195, 26), const Offset(0, 60), 900);
        await tester.pumpAndSettle();
        expect(tester.sheetX, half);
        expect(snaps, [MonoSheetSnap.full, MonoSheetSnap.half]);
        await tester.flingFrom(onContent, const Offset(0, 60), 900);
        await tester.pumpAndSettle();
        expect(find.byType(SheetFrame), findsNothing);
      },
    );

    testWidgets('bottom-sheet/velocity: a pause of 40 ms before the release gives a velocity of 0', (tester) async {
      await tester.openSheet(const SheetOpener());
      await tester.dragBy(onHandle, [-8, -20, -20, -20], pause: false);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full, reason: '2 px/ms is a fling');
      tester.engine.goTo(MonoSheetSnap.half);
      await tester.pumpAndSettle();
      await tester.dragBy(onHandle, [-8, -20, -20, -20]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
    });

    testWidgets('bottom-sheet/release: spring-sheet starts with the velocity of the finger', (tester) async {
      await tester.openSheet(const SheetOpener());
      await tester.dragBy(onHandle, [-8, -10, -10, -10, -10], pause: false);
      final start = tester.sheetX;
      expect(start, half + 40);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      // 1 px/ms, and the spring adds 400 * 366 px/s^2.
      expect(tester.sheetX - start, inInclusiveRange(13, 18));
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
    });

    testWidgets('bottom-sheet/rubber-band: past Full, the sheet moves one third of the distance and comes back', (
      tester,
    ) async {
      final moments = await tester.openSheet(const SheetOpener());
      await toFull(tester);
      moments.clear();
      final finger = await tester.dragBy(const Offset(195, 26), [-8, -10, -11, -9], ends: false, pause: false);
      expect(tester.sheetX, full + 10);
      // The footer and the surface stay at the bottom edge.
      await finger.up(timeStamp: const Duration(milliseconds: 41));
      final start = tester.sheetX;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 5));
      // One third of 1 px/ms.
      expect(tester.sheetX - start, inInclusiveRange(0.5, 1.8));
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      expect(namesOf(moments), ['dragStart', 'snap']);
    });

    testWidgets('bottom-sheet/cancel: a cancel takes the sheet back to its snap point with no moment snap', (
      tester,
    ) async {
      final snaps = <MonoSheetSnap>[];
      final moments = await tester.openSheet(SheetOpener(onSnapChanged: snaps.add));
      final finger = await tester.dragBy(onHandle, [-8, -250], ends: false);
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      expect(namesOf(moments), ['dragStart']);
      expect(snaps, isEmpty);
    });

    testWidgets('bottom-sheet/catch: a touch stops the motion, and the user can drag again', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      await tester.flingFrom(onHandle, const Offset(0, -60), 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final x = tester.sheetX;
      expect(x, inExclusiveRange(half + 60, full - 20));
      final finger = await tester.startGesture(Offset(100, 844 - x + 100));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.sheetX, x);
      await finger.moveBy(const Offset(0, 8));
      await finger.moveBy(const Offset(0, 40));
      expect(tester.sheetX, x - 40);
      await tester.pump(const Duration(milliseconds: 60));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.sheetX, anyOf(half, full));
      expect(namesOf(moments), ['dragStart', 'dragStart', 'snap']);
    });

    testWidgets('bottom-sheet/catch: a tap that stops the motion lets the sheet go to a snap point', (tester) async {
      await tester.openSheet(const SheetOpener());
      await tester.flingFrom(onHandle, const Offset(0, -60), 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(Offset(100, 844 - tester.sheetX + 100));
      await tester.pumpAndSettle();
      expect(tester.sheetX, anyOf(half, full));
    });

    testWidgets('bottom-sheet/catch: a touch past Full, or below Peek, keeps the sheet where it is', (tester) async {
      Future<void> examine(Offset finger, double distance, Matcher isPast) async {
        await tester.dragBy(finger, [distance.sign * 8, distance]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 30));
        final caught = tester.sheetX;
        expect(caught, isPast);
        final second = await tester.startGesture(Offset(100, 844 - caught + 40));
        expect(tester.engine.isBusy, isFalse);
        await second.moveBy(const Offset(0, 8));
        expect(tester.sheetX, closeTo(caught, 0.001));
        await second.moveBy(const Offset(0, 3));
        expect(tester.sheetX, closeTo(caught - 1, 0.001), reason: 'bottom-sheet/rubber-band: one third');
        await second.up();
        await tester.pumpAndSettle();
      }

      await tester.openSheet(const SheetOpener(initialSnap: MonoSheetSnap.full));
      await examine(const Offset(195, 26), -30, greaterThan(full + 4));
      expect(tester.sheetX, full);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMono(
        const MonoPersistentSheet(
          title: 'Results',
          initialSnap: MonoSheetSnap.peek,
          content: Rows(),
          child: SizedBox(),
        ),
      );
      await examine(const Offset(195, 844 - 130), 90, lessThan(130));
      expect(tester.sheetX, 140);
    });

    testWidgets('bottom-sheet/moment-open-close: with reduced motion, a touch in the exit gives one moment close', (
      tester,
    ) async {
      final moments = await tester.openSheet(const SheetOpener(), around: const Around(reducedMotion: true));
      await tester.dragBy(onHandle, [8, 250]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final finger = await tester.startGesture(const Offset(195, 844 - 60));
      await finger.up();
      await tester.pumpAndSettle();
      expect(namesOf(moments).where((name) => name == 'close'), hasLength(1));
      expect(find.byType(SheetFrame), findsNothing);
    });

    testWidgets('bottom-sheet/catch: with reduced motion, a drag in the exit stops the fade, and the sheet stays', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener(), around: const Around(reducedMotion: true));
      await tester.dragBy(onHandle, [8, 250]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.sheetOpacity, lessThan(1));
      final finger = await tester.startGesture(const Offset(195, 844 - 60));
      await finger.moveBy(const Offset(0, -8));
      await finger.moveBy(const Offset(0, -240));
      expect((tester.sheetOpacity, tester.sheetX), (1, half - 10));
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      expect(tester.engine.isClosing, isFalse);
    });

    testWidgets('bottom-sheet/release-reduced: with reduced motion, the sheet goes to its snap point immediately', (
      tester,
    ) async {
      final moments = await tester.openSheet(const SheetOpener(), around: const Around(reducedMotion: true));
      final finger = await tester.dragBy(onHandle, [-8, -300], ends: false);
      expect(tester.sheetX, half + 300, reason: 'bottom-sheet/motion-reduced: the drag follows the finger');
      await finger.up();
      expect(tester.sheetX, full);
      expect(namesOf(moments), ['dragStart', 'snap'], reason: 'bottom-sheet/moment-snap-other: at the release');
    });
  });

  group('the content', () {
    testWidgets(
      'bottom-sheet/scroll-at-full, bottom-sheet/handoff: below Full, a drag on the content moves the sheet',
      (tester) async {
        await tester.openSheet(const SheetOpener());
        final finger = await tester.dragBy(onContent, [-8, -100], ends: false, pause: false);
        expect(tester.sheetX, half + 100);
        expect(scrolled(tester), 0);
        // At Full, the same gesture scrolls the content.
        await finger.moveBy(const Offset(0, -full + half + 100 - 30));
        expect(tester.sheetX, full);
        expect(scrolled(tester), 30);
        await finger.moveBy(const Offset(0, -20));
        expect(tester.sheetX, full);
        expect(scrolled(tester), 50);
        await finger.moveBy(const Offset(0, 80));
        expect(scrolled(tester), 0);
        expect(tester.sheetX, full - 30);
        await finger.up();
      },
    );

    testWidgets('bottom-sheet/handoff-top: at Full and at the top, up scrolls and down moves the sheet', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      await toFull(tester);
      await tester.dragBy(onContent, [-8, -100]);
      await tester.pumpAndSettle();
      expect(scrolled(tester), 100);
      expect(tester.sheetX, full);
      await tester.dragBy(onContent, [8, 100]);
      await tester.pumpAndSettle();
      expect(scrolled(tester), 0);
      final finger = await tester.dragBy(onContent, [8, 100], ends: false);
      expect(scrolled(tester), 0);
      expect(tester.sheetX, full - 100);
      await finger.moveBy(const Offset(0, 430));
      await tester.pump(const Duration(milliseconds: 60));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.byType(SheetFrame), findsNothing);
    });

    testWidgets('bottom-sheet/handoff-scrolled: down first scrolls to the top, then the sheet moves', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      await toFull(tester);
      await tester.dragBy(onContent, [-8, -100]);
      await tester.pumpAndSettle();
      moments.clear();
      final finger = await tester.dragBy(onContent, [8, 90], ends: false);
      expect((scrolled(tester), tester.sheetX), (10, full));
      expect(moments, isEmpty, reason: 'bottom-sheet/moment-drag-start: after a scroll, it waits for the sheet');
      await finger.moveBy(const Offset(0, 30));
      expect((scrolled(tester), tester.sheetX), (0, full - 20));
      expect(namesOf(moments), ['dragStart']);
      await finger.up();
    });

    testWidgets('bottom-sheet/handoff: the app moves the sheet during a scroll, and the content takes a press later', (
      tester,
    ) async {
      final rows = <int>[];
      await tester.openSheet(SheetOpener(child: Rows(onPressed: rows.add)));
      await toFull(tester);
      final finger = await tester.dragBy(onContent, [-8, -100], ends: false);
      expect(scrolled(tester), 100);
      tester.engine.goTo(MonoSheetSnap.half);
      await tester.pumpAndSettle();
      await finger.up();
      await tester.tap(find.text('Row 4'));
      expect(rows, [4]);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        'bottom-sheet/content-fling: a fling stops at the top of the content and does not move the sheet (${platform.name})',
        (tester) async {
          await tester.openSheet(const SheetOpener());
          await toFull(tester);
          await tester.flingFrom(const Offset(100, 700), const Offset(0, -300), 2000);
          await tester.pumpAndSettle();
          final far = scrolled(tester);
          expect(far, greaterThan(500));
          await tester.flingFrom(const Offset(100, 300), const Offset(0, 200), 8000);
          var isBelow = false;
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            if (scrolled(tester) < 0) isBelow = true;
            expect(tester.sheetX, full);
          }
          expect(scrolled(tester), 0);
          expect(isBelow, isFalse, reason: 'It stops, with no bounce');
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }

    testWidgets('a touch stops a fling of the content', (tester) async {
      await tester.openSheet(const SheetOpener());
      await toFull(tester);
      await tester.flingFrom(const Offset(100, 700), const Offset(0, -200), 2000);
      await tester.pump(const Duration(milliseconds: 50));
      final finger = await tester.startGesture(onContent);
      final now = scrolled(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(scrolled(tester), now);
      await finger.up();
    });

    testWidgets('bottom-sheet/carousel: a carousel in the content takes a horizontal drag of 8 px', (tester) async {
      final carousel = ScrollController();
      addTearDown(carousel.dispose);
      await tester.openSheet(
        SheetOpener(
          child: SizedBox(
            height: 800,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              controller: carousel,
              itemExtent: 100,
              itemBuilder: (context, index) => Text('Photo $index'),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(onContent);
      await finger.moveBy(const Offset(-9, 4));
      await finger.moveBy(const Offset(-50, 30));
      expect(carousel.offset, greaterThan(40));
      expect(tester.sheetX, half);
      await finger.up();
      await tester.pumpAndSettle();
      await tester.dragBy(onContent, [-8, -300]);
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
    });

    testWidgets('bottom-sheet/wheel: at Half, a wheel moves the sheet to Full. At Full, the content scrolls', (
      tester,
    ) async {
      await tester.openSheet(const SheetOpener());
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(onContent);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -40)));
      await tester.pumpAndSettle();
      expect(tester.sheetX, half);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
      expect(scrolled(tester), 0);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
      await tester.pumpAndSettle();
      expect((tester.sheetX, scrolled(tester)), (full, 40));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -90)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -90)));
      await tester.pumpAndSettle();
      expect((tester.sheetX, scrolled(tester)), (full, 0));
    });

    testWidgets('bottom-sheet/wheel: two fingers on a trackpad do the same', (tester) async {
      await tester.openSheet(const SheetOpener());
      Future<void> scroll(double distance) async {
        final fingers = await tester.createGesture(kind: PointerDeviceKind.trackpad);
        await fingers.panZoomStart(onContent);
        await fingers.panZoomUpdate(onContent, pan: Offset(0, distance / 2));
        await fingers.panZoomUpdate(onContent, pan: Offset(0, distance));
        await tester.pump(const Duration(milliseconds: 100));
        await fingers.panZoomEnd();
        await tester.pumpAndSettle();
      }

      await scroll(60);
      expect(tester.sheetX, half);
      await scroll(-60);
      expect(tester.sheetX, full);
      await scroll(-200);
      expect(scrolled(tester), greaterThan(80));
      expect(tester.sheetX, full);
    });

    testWidgets('a drag on a text field does not move the sheet, and it scrolls a long content', (tester) async {
      await tester.openSheet(const SheetOpener(child: Column(children: [SampleField(), Rows()])));
      final field = tester.getCenter(find.byType(EditableText));
      final finger = await tester.dragBy(field, [8, 60], ends: false);
      expect(tester.sheetX, half);
      await finger.up();
      await toFull(tester);
      await tester.dragBy(tester.getCenter(find.byType(EditableText)), [-8, -60]);
      await tester.pumpAndSettle();
      expect((tester.sheetX, scrolled(tester)), (full, 60));
    });

    testWidgets('a lazy list has its own scroll view, and the sheet knows its height', (tester) async {
      Widget list(int count) => SheetOpener(
        scrolls: false,
        child: ListView.builder(
          itemCount: count,
          itemExtent: 50,
          itemBuilder: (context, index) => Text('Row ${index + 1}'),
        ),
      );
      await tester.openSheet(list(1000));
      expect(tester.sheetX, half);
      await tester.dragBy(onContent, [-8, -full + half - 70]);
      await tester.pumpAndSettle();
      expect((tester.sheetX, scrolled(tester)), (full, 70));
      expect(find.text('Row 100'), findsNothing);
      await tester.systemBack();
      await tester.pumpAndSettle();
      await tester.openSheet(list(3));
      expect(tester.sheetX, headerHeight + 150);
      expect(tester.engine.points, hasLength(1));
    });
  });

  group('a content with more than one list', () {
    double top(WidgetTester tester, String name) => tester.getTopLeft(find.text(name, skipOffstage: false)).dy;

    Widget list(String name, {int count = 30, Widget? first}) => ListView(
      children: [
        ?first,
        for (var i = 1; i <= count; i++) SizedBox(height: 50, child: Text('$name $i')),
      ],
    );

    testWidgets('bottom-sheet/scroll-at-full: a drag scrolls the list in view, and not the list of a different tab', (
      tester,
    ) async {
      final selected = ValueNotifier(0);
      addTearDown(selected.dispose);
      await tester.openSheet(
        SheetOpener(
          scrolls: false,
          initialSnap: MonoSheetSnap.full,
          child: Column(
            children: [
              const SizedBox(height: 40, child: Text('Tabs')),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: selected,
                  builder: (_, index, _) =>
                      IndexedStack(index: index, children: [list('First'), list('Second'), list('Third', count: 3)]),
                ),
              ),
            ],
          ),
        ),
      );
      expect(tester.sheetX, full);
      for (final name in ['First', 'Second']) {
        selected.value = name == 'First' ? 0 : 1;
        await tester.pumpAndSettle();
        final before = {
          for (final name in ['First', 'Second']) name: top(tester, '$name 5'),
        };
        await tester.dragBy(onContent, [-8, -100]);
        await tester.pumpAndSettle();
        // Also from a place with no list.
        await tester.dragBy(tester.getCenter(find.text('Tabs')), [-8, -50]);
        await tester.pumpAndSettle();
        expect(top(tester, '$name 5'), before[name]! - 150);
        final other = name == 'First' ? 'Second' : 'First';
        expect(top(tester, '$other 5'), before[other]);
      }
      // The sheet has the height of the list in view and of the part above it.
      selected.value = 2;
      await tester.pumpAndSettle();
      expect(tester.engine.points, hasLength(1));
      expect(tester.sheetX, headerHeight + 40 + 150);
      selected.value = 0;
      await tester.pumpAndSettle();
      expect(tester.sheetX, full);
    });

    testWidgets('bottom-sheet/focus-field: two lists next to each other, and the keyboard opens', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final opener = SheetOpener(
        scrolls: false,
        child: Row(
          children: [
            Expanded(child: list('Left')),
            Expanded(
              child: ListView(
                children: [
                  const Rows(count: 8),
                  SampleField(focusNode: node),
                  const Rows(count: 8),
                ],
              ),
            ),
          ],
        ),
      );
      await tester.openSheet(opener);
      node.requestFocus();
      await tester.pumpMono(opener, around: const Around(keyboard: 336));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final header = tester.getRect(find.byType(SheetHeader));
      expect(tester.getCenter(find.byType(EditableText)).dy, closeTo((header.bottom + 844 - 336) / 2, 1));
      expect(top(tester, 'Left 1'), header.bottom);
      // Each list scrolls below its finger.
      final before = top(tester, 'Left 1');
      await tester.dragBy(const Offset(50, 400), [-8, -60]);
      await tester.pumpAndSettle();
      expect(top(tester, 'Left 1'), before - 60);
      expect(tester.takeException(), isNull);
    });
  });

  group('the moments', () {
    testWidgets('bottom-sheet/moment-drag-start: at the first move past the slop, and not for a tap', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      await tester.tapAt(onContent);
      expect(moments, isEmpty);
      final finger = await tester.startGesture(onHandle);
      await finger.moveBy(const Offset(0, 7));
      expect(moments, isEmpty);
      await finger.moveBy(const Offset(0, 1));
      expect(namesOf(moments), ['dragStart']);
      await finger.moveBy(const Offset(0, 20));
      expect(namesOf(moments), ['dragStart']);
      await finger.up();
    });

    testWidgets('bottom-sheet/moment-threshold: on below the close line, off above it', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      final finger = await tester.dragBy(onHandle, [8, 105], ends: false);
      expect(namesOf(moments), ['dragStart']);
      await finger.moveBy(const Offset(0, 1));
      expect(namesOf(moments).last, 'threshold on');
      await finger.moveBy(const Offset(0, 40));
      await finger.moveBy(const Offset(0, -60));
      expect(namesOf(moments), ['dragStart', 'threshold on', 'threshold off']);
      await finger.moveBy(const Offset(0, 60));
      expect(namesOf(moments).last, 'threshold on');
      await tester.pump(const Duration(milliseconds: 60));
      await finger.up();
      expect(namesOf(moments), ['dragStart', 'threshold on', 'threshold off', 'threshold on', 'close']);
      await tester.pumpAndSettle();
      expect(find.byType(SheetFrame), findsNothing);
      expect(namesOf(moments), hasLength(5), reason: 'bottom-sheet/moment-open-close: close one time, and no snap');
    });

    testWidgets('bottom-sheet/moment-snap: snap comes at the contact, not at the settle time', (tester) async {
      final moments = await tester.openSheet(const SheetOpener());
      final finger = await tester.dragBy(onHandle, [-8, -100], ends: false);
      await finger.up();
      expect(namesOf(moments), ['dragStart']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 331));
      expect(namesOf(moments), ['dragStart']);
      expect(tester.sheetX, isNot(half));
      await tester.pump(const Duration(milliseconds: 4));
      expect(namesOf(moments), ['dragStart', 'snap']);
      expect(tester.sheetX, isNot(half), reason: 'The spring did not stop yet');
      await tester.pumpAndSettle();
      expect(namesOf(moments), ['dragStart', 'snap']);
    });
  });

  testWidgets('the sheet goes away in the middle of a drag and in the middle of a motion', (tester) async {
    await tester.openSheet(const SheetOpener());
    await tester.dragBy(onHandle, [8, 30], ends: false);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(find.byType(SheetFrame), findsNothing);
    await tester.openSheet(const SheetOpener());
    await tester.flingFrom(onHandle, const Offset(0, -60), 900);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
