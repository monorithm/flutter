import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/gallery/gallery.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';

import '../../common/common_tests.dart';
import 'gallery_samples.dart';

void main() {
  makePhotos();

  testWidgets('gallery/viewer: a press on the photo or on the action shows the complete photo', (tester) async {
    await tester.pumpMono(
      gallery(photos(3), initialIndex: 1),
      around: const Around(size: narrow, brightness: Brightness.light),
    );
    await openViewer(tester);
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
    expect(tester.getSize(viewer), narrow);
    expect(tester.monoAt(find.descendant(of: viewer, matching: stage)).brightness, Brightness.dark);
    final image = find.descendant(of: stage, matching: find.byType(RawImage)).first;
    expect(tester.widget<RawImage>(image).fit, BoxFit.contain);
    expect(tester.semanticsOf(viewer).label, 'Travel bag');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: wide));
    await tester.tap(media('Open the full-screen viewer'));
    await tester.pumpAndSettle();
    expect(viewer, findsOne);
  });

  testWidgets('gallery/viewer: two photos with the same image', (tester) async {
    final same = Photo(7);
    await tester.pumpMono(
      gallery([MonoGalleryPhoto(image: same), MonoGalleryPhoto(image: same), MonoGalleryPhoto(image: Photo(8))]),
      around: const Around(size: narrow),
    );
    await openViewer(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pumpAndSettle();
    expect(zoomOf(tester).$1, 1.5);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
    expect(zoomOf(tester).$1, 1, reason: 'It is a different photo');
  });

  testWidgets('gallery/dots: the counter of the viewer shows complete with a large text', (tester) async {
    await tester.pumpMono(
      gallery(photos(200), initialIndex: 199, width: 320),
      around: const Around(size: Windows.narrow, textSize: 2),
    );
    await openViewer(tester);
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('200 / 200'), matching: find.byType(RichText)).last,
    );
    expect(text.didExceedMaxLines, isFalse);
    // Each part of the text is in its box, thus nothing is cut.
    final parts = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 9));
    expect(parts.map((part) => part.right).reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(text.size.width));
    expect(parts.map((part) => part.bottom).reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(text.size.height));
  });

  for (final direction in TextDirection.values) {
    testWidgets('gallery/direction: a screen reader scrolls the photos of the viewer (${direction.name})', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpMono(
        gallery(photos(3), onIndexChanged: changes.add),
        around: Around(size: narrow, direction: direction),
      );
      await openViewer(tester);
      final (next, back) = direction == TextDirection.rtl
          ? (SemanticsAction.scrollRight, SemanticsAction.scrollLeft)
          : (SemanticsAction.scrollLeft, SemanticsAction.scrollRight);
      for (final scroll in [next, next, back]) {
        final row = find.semantics.byAction(scroll).evaluate().single;
        tester.binding.performSemanticsAction(
          SemanticsActionEvent(type: scroll, viewId: tester.view.viewId, nodeId: row.id),
        );
        await tester.pumpAndSettle();
      }
      expect(changes, [1, 2, 1]);
    });
  }

  testWidgets('gallery/close: Escape, Back, and the action close it, and the gallery shows the same photo', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(4)), around: const Around(size: wide));
    Future<void> closes(Future<void> Function() close, String photo) async {
      await tester.tap(media('Open the full-screen viewer'));
      await tester.pumpAndSettle();
      expect(focused(), 'close the viewer');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await close();
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect((counter(tester), focused()), (photo, 'open the viewer'));
    }

    await closes(() => tester.sendKeyEvent(LogicalKeyboardKey.escape), '2 / 4');
    await closes(() => tester.binding.handlePopRoute(), '3 / 4');
    await closes(() => tester.tap(action('Close the full-screen viewer')), '4 / 4');
  });

  testWidgets('gallery/close: a press during the exit does not open the viewer again', (tester) async {
    await tester.pumpMono(gallery(photos(3), width: 390, keeps: true), around: const Around(size: narrow));
    await openViewer(tester);
    // The gallery is at the top of the page, thus the photo is below the action.
    final at = tester.getCenter(action('Close the full-screen viewer'));
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(viewer, findsOne, reason: 'It goes away');
    // The page can build again at this time.
    await tester.pumpMono(
      gallery(photos(4), width: 390, keeps: true),
      around: const Around(size: narrow),
      settle: false,
    );
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(focused(), 'open the viewer');
    // After the exit, it opens again.
    await openViewer(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery/close: the viewer goes away in the middle of each motion and gesture', (tester) async {
    for (final step in ['spring', 'pinch', 'swipe', 'press']) {
      await tester.pumpMono(gallery(photos(3)), around: const Around(size: narrow));
      await openViewer(tester);
      final center = tester.getCenter(stage);
      final fingers = <TestGesture>[];
      switch (step) {
        case 'spring':
          await tester.tap(action('Zoom in'));
          await tester.pump(const Duration(milliseconds: 30));
        case 'pinch':
          fingers.add(await tester.startGesture(center));
          fingers.add(await tester.startGesture(center + const Offset(50, 0)));
          await fingers[1].moveBy(const Offset(50, 0));
        case 'swipe':
          fingers.add(await tester.startGesture(center));
          await fingers[0].moveBy(const Offset(-50, 0));
        case 'press':
          fingers.add(await tester.startGesture(center));
      }
      await tester.pump(const Duration(milliseconds: 16));
      await tester.systemBack();
      await tester.pump(const Duration(milliseconds: 30));
      for (final finger in fingers) {
        await finger.moveBy(const Offset(10, 0));
      }
      await tester.pumpAndSettle();
      for (final finger in fingers) {
        await finger.up();
      }
      await tester.pumpAndSettle();
      expect(viewer, findsNothing, reason: step);
      expect(tester.takeException(), isNull, reason: step);
    }
  });

  testWidgets('gallery/close: the app removes the gallery while the viewer is open', (tester) async {
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: narrow));
    await openViewer(tester);
    await tester.pumpMono(const SizedBox(), around: const Around(size: narrow));
    await tester.fling(stage, const Offset(-150, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('gallery/swipe: in the viewer,', () {
    testWidgets('the system takes the finger away: the row goes back to its photo', (tester) async {
      final changes = <int>[];
      await tester.pumpMono(
        gallery(photos(3), onIndexChanged: changes.add),
        around: const Around(size: narrow),
      );
      await openViewer(tester);
      final finger = await tester.startGesture(tester.getCenter(stage) + const Offset(150, 0));
      await moveBy(tester, {finger: const Offset(-280, 0)});
      expect(placeOf(tester, stage).abs(), greaterThan(0.2), reason: 'The row follows the finger');
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(placeOf(tester, stage), closeTo(0, 0.001));
    });

    testWidgets('a second finger in the middle of a swipe starts a pinch of the same photo', (tester) async {
      final changes = <int>[];
      await tester.pumpMono(
        gallery(photos(3), onIndexChanged: changes.add),
        around: const Around(size: narrow),
      );
      await openViewer(tester);
      final center = tester.getCenter(stage);
      final one = await tester.startGesture(center + const Offset(150, 0));
      await moveBy(tester, {one: const Offset(-260, 0)});
      final two = await tester.startGesture(center + const Offset(-20, 0));
      await moveBy(tester, {two: const Offset(90, 0)});
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(placeOf(tester, stage), closeTo(0, 0.001));
      expect(zoomOf(tester).$1, closeTo(2, 0.01));
    });

    testWidgets('the app removes photos in the frame in which the finger goes away', (tester) async {
      final all = photos(4);
      for (final isCancelled in [false, true]) {
        final list = ValueNotifier(all);
        addTearDown(list.dispose);
        // As in an app, only the gallery gets the new photos, and not the route of the viewer.
        await tester.pumpMono(
          ValueListenableBuilder(
            valueListenable: list,
            builder: (context, photos, _) => gallery(photos, initialIndex: 2, keeps: true),
          ),
          around: const Around(size: narrow),
        );
        await openViewer(tester);
        final finger = await tester.startGesture(tester.getCenter(stage) + const Offset(100, 0));
        await moveBy(tester, {finger: const Offset(-120, 0)});
        isCancelled ? await finger.cancel() : await finger.up();
        list.value = [all[0]];
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'cancelled: $isCancelled');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'cancelled: $isCancelled');
        expect(placeOf(tester, stage), closeTo(0, 0.001));
        expect(photoIn(stage), findsOne);
        await tester.pumpMono(const SizedBox());
      }
    });
  });

  group('gallery/zoom:', () {
    Future<void> show(WidgetTester tester, {Around around = const Around(size: narrow)}) async {
      await tester.pumpMono(gallery(photos(3), initialIndex: 1), around: around);
      await openViewer(tester);
    }

    testWidgets('a double tap changes between the complete photo and 2 times', (tester) async {
      await show(tester);
      final at = tester.getCenter(stage) + const Offset(60, 40);
      await doubleTap(tester, at);
      expect(zoomOf(tester), (2.0, const Offset(-60, -40)), reason: 'The part below the finger stays');
      await tester.pump(const Duration(milliseconds: 400));
      await doubleTap(tester, at);
      expect(zoomOf(tester), (1, Offset.zero));
      // Two slow taps, and two taps at different places.
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(at - const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1);
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('the tap that opens the viewer is the first tap of a double tap', (tester) async {
      await tester.pumpMono(gallery(photos(3)), around: const Around(size: narrow));
      final at = tester.getCenter(frame);
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 2);
    });

    testWidgets('a pinch zooms from 1 to 4 times, and it does not show the next photo', (tester) async {
      await show(tester);
      final center = tester.getCenter(stage);
      final one = await tester.startGesture(center - const Offset(40, 0));
      final two = await tester.startGesture(center + const Offset(40, 0));
      for (var i = 0; i < 10; i++) {
        await one.moveBy(const Offset(-4, 0));
        await two.moveBy(const Offset(4, 0));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(zoomOf(tester).$1, closeTo(2, 0.001));
      await one.up();
      // One finger stays: it moves the photo, and nothing jumps.
      final before = zoomOf(tester).$2;
      await two.moveBy(const Offset(-30, 0));
      await tester.pump();
      expect(zoomOf(tester).$2.dx, closeTo(before.dx - 30, 0.001));
      await two.up();
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
      expect(zoomOf(tester).$1, closeTo(2, 0.001));
    });

    for (final zoomed in [false, true]) {
      testWidgets('a pinch below 1, and the fingers go up one after the other (from ${zoomed ? 2 : 1})', (
        tester,
      ) async {
        await show(tester);
        final center = tester.getCenter(stage);
        if (zoomed) await doubleTap(tester, center);
        await tester.pump(const Duration(milliseconds: 400));
        final one = await tester.startGesture(center - const Offset(120, 0));
        final two = await tester.startGesture(center + const Offset(120, 0));
        await moveBy(tester, {one: const Offset(90, 0), two: const Offset(-90, 0)});
        expect(zoomOf(tester).$1, lessThan(1));
        await one.up();
        await tester.pump(const Duration(milliseconds: 16));
        await two.up();
        await tester.pumpAndSettle();
        expect(zoomOf(tester), (1, Offset.zero));
        // The next gestures operate.
        await doubleTap(tester, center);
        expect(zoomOf(tester).$1, 2);
        await tester.pump(const Duration(milliseconds: 400));
        await doubleTap(tester, center);
        await tester.fling(stage, const Offset(-150, 0), 1000);
        await tester.pumpAndSettle();
        expect(find.descendant(of: viewer, matching: find.text('3 / 3')), findsOne);
      });
    }

    testWidgets('the first finger moves up or down before the second one comes', (tester) async {
      for (final drift in [10.0, 45.0]) {
        await show(tester);
        final center = tester.getCenter(stage);
        final one = await tester.startGesture(center - const Offset(0, 40));
        await one.moveBy(Offset(0, -drift));
        // It moves to the side after that: it is not a swipe.
        await one.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 60));
        expect(placeOf(tester, stage), 0);
        final two = await tester.startGesture(center + const Offset(0, 40));
        await moveBy(tester, {one: const Offset(0, -80), two: const Offset(0, 80)});
        final now = zoomOf(tester).$1;
        expect(now, greaterThan(1.5), reason: 'after $drift px');
        await one.up();
        await two.up();
        await tester.pumpAndSettle();
        expect(zoomOf(tester).$1, closeTo(now, 0.001), reason: 'after $drift px');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      // With no second finger, the movement does nothing.
      await show(tester);
      await tester.drag(stage, const Offset(5, 200));
      await tester.pumpAndSettle();
      expect((zoomOf(tester), viewer.evaluate().length), ((1.0, Offset.zero), 1));
    });

    testWidgets('a third finger does not end or change a pinch', (tester) async {
      await show(tester);
      final center = tester.getCenter(stage);
      final one = await tester.startGesture(center - const Offset(40, 0));
      final two = await tester.startGesture(center + const Offset(40, 0));
      await two.moveBy(const Offset(40, 0));
      final three = await tester.startGesture(center + const Offset(0, 100));
      await three.moveBy(const Offset(0, 80));
      await two.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(zoomOf(tester).$1, closeTo(2, 0.01));
      await one.up();
      await three.up();
      await two.up();
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, closeTo(2, 0.01));
    });

    for (final together in [true, false]) {
      testWidgets('a pinch past 4 times keeps the part of the photo below the fingers, and they go up '
          '${together ? 'together' : 'one after the other'}', (tester) async {
        await show(tester);
        final center = tester.getCenter(stage);
        final at = center + const Offset(80, 0);
        final one = await tester.startGesture(at - const Offset(0, 25));
        final two = await tester.startGesture(at + const Offset(0, 25));
        await moveBy(tester, {one: const Offset(0, -125), two: const Offset(0, 125)});
        // The part that was 80 px from the center is still below the fingers.
        final (scale, move) = zoomOf(tester);
        expect(scale, closeTo(4 + 2 / 3, 0.001));
        expect(move.dx, closeTo(80 - 80 * scale, 0.01));
        await one.up();
        if (!together) await tester.pump(const Duration(milliseconds: 30));
        await two.up();
        await tester.pumpAndSettle();
        expect(zoomOf(tester).$1, 4);
        expect((zoomOf(tester).$2 - const Offset(-240, 0)).distance, closeTo(0, 0.01));
      });
    }

    testWidgets('two fingers at the same point do no damage', (tester) async {
      await show(tester);
      final center = tester.getCenter(stage);
      final one = await tester.startGesture(center - const Offset(40, 0));
      final two = await tester.startGesture(center + const Offset(40, 0));
      await two.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(zoomOf(tester).$1, inInclusiveRange(0.6, 0.8));
      await two.up();
      await one.up();
      await tester.pumpAndSettle();
      expect(zoomOf(tester), (1, Offset.zero));
    });

    testWidgets('a finger that takes the photo on its way back does not move it', (tester) async {
      await show(tester);
      await doubleTap(tester, tester.getCenter(stage));
      final width = tester.getSize(stage).width;
      final finger = await tester.startGesture(tester.getCenter(stage) - const Offset(150, 0));
      await finger.moveBy(const Offset(10, 0));
      await finger.moveBy(const Offset(400, 0));
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final before = zoomOf(tester).$2.dx;
      expect(before, greaterThan(width / 2 + 5), reason: 'It is still past its edge');
      final again = await tester.startGesture(tester.getCenter(stage));
      await again.moveBy(const Offset(0, 9));
      await tester.pump();
      expect(zoomOf(tester).$2.dx, closeTo(before, 0.01));
      await again.moveBy(const Offset(-6, 0));
      await tester.pump();
      expect(zoomOf(tester).$2.dx, closeTo(before - 2, 0.01));
      await again.up();
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$2.dx, closeTo(width / 2, 0.01));
    });

    testWidgets('after a pinch that ends near 1, the photo is complete, and a swipe shows the next one', (
      tester,
    ) async {
      await show(tester);
      final center = tester.getCenter(stage);
      final one = await tester.startGesture(center - const Offset(50, 0));
      final two = await tester.startGesture(center + const Offset(50, 0));
      await two.moveBy(const Offset(3, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      expect(zoomOf(tester), (1, Offset.zero));
      await tester.fling(stage, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('3 / 3')), findsOne);
    });

    testWidgets('at 1 time and at 4 times, one more turn of the wheel does not move the photo', (tester) async {
      await show(tester, around: const Around(size: wide));
      final wheel = TestPointer(9, PointerDeviceKind.mouse)..hover(tester.getCenter(stage) + const Offset(100, 60));
      Future<void> turn(double dy) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendEventToBinding(wheel.scroll(Offset(0, dy)));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendEventToBinding(wheel.scale(dy < 0 ? 1.4 : 1 / 1.4));
        await tester.pumpAndSettle();
      }

      await turn(40);
      expect(zoomOf(tester), (1, Offset.zero));
      while (zoomOf(tester).$1 < 4) {
        await turn(-40);
      }
      final before = zoomOf(tester);
      expect(before.$1, 4);
      for (var i = 0; i < 3; i++) {
        await turn(-40);
      }
      expect(zoomOf(tester).$1, 4);
      expect((zoomOf(tester).$2 - before.$2).distance, closeTo(0, 0.001));
    });

    testWidgets('a photo that did not load has no zoom, and the swipe operates', (tester) async {
      final photo = Photo(1, fails: true);
      await tester.pumpMono(
        gallery([MonoGalleryPhoto(image: photo), ...photos(2)]),
        around: const Around(size: narrow),
      );
      await tester.tapAt(tester.getTopLeft(frame) + const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      final retry = find.descendant(of: viewer, matching: find.byType(MonoButton));
      final before = tester.getRect(retry);
      expect(tester.widget<MonoIconButton>(action('Zoom in')).onPressed, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(tester.getRect(retry), before);
      final center = tester.getCenter(stage);
      await doubleTap(tester, center - const Offset(0, 200));
      expect(tester.getRect(retry), before);
      final one = await tester.startGesture(center - const Offset(40, 200));
      final two = await tester.startGesture(center + const Offset(40, -200));
      await moveBy(tester, {two: const Offset(80, 0)});
      expect(tester.getRect(retry), before);
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      await tester.fling(stage, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
      expect(tester.widget<MonoIconButton>(action('Zoom in')).onPressed, isNotNull);
      await tester.fling(stage, const Offset(150, 0), 1000);
      await tester.pumpAndSettle();
      expect(tester.widget<MonoIconButton>(action('Zoom in')).onPressed, isNull);
      // The photo loads, thus it has a zoom.
      photo.fails = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      await tester.tap(action('Zoom in'));
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1.5);
    });

    testWidgets('a photo that fails while it has a zoom shows its text at the usual size', (tester) async {
      final photo = _LatePhoto();
      await tester.pumpMono(
        gallery([MonoGalleryPhoto(image: photo)]),
        around: const Around(size: narrow),
        settle: false,
      );
      await tester.pump();
      await tester.tap(frame);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final spinner = find.descendant(of: viewer, matching: find.byType(Spinner));
      final before = tester.getRect(spinner);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump(const Duration(seconds: 1));
      }
      expect(tester.getRect(spinner), before, reason: 'The sign of the load has no zoom');
      photo.fail();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final retry = find.descendant(of: viewer, matching: find.byType(MonoButton));
      expect(tester.getRect(viewer).contains(tester.getRect(retry).topLeft), isTrue);
      expect(tester.widget<MonoIconButton>(action('Zoom out')).onPressed, isNull);
    });

    testWidgets('a photo with zoom follows the finger 1 : 1 and stays in view', (tester) async {
      await show(tester);
      await doubleTap(tester, tester.getCenter(stage));
      final finger = await tester.startGesture(tester.getCenter(stage));
      await finger.moveBy(const Offset(0, 8));
      await finger.moveBy(const Offset(50, 0));
      await tester.pump();
      expect(zoomOf(tester).$2.dx, closeTo(50, 0.001));
      await finger.moveBy(const Offset(400, 0));
      await tester.pump();
      final width = tester.getSize(stage).width;
      expect(zoomOf(tester).$2.dx, closeTo(width / 2 + (450 - width / 2) / 3, 0.001));
      await finger.up();
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$2.dx, closeTo(width / 2, 0.01), reason: 'The photo goes back to its edge');
      expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
      // The phone turns.
      tester.view.physicalSize = Size(narrow.height, narrow.width) * tester.view.devicePixelRatio;
      await tester.pumpAndSettle();
      final photo = Zoomed.of(tester, stage);
      expect(photo.scale, 2);
      expect(photo.gapX, lessThanOrEqualTo(0.01));
      expect(photo.gapY, lessThanOrEqualTo(0.01));
    });

    testWidgets('the actions, the keys, and the wheel, and a different photo starts with no zoom', (tester) async {
      await show(tester, around: const Around(size: wide));
      final (smaller, larger) = (action('Zoom out'), action('Zoom in'));
      expect(tester.widget<MonoIconButton>(smaller).onPressed, isNull);
      await tester.tap(larger);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1.5);
      for (final key in [LogicalKeyboardKey.equal, LogicalKeyboardKey.numpadAdd, LogicalKeyboardKey.equal]) {
        await tester.sendKeyEvent(key);
      }
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 4);
      expect(tester.widget<MonoIconButton>(larger).onPressed, isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, closeTo(4 / 1.5, 0.001));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1);
      final wheel = TestPointer(9, PointerDeviceKind.mouse)..hover(tester.getCenter(stage));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, -80)));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, closeTo(2.2255, 0.001));
      await tester.sendEventToBinding(wheel.scroll(const Offset(30, 0)));
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$2.dx, closeTo(-30, 0.001));
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(tester.getCenter(stage));
      for (var i = 1; i <= 5; i++) {
        await pad.panZoomUpdate(tester.getCenter(stage), scale: 1 - i * 0.15);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await pad.panZoomEnd();
      await tester.pumpAndSettle();
      expect(zoomOf(tester), (1, Offset.zero), reason: 'A pinch on a trackpad');
    });

    testWidgets('a swipe in the viewer, and the app changes the photos', (tester) async {
      final list = photos(3);
      await tester.pumpMono(gallery(list, keeps: true), around: const Around(size: narrow));
      await openViewer(tester);
      await tester.fling(stage, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1.5);
      await tester.pumpMono(gallery([list[0], list[2]], keeps: true), around: const Around(size: narrow));
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 2')), findsOne);
      expect(zoomOf(tester).$1, 1);
      await tester.pumpMono(gallery(const [], keeps: true), around: const Around(size: narrow));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('gallery/load: the viewer shows the photo of the gallery until the larger one is loaded', (tester) async {
    final (small, large, largest) = (Photo(370), Photo(800, waits: true), Photo(1600, waits: true));
    final sizes = {370: small, 800: large, 1600: largest};
    await tester.pumpMono(
      gallery([MonoGalleryPhoto(sizes: sizes)]),
      around: const Around(size: narrow),
    );
    expect(tester.view.devicePixelRatio, 1);
    expect(Photo.loads, [370]);
    await tester.tap(frame);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(Photo.loads, [370, 800]);
    final spinner = find.descendant(of: stage, matching: find.byType(Spinner));
    final images = find.descendant(of: stage, matching: find.byType(RawImage));
    expect(spinner, findsOne);
    expect(tester.widgetList<RawImage>(images).where((image) => image.image != null), hasLength(1));
    large.ready.complete();
    await tester.pumpAndSettle();
    expect(spinner, findsNothing);
    // A photo with zoom needs more pixels. If they do not load, the photo stays.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(Photo.loads, contains(1600));
    expect(spinner, findsNothing, reason: 'The photo shows, thus there is no sign of the load');
    largest.ready.completeError(StateError('no photo'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.byType(MonoButton)), findsNothing);
    expect(tester.widgetList<RawImage>(images).where((image) => image.image != null), isNotEmpty);
  });

  testWidgets('a photo that does not load has the action Try again, also in the viewer', (tester) async {
    final photo = Photo(1, fails: true);
    await tester.pumpMono(
      gallery([MonoGalleryPhoto(image: photo), ...photos(1)]),
      around: const Around(size: narrow),
    );
    expect(find.text('Cannot show the image'), findsOne);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(viewer, findsNothing, reason: 'A press on the action does not open the viewer');
    await tester.tapAt(tester.getTopLeft(frame) + const Offset(20, 20));
    await tester.pumpAndSettle();
    final retry = find.descendant(of: viewer, matching: find.byType(MonoButton));
    expect(retry, findsOne);
    photo.fails = false;
    await tester.tab();
    while (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoButton>() == null) {
      await tester.tab();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(focused(), 'photos of the viewer');
  });

  backTests(
    'gallery',
    page: (_) => gallery(photos(3)),
    open: (tester) async {
      await tester.tap(frame);
      await tester.pumpAndSettle();
    },
    surface: () => viewer,
  );
}

/// A photo whose load ends with an error at a time that the test selects.
class _LatePhoto extends ImageProvider<_LatePhoto> {
  final Completer<ImageInfo> _data = Completer();

  void fail() => _data.completeError(StateError('no photo'));

  @override
  Future<_LatePhoto> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_LatePhoto key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_data.future);
}
