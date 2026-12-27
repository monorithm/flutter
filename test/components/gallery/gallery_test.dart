import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/base/image_states.dart';
import 'package:monorithm_ui/src/base/media_button.dart';
import 'package:monorithm_ui/src/components/gallery/gallery.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_parts.dart';
import 'package:monorithm_ui/src/components/image_frame/image_frame.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'gallery_samples.dart';

void main() {
  makePhotos();

  double opacityOf(WidgetTester tester, Finder of) =>
      tester.widget<Opacity>(find.ancestor(of: of, matching: find.byType(Opacity)).first).opacity;

  testWidgets('gallery/role: a group with a name, a list of photos, and each photo has a name', (tester) async {
    await tester.pumpMono(
      gallery(photos(6, alts: {0: 'Front'})),
      around: const Around(size: wide),
    );
    expect(tester.semanticsOf(find.byType(MonoGallery)).label, 'Travel bag');
    final list = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.list,
    );
    expect(tester.semanticsOf(list).value, 'Photo 1 of 6');
    expect(tester.spoken(), containsAllInOrder(['Travel bag', 'Photo 1 of 6', 'Front']));
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: wide));
    final item = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.listItem,
    );
    expect(tester.spoken(), contains('Travel bag, photo 2 of 6'));
    expect(item, findsAtLeast(1));
  });

  testWidgets('gallery/keys: a screen reader knows that the row of the photos has the focus, and its position', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: Size(390, 844)));
    Finder row() =>
        find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.list);
    // A row with no text is no stop on a phone.
    expect(tester.semanticsOf(row()).flagsCollection.isFocused, ui.Tristate.none);
    await tester.tab();
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(row()).flagsCollection.isFocused, ui.Tristate.isTrue);
    expect(tester.semanticsOf(row()).value, 'Photo 2 of 6');
  });

  testWidgets('gallery/keys gallery/viewer: a screen reader knows that the row of the viewer has the focus', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: wide));
    await tester.tap(frame);
    await tester.pumpAndSettle();
    final focused = find.semantics.byPredicate((node) => node.flagsCollection.isFocused == ui.Tristate.isTrue);
    for (var i = 0; i < 8 && focused.evaluate().singleOrNull?.role != SemanticsRole.list; i++) {
      await tester.tab();
      await tester.pumpAndSettle();
    }
    expect(focused.evaluate().single.role, SemanticsRole.list);
    expect(focused.evaluate().single.value, 'Photo 2 of 6');
  });

  testWidgets('gallery/thumbnails: a column at the start side, and the current one has a ring', (tester) async {
    await tester.pumpMono(gallery(photos(14), initialIndex: 1), around: const Around(size: wide));
    final column = find.byType(PhotoThumbnails);
    final photo = tester.getRect(frame);
    final all = tester.getRect(find.byType(MonoGallery));
    expect(photo.left - all.left, 64 + 12);
    expect(photo.width / photo.height, closeTo(0.8, 0.01));
    expect(all.height, photo.height, reason: 'The column is not higher than the photo');
    final mono = tester.monoAt(frame);
    final small = find.descendant(of: column, matching: find.byType(ImageStates));
    expect(tester.getSize(small.first), const Size(64, 80));
    expect(tester.getRect(small.at(1)).top - tester.getRect(small.first).bottom, 8);
    Border ring(int i) =>
        ((tester
                        .widget<DecoratedBox>(
                          find
                              .ancestor(
                                of: small.at(i),
                                matching: find.byWidgetPredicate(
                                  (widget) =>
                                      widget is DecoratedBox && widget.position == DecorationPosition.foreground,
                                ),
                              )
                              .first,
                        )
                        .decoration
                    as BoxDecoration)
                .border!
            as Border);
    expect((ring(1).top.width, ring(1).top.color), (2, mono.color.fgStrong));
    expect((ring(0).top.width, ring(0).top.color), (1, mono.color.lineSubtle));
    expect(find.semantics.byLabel('Photo 2 of 14').evaluate().last.flagsCollection.isSelected, ui.Tristate.isTrue);
    expect(find.semantics.byLabel('Photo 1 of 14').evaluate().last.flagsCollection.isSelected, ui.Tristate.isFalse);
    await tester.click(small.at(3));
    await tester.pumpAndSettle();
    expect(counter(tester), '4 / 14');
    // With no space for each one, the column scrolls to the current one. In a narrow window, there is no column.
    for (var i = 0; i < 9; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(counter(tester), '13 / 14');
    expect(focused(), 'thumbnail 12');
    await tester.pumpMono(gallery(photos(14)), around: const Around(size: narrow));
    expect(column, findsNothing);
    expect(find.byType(PhotoRing), findsOne);
  });

  testWidgets('gallery/arrows: they show with the pointer or with the focus, and one is disabled at each end', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: wide));
    final (previous, next) = (media('Previous photo'), media('Next photo'));
    expect(opacityOf(tester, next), 0);
    // With a finger, the press goes to the photo.
    await tester.tapAt(tester.getCenter(next));
    await tester.pumpAndSettle();
    expect(viewer, findsOne);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // With the keyboard, the arrow shows when it has the focus.
    await tester.tab();
    while (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MediaButton>()?.label !=
        'Next photo') {
      await tester.tab();
    }
    await tester.pumpAndSettle();
    expect((opacityOf(tester, previous), opacityOf(tester, next)), (0, 1));
    final mouse = await tester.hover(frame);
    await tester.pumpAndSettle();
    expect((opacityOf(tester, previous), tester.widget<MediaButton>(previous).onPressed), (1.0, null));
    await mouse.moveTo(tester.getCenter(next));
    for (var i = 0; i < 2; i++) {
      await mouse.down(tester.getCenter(next));
      await mouse.up();
      await tester.pumpAndSettle();
    }
    expect(counter(tester), '3 / 3');
    expect(tester.widget<MediaButton>(next).onPressed, isNull);
    expect(tester.widget<MediaButton>(previous).onPressed, isNotNull);
    expect(
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MediaButton>()?.label,
      'Next photo',
      reason: 'A disabled arrow keeps the focus',
    );
    // A screen reader can use an arrow that does not show.
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: narrow));
    tester.semantics.tap(find.semantics.byLabel('Next photo'));
    await tester.pumpAndSettle();
    expect(counter(tester), '2 / 3');
  });

  testWidgets('gallery/keys: one stop for the row and one for the thumbnails, and the focus moves with the photo', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: wide));
    await tester.tab();
    expect(focused(), 'thumbnail 0');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect((focused(), counter(tester)), ('thumbnail 1', '2 / 3'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect((focused(), counter(tester)), ('thumbnail 2', '3 / 3'), reason: 'It stops at the end');
    await tester.tab();
    expect(focused(), 'photos');
    expect(tester.widget<PhotoRing>(find.byType(PhotoRing)).show, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect((focused(), counter(tester)), ('photos', '2 / 3'));
    await tester.tab(back: true);
    expect(focused(), 'thumbnail 1');
    // In the viewer, the keys operate from each control.
    await tester.tab();
    await openViewer(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('3 / 3')), findsOne);
    await tester.tab();
    expect(focused(), 'photos of the viewer');
  });

  group('gallery/keys: with more thumbnails than the column can show,', () {
    final column = find.byType(PhotoThumbnails);
    Future<void> scroll(WidgetTester tester, double dy) async {
      final wheel = TestPointer(9, PointerDeviceKind.mouse)..hover(tester.getCenter(column));
      await tester.sendEventToBinding(wheel.scroll(Offset(0, dy)));
      await tester.pumpAndSettle();
    }

    bool shows(WidgetTester tester, String thumbnail) {
      final node = FocusManager.instance.rootScope.descendants.where((node) => node.debugLabel == thumbnail).single;
      return tester.getRect(column).inflate(1).contains(node.rect.topLeft) &&
          tester.getRect(column).inflate(1).contains(node.rect.bottomRight);
    }

    testWidgets('the user scrolls away from the thumbnail with the focus: the keys go to the next photo', (
      tester,
    ) async {
      await tester.pumpMono(gallery(photos(200), width: 700), around: const Around(size: wide));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect((focused(), counter(tester)), ('thumbnail 1', '2 / 200'));
      await scroll(tester, 5000);
      expect(focused(), 'thumbnail 1', reason: 'The focus stays');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect((focused(), counter(tester)), ('thumbnail 2', '3 / 200'));
      expect(shows(tester, 'thumbnail 2'), isTrue);
      // The Tab key goes from there to the photos, and back.
      await scroll(tester, 5000);
      await tester.tab();
      expect(focused(), 'photos');
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect(focused(), 'thumbnail 2');
      expect(shows(tester, 'thumbnail 2'), isTrue);
    });

    testWidgets('a gallery below a different page from the first frame shows the thumbnail after Back', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpMono(
        Navigator(
          key: navigator,
          pages: [
            MonoPage<void>(
              key: const ValueKey(1),
              child: Center(child: gallery(photos(60), initialIndex: 50, width: 700)),
            ),
            const MonoPage<void>(key: ValueKey(2), child: Text('Help')),
          ],
          onDidRemovePage: (_) {},
        ),
        around: const Around(size: wide),
        alignment: null,
      );
      expect(tester.takeException(), isNull);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(counter(tester), '51 / 60');
      expect(shows(tester, 'thumbnail 50'), isTrue);
    });

    testWidgets('the Tab key stops at the thumbnail of the photo, also when it is out of view', (tester) async {
      await tester.pumpMono(
        gallery(photos(200), width: 700, initialIndex: 150, keeps: true),
        around: const Around(size: wide),
      );
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focused(), 'thumbnail 150');
      FocusManager.instance.primaryFocus!.unfocus();
      await scroll(tester, -9000);
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focused(), 'thumbnail 150');
      expect(shows(tester, 'thumbnail 150'), isTrue);
      // It is one stop, thus the next one is the row of the photos.
      await tester.tab();
      expect(focused(), 'photos');
      // The app goes to a photo that never was in view.
      await scroll(tester, -9000);
      await tester.pumpMono(gallery(photos(200), width: 700, index: 77, keeps: true), around: const Around(size: wide));
      await tester.pumpAndSettle();
      expect(shows(tester, 'thumbnail 77'), isTrue);
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect(focused(), 'thumbnail 77');
    });

    testWidgets('the Tab key does not scroll the page to a different place', (tester) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      final list = photos(200);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: page,
          child: Column(children: [gallery(list, width: 700, keeps: true), const SizedBox(height: 4000)]),
        ),
        around: const Around(size: wide),
      );
      await scroll(tester, 5000);
      await tester.tab();
      await tester.pumpAndSettle();
      expect(focused(), 'thumbnail 0');
      expect(page.offset, 0);
      await scroll(tester, 5000);
      await tester.tab();
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect((focused(), page.offset), ('thumbnail 0', 0));
    });
  });

  group('gallery/swipe:', () {
    // A finger that is past the slop, and then moves by [dx].
    Future<TestGesture> hold(WidgetTester tester, Finder on, double dx) async {
      final finger = await tester.startGesture(tester.getCenter(on));
      await finger.moveBy(Offset(8 * dx.sign, 0));
      await finger.moveBy(Offset(dx, 0));
      await tester.pump();
      return finger;
    }

    testWidgets('the photo follows the finger, and a swipe moves one photo', (tester) async {
      final changes = <int>[];
      final moments = await tester.pumpMono(
        gallery(photos(4), onIndexChanged: changes.add),
        around: const Around(size: narrow),
      );
      expect(
        tester.widget<ClipRRect>(find.ancestor(of: frame, matching: find.byType(ClipRRect)).first).borderRadius,
        BorderRadius.zero,
      );
      final image = find.byType(MonoImageFrame).first;
      final before = tester.getRect(image).left;
      final finger = await hold(tester, frame, -100);
      expect(tester.getRect(image).left, before - 100);
      await finger.moveBy(const Offset(-100, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(changes, [1]);
      expect(counter(tester), '2 / 4');
      expect(moments, [moment(MonoMoment.snap, 'gallery')]);
      // A short swipe that is fast also moves one photo, and a longer one does not move two.
      await tester.fling(frame, const Offset(-60, 0), 1200);
      await tester.pumpAndSettle();
      expect(counter(tester), '3 / 4');
      await tester.fling(frame, const Offset(340, 0), 4000);
      await tester.pumpAndSettle();
      expect(counter(tester), '2 / 4');
      expect(viewer, findsNothing, reason: 'A swipe is not a press');
    });

    testWidgets('a short and slow swipe goes back, and the row has a limit at its end', (tester) async {
      await tester.pumpMono(gallery(photos(2)), around: const Around(size: narrow));
      final image = find.byType(MonoImageFrame).first;
      final before = tester.getRect(image).left;
      var finger = await hold(tester, frame, -40);
      await tester.pump(const Duration(milliseconds: 100));
      await finger.up();
      await tester.pumpAndSettle();
      expect((counter(tester), tester.getRect(image).left), ('1 / 2', before));
      finger = await hold(tester, frame, 90);
      expect(tester.getRect(image).left, closeTo(before + 30, 0.5), reason: 'A third of the distance');
      await finger.cancel();
      await tester.pumpAndSettle();
      expect((counter(tester), tester.getRect(image).left), ('1 / 2', before));
    });

    testWidgets('a finger that takes the row on its way back from the end does not move it', (tester) async {
      await tester.pumpMono(gallery(photos(2)), around: const Around(size: narrow));
      final image = find.byType(MonoImageFrame).first;
      final start = tester.getRect(image).left;
      final finger = await hold(tester, frame, 170);
      await tester.pump(const Duration(milliseconds: 60));
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final before = tester.getRect(image).left;
      expect(before, greaterThan(start + 10), reason: 'It is on its way back');
      final again = await hold(tester, frame, 3);
      expect(tester.getRect(image).left, closeTo(before + 1, 0.01));
      await again.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(image).left, start);
    });

    testWidgets('the system takes the finger away: the row goes back to its photo', (tester) async {
      final changes = <int>[];
      await tester.pumpMono(
        gallery(photos(3), onIndexChanged: changes.add),
        around: const Around(size: narrow),
      );
      final finger = await tester.startGesture(tester.getCenter(frame) + const Offset(100, 0));
      await moveBy(tester, {finger: const Offset(-260, 0)});
      expect(placeOf(tester, frame).abs(), greaterThan(0.2), reason: 'The row follows the finger');
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expect(counter(tester), '1 / 3');
      expect(placeOf(tester, frame), closeTo(0, 0.001));
    });

    testWidgets('the app removes photos during a swipe: the photo fills the frame', (tester) async {
      final list = photos(4);
      Future<void> show(List<MonoGalleryPhoto> photos, {int first = 0}) => tester.pumpMono(
        gallery(photos, initialIndex: first, keeps: true),
        around: const Around(size: narrow),
      );
      await show(list.sublist(0, 2));
      var finger = await hold(tester, frame, -150);
      expect(placeOf(tester, frame).abs(), greaterThan(0.2));
      await show([list[0]]);
      expect(placeOf(tester, frame), closeTo(0, 0.001), reason: 'One photo stays');
      await finger.moveBy(const Offset(-50, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(placeOf(tester, frame), closeTo(0, 0.001));
      // New photos come: the row operates again.
      await show(list);
      await tester.fling(frame, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(counter(tester), '2 / 4');
      expect(placeOf(tester, frame), closeTo(0, 0.001));
      // The finger is between the photos 3 and 4, and two photos stay: it keeps its distance from the last one.
      await tester.fling(frame, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(counter(tester), '3 / 4');
      finger = await hold(tester, frame, -90);
      await show(list.sublist(0, 2));
      expect(counter(tester), '2 / 2');
      expect(placeOf(tester, frame), closeTo(-90 / 360 / 3, 0.001), reason: 'The end of the row');
      await finger.up();
      await tester.pumpAndSettle();
      expect(counter(tester), '2 / 2');
      expect(placeOf(tester, frame), closeTo(0, 0.001));
    });

    testWidgets('if the app keeps the old photo, the row goes back to it', (tester) async {
      final asked = <int>[];
      await tester.pumpMono(
        gallery(photos(3), index: 0, onIndexChanged: asked.add),
        around: const Around(size: narrow),
      );
      final before = tester.getRect(find.byType(MonoImageFrame).first).left;
      await tester.fling(frame, const Offset(-200, 0), 1200);
      await tester.pumpAndSettle();
      expect(asked, [1]);
      expect(counter(tester), '1 / 3');
      expect(tester.getRect(find.byType(MonoImageFrame).first).left, before);
    });

    testWidgets('a scroll of the page wins, a second finger does nothing, and a trackpad and a wheel swipe', (
      tester,
    ) async {
      await tester.pumpMono(
        ListView(
          children: [
            SizedBox(height: 500, child: gallery(photos(4))),
            const SizedBox(height: 2000),
          ],
        ),
        around: const Around(size: narrow),
      );
      final top = tester.getRect(frame).top;
      await tester.dragFrom(tester.getCenter(frame), const Offset(-20, -90));
      await tester.pump();
      expect(tester.getRect(frame).top, lessThan(top));
      expect(counter(tester), '1 / 4');
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();
      final one = await tester.startGesture(tester.getCenter(frame));
      final two = await tester.startGesture(tester.getCenter(frame) + const Offset(40, 40));
      await two.moveBy(const Offset(0, -80));
      await two.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(tester.getRect(frame).top, top);
      await two.up();
      await one.cancel();
      await tester.pumpAndSettle();
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(tester.getCenter(frame));
      for (var i = 1; i <= 6; i++) {
        await pad.panZoomUpdate(tester.getCenter(frame), pan: Offset(-40.0 * i, 0));
      }
      await pad.panZoomEnd();
      await tester.pumpAndSettle();
      expect(counter(tester), '2 / 4');
      final wheel = TestPointer(9, PointerDeviceKind.mouse)..hover(tester.getCenter(frame));
      for (var i = 0; i < 8; i++) {
        await tester.sendEventToBinding(wheel.scroll(const Offset(30, 0)));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(counter(tester), '3 / 4', reason: 'One turn of the wheel is one photo');
    });
  });

  testWidgets('gallery/dots: the counter always shows, and dots show for six photos or less', (tester) async {
    final dots = find.byType(PhotoDots);
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: narrow));
    expect(counter(tester), '2 / 6');
    final mono = tester.monoAt(frame);
    final each = find.descendant(of: dots, matching: find.byType(DecoratedBox));
    expect(each, findsNWidgets(6));
    expect(tester.getSize(each.at(1)), const Size(16, 6));
    expect(tester.getSize(each.at(2)), const Size(6, 6));
    expect((tester.widget<DecoratedBox>(each.at(1)).decoration as BoxDecoration).color, mono.color.fgStrong);
    expect((tester.widget<DecoratedBox>(each.at(2)).decoration as BoxDecoration).color, mono.color.fgFaint);
    expect(tester.getRect(each.first).top - tester.getRect(frame).bottom, 12);
    final (photo, pill) = (tester.getRect(frame), tester.getRect(find.byType(PhotoCounter)));
    expect((pill.top - photo.top, photo.right - pill.right, pill.height), (12, 12, 22));
    await tester.pumpMono(gallery(photos(7)), around: const Around(size: narrow));
    expect(dots, findsNothing);
    expect(counter(tester), '1 / 7');
    await tester.pumpMono(gallery(photos(6)), around: const Around(size: wide));
    expect(dots, findsNothing);
    expect(tester.getRect(frame).bottom - tester.getRect(find.byType(PhotoCounter)).bottom, 12);
    await tester.pumpMono(gallery(photos(1)), around: const Around(size: narrow));
    expect(dots, findsNothing);
    expect(find.byType(PhotoCounter), findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets('gallery/dots: the action of the viewer does not cover the counter (${direction.name})', (
      tester,
    ) async {
      await tester.pumpMono(
        gallery(photos(3)),
        around: Around(size: narrow, direction: direction),
      );
      final expand = media('Open the full-screen viewer');
      await tester.tab();
      while (focused() != 'open the viewer') {
        await tester.tab();
      }
      await tester.pumpAndSettle();
      expect(opacityOf(tester, expand), 1);
      final (photo, button) = (tester.getRect(frame), tester.getRect(expand));
      expect(button.overlaps(tester.getRect(find.byType(PhotoCounter))), isFalse);
      expect(direction == TextDirection.ltr ? button.left - photo.left : photo.right - button.right, 12);
      expect(button.overlaps(tester.getRect(media('Previous photo'))), isFalse);
    });
  }

  testWidgets('gallery/target: the icon of the action of the viewer is 16 px in each window', (tester) async {
    for (final size in [wide, narrow]) {
      await tester.pumpMono(gallery(photos(3)), around: Around(size: size));
      expect(tester.widget<MediaButton>(media('Open the full-screen viewer')).iconSize, 16);
    }
  });

  testWidgets('a photo with no image and no size is an error that tells the cause', (tester) async {
    for (final photo in [const MonoGalleryPhoto(sizes: {}), const MonoGalleryPhoto(sizes: {}, alt: 'Front')]) {
      await tester.pumpMono(gallery([...photos(1), photo]), settle: false);
      expect(
        tester.takeException(),
        isAssertionError.having((error) => error.message, 'message', contains('no image and no size')),
      );
      await tester.pumpMono(const SizedBox());
    }
    await tester.pumpMono(gallery([MonoGalleryPhoto(image: Photo(1), sizes: const {})]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery/load: a photo loads when it is near the frame', (tester) async {
    final list = [for (var i = 0; i < 6; i++) MonoGalleryPhoto(image: Photo(i, waits: true))];
    await tester.pumpMono(gallery(list), around: const Around(size: narrow), settle: false);
    await tester.pump();
    expect(Photo.loads.toSet(), {0}, reason: 'Only the first photo loads at once');
    (list[0].image! as Photo).ready.complete();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(Photo.loads.toSet(), {0, 1});
    await tester.fling(frame, const Offset(-200, 0), 1200);
    await tester.pump(const Duration(seconds: 1));
    expect(Photo.loads.toSet(), {0, 1, 2});
  });

  testWidgets('gallery/announce: an arrow, a key, or a thumbnail tells the text and the position', (tester) async {
    Iterable<String> live() => find
        .byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false))
        .evaluate()
        .map((element) => (element.widget as Semantics).properties.label ?? '')
        .where((label) => label.isNotEmpty);
    await tester.pumpMono(
      gallery(photos(5, alts: {1: 'Back'})),
      around: const Around(size: wide),
    );
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(live(), ['Back. Photo 2 of 5']);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.descendant(of: find.byType(PhotoThumbnails), matching: find.byType(ImageStates)).at(2));
    await tester.pump();
    expect(live(), ['Travel bag, photo 3 of 5']);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await openViewer(tester);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(live(), ['Travel bag, photo 4 of 5']);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.fling(stage, const Offset(200, 0), 1000);
    await tester.pump();
    expect(live(), isEmpty, reason: 'The photo is below the finger');
    await tester.pumpAndSettle();
  });

  testWidgets('gallery/target: a control on the photo is 36 px for pointer and 44 px for touch', (tester) async {
    for (final (density, size) in [(MonoDensity.pointer, 36.0), (MonoDensity.touch, 44.0)]) {
      await tester.pumpMono(
        gallery(photos(3)),
        around: Around(size: wide, density: density),
      );
      final expand = find.descendant(of: media('Open the full-screen viewer'), matching: find.byType(SizedBox)).first;
      expect(tester.getSize(expand), Size.square(size));
      final photo = tester.getRect(frame);
      expect(photo.right - tester.getRect(expand).right, 12);
      expect(tester.getRect(expand).top - photo.top, 12);
      final next = find.descendant(of: media('Next photo'), matching: find.byType(SizedBox)).first;
      expect(tester.getSize(next), Size.square(size));
      expect(tester.getRect(next).center.dy, photo.center.dy);
    }
  });

  testWidgets('gallery/direction: in a right-to-left layout, the first photo is at the right', (tester) async {
    const around = Around(size: wide, direction: TextDirection.rtl);
    await tester.pumpMono(gallery(photos(3)), around: around);
    expect(tester.getRect(find.byType(PhotoThumbnails)).left, greaterThan(tester.getRect(frame).right));
    await tester.tab(times: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(counter(tester), '2 / 3');
    expect(tester.getRect(media('Next photo')).left, lessThan(tester.getRect(media('Previous photo')).left));
    await tester.fling(frame, const Offset(200, 0), 1200);
    await tester.pumpAndSettle();
    expect(counter(tester), '3 / 3');
    await openViewer(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
  });

  testWidgets('gallery/motion: with reduced motion, a new photo and a new zoom show at once', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        gallery(photos(3)),
        around: Around(size: narrow, reducedMotion: reduced),
      );
      final image = find.byType(MonoImageFrame).first;
      final before = tester.getRect(frame).left;
      final finger = await tester.startGesture(tester.getCenter(frame));
      await finger.moveBy(const Offset(-8, 0));
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(tester.getRect(image).left, before - 60, reason: 'The photo follows the finger');
      await finger.moveBy(const Offset(-200, 0));
      await finger.up();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final now = tester.widgetList<FractionalTranslation>(find.byType(FractionalTranslation));
      expect(now.any((photo) => photo.translation == Offset.zero), reduced);
      await tester.pumpAndSettle();
      await openViewer(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(zoomOf(tester).$1, reduced ? 1.5 : lessThan(1.5));
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1.5);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.pumpMono(const SizedBox());
    }
  });

  testWidgets('gallery/moment gallery/no-direct-feedback: select, snap, open, close, and press', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(gallery(photos(4)), around: const Around(size: wide));
    Future<void> gives(Future<void> Function() act, List<Object> expected) async {
      moments.clear();
      await act();
      await tester.pumpAndSettle();
      expect(moments, expected);
    }

    final (press, select) = (moment(MonoMoment.press, 'gallery'), moment(MonoMoment.select, 'gallery'));
    await gives(() => tester.fling(frame, const Offset(-200, 0), 1200), [moment(MonoMoment.snap, 'gallery')]);
    final mouse = await tester.hover(frame);
    Future<void> click(Finder control) async {
      await mouse.moveTo(tester.getCenter(control));
      await tester.pumpAndSettle();
      await mouse.down(tester.getCenter(control));
      await mouse.up();
    }

    await gives(
      () => click(find.descendant(of: find.byType(PhotoThumbnails), matching: find.byType(ImageStates)).first),
      [select],
    );
    await gives(() => tester.sendKeyEvent(LogicalKeyboardKey.arrowRight), [select]);
    await gives(() => click(media('Next photo')), [press, select]);
    await gives(() => tester.tap(media('Open the full-screen viewer')), [press, moment(MonoMoment.open, 'gallery')]);
    await gives(() => tester.sendKeyEvent(LogicalKeyboardKey.escape), [moment(MonoMoment.close, 'gallery')]);
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('the app removes photos: the focus stays in the gallery', (tester) async {
    final list = photos(4);
    await tester.pumpMono(gallery(list, initialIndex: 3, keeps: true), around: const Around(size: wide));
    await tester.tab();
    expect(focused(), 'thumbnail 3');
    await tester.pumpMono(gallery(list.sublist(0, 2), keeps: true), around: const Around(size: wide));
    await tester.pumpAndSettle();
    expect((focused(), counter(tester)), ('thumbnail 1', '2 / 2'));
    await tester.pumpMono(gallery(list.sublist(0, 2), keeps: true), around: const Around(size: narrow));
    await tester.pumpAndSettle();
    expect(focused(), 'photos');
    await tester.pumpMono(gallery(const [], keeps: true), around: const Around(size: narrow));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(MonoGallery)).height, closeTo(450, 1), reason: 'The place of the photo stays');
  });

  // n/a gallery/forced-colors: Flutter has no forced colors.

  final samples = <String, WidgetBuilder>{
    'six photos': (_) => MonoGallery(title: 'Travel bag', photos: photos(6)),
    'one photo': (_) => MonoGallery(title: 'Chair', photos: photos(1), ratio: MonoImageFrameRatio.square),
    'many photos': (_) => MonoGallery(title: 'Lamp', photos: photos(14)),
  };
  sizeTests('gallery', samples);
  targetTests('gallery', samples);
  contrastTests('gallery', samples);
}
