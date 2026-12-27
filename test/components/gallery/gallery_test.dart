import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/image_states.dart';
import 'package:monorithm_ui/src/base/media_button.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/gallery/gallery.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_parts.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_viewer.dart';
import 'package:monorithm_ui/src/components/gallery/photo_track.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/image_frame/image_frame.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

/// A photo of 800 x 1000 pixels that loads at once, or when the test tells it.
class _Photo extends ImageProvider<_Photo> {
  _Photo(this.id, {this.waits = false, this.fails = false});

  final int id;
  final bool waits;
  bool fails;
  final Completer<void> ready = Completer();
  static final List<int> loads = [];
  static late ui.Image image;

  @override
  Future<_Photo> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Photo key, ImageDecoderCallback decode) {
    loads.add(id);
    if (fails) return OneFrameImageStreamCompleter(Future<ImageInfo>.error(StateError('no photo')));
    final info = ImageInfo(image: image.clone());
    return OneFrameImageStreamCompleter(waits ? ready.future.then((_) => info) : SynchronousFuture(info));
  }
}

const _wide = Windows.tablet;
const _narrow = Windows.phone;

void main() {
  setUpAll(() async => _Photo.image = await createTestImage(width: 800, height: 1000));
  setUp(_Photo.loads.clear);

  List<MonoGalleryPhoto> photos(int count, {Map<int, String> alts = const {}}) => [
    for (var i = 0; i < count; i++) MonoGalleryPhoto(image: _Photo(i), alt: alts[i]),
  ];
  Widget gallery(
    List<MonoGalleryPhoto> photos, {
    int? index,
    int initialIndex = 0,
    ValueChanged<int>? onIndexChanged,
    bool keeps = false,
  }) => Align(
    alignment: Alignment.topCenter,
    child: SizedBox(
      width: 360,
      child: MonoGallery(
        // Without it, a second gallery in one test keeps the photo of the first one.
        key: keeps ? null : UniqueKey(),
        title: 'Travel bag',
        photos: photos,
        index: index,
        initialIndex: initialIndex,
        onIndexChanged: onIndexChanged,
      ),
    ),
  );

  final frame = find.byType(PhotoTrack);
  final viewer = find.byType(GalleryViewer);
  final stage = find.descendant(of: viewer, matching: find.byType(PhotoTrack));
  Finder media(String label) => find.byWidgetPredicate((widget) => widget is MediaButton && widget.label == label);
  Finder action(String label) => find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == label);
  String counter(WidgetTester tester) => tester.widget<PhotoCounter>(find.byType(PhotoCounter)).text;
  double opacityOf(WidgetTester tester, Finder of) =>
      tester.widget<Opacity>(find.ancestor(of: of, matching: find.byType(Opacity)).first).opacity;
  String? focused() => FocusManager.instance.primaryFocus?.debugLabel;
  // The scale and the place of the photo in the viewer.
  (double, Offset) zoomOf(WidgetTester tester) {
    final photo = tester.getRect(photoIn(stage));
    final box = tester.getRect(stage);
    return (photo.width / box.width, photo.center - box.center);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(frame);
    await tester.pumpAndSettle();
    // Else the next tap is the second one of a double tap.
    await tester.pump(const Duration(milliseconds: 400));
    expect(viewer, findsOne);
  }

  testWidgets('gallery/role: a group with a name, a list of photos, and each photo has a name', (tester) async {
    await tester.pumpMono(
      gallery(photos(6, alts: {0: 'Front'})),
      around: const Around(size: _wide),
    );
    expect(tester.semanticsOf(find.byType(MonoGallery)).label, 'Travel bag');
    final list = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.list,
    );
    expect(tester.semanticsOf(list).value, 'Photo 1 of 6');
    expect(tester.spoken(), containsAllInOrder(['Travel bag', 'Photo 1 of 6', 'Front']));
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: _wide));
    final item = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.listItem,
    );
    expect(tester.spoken(), contains('Travel bag, photo 2 of 6'));
    expect(item, findsAtLeast(1));
  });

  testWidgets('gallery/thumbnails: a column at the start side, and the current one has a ring', (tester) async {
    await tester.pumpMono(gallery(photos(14), initialIndex: 1), around: const Around(size: _wide));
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
    await tester.pumpMono(gallery(photos(14)), around: const Around(size: _narrow));
    expect(column, findsNothing);
    expect(find.byType(PhotoRing), findsOne);
  });

  testWidgets('gallery/arrows: they show with the pointer or with the focus, and one is disabled at each end', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: _wide));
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
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: _narrow));
    tester.semantics.tap(find.semantics.byLabel('Next photo'));
    await tester.pumpAndSettle();
    expect(counter(tester), '2 / 3');
  });

  testWidgets('gallery/keys: one stop for the row and one for the thumbnails, and the focus moves with the photo', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: _wide));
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
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('3 / 3')), findsOne);
    await tester.tab();
    expect(focused(), 'photos of the viewer');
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
        around: const Around(size: _narrow),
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
      await tester.pumpMono(gallery(photos(2)), around: const Around(size: _narrow));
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

    testWidgets('if the app keeps the old photo, the row goes back to it', (tester) async {
      final asked = <int>[];
      await tester.pumpMono(
        gallery(photos(3), index: 0, onIndexChanged: asked.add),
        around: const Around(size: _narrow),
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
        around: const Around(size: _narrow),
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
    await tester.pumpMono(gallery(photos(6), initialIndex: 1), around: const Around(size: _narrow));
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
    await tester.pumpMono(gallery(photos(7)), around: const Around(size: _narrow));
    expect(dots, findsNothing);
    expect(counter(tester), '1 / 7');
    await tester.pumpMono(gallery(photos(6)), around: const Around(size: _wide));
    expect(dots, findsNothing);
    expect(tester.getRect(frame).bottom - tester.getRect(find.byType(PhotoCounter)).bottom, 12);
    await tester.pumpMono(gallery(photos(1)), around: const Around(size: _narrow));
    expect(dots, findsNothing);
    expect(find.byType(PhotoCounter), findsNothing);
  });

  testWidgets('gallery/viewer: a press on the photo or on the action shows the complete photo', (tester) async {
    await tester.pumpMono(
      gallery(photos(3), initialIndex: 1),
      around: const Around(size: _narrow, brightness: Brightness.light),
    );
    await open(tester);
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
    expect(tester.getSize(viewer), _narrow);
    expect(tester.monoAt(find.descendant(of: viewer, matching: stage)).brightness, Brightness.dark);
    final image = find.descendant(of: stage, matching: find.byType(RawImage)).first;
    expect(tester.widget<RawImage>(image).fit, BoxFit.contain);
    expect(tester.semanticsOf(viewer).label, 'Travel bag');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    await tester.pumpMono(gallery(photos(3)), around: const Around(size: _wide));
    await tester.tap(media('Open the full-screen viewer'));
    await tester.pumpAndSettle();
    expect(viewer, findsOne);
  });

  testWidgets('gallery/close: Escape, Back, and the action close it, and the gallery shows the same photo', (
    tester,
  ) async {
    await tester.pumpMono(gallery(photos(4)), around: const Around(size: _wide));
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

  group('gallery/zoom:', () {
    Future<void> show(WidgetTester tester, {Around around = const Around(size: _narrow)}) async {
      await tester.pumpMono(gallery(photos(3), initialIndex: 1), around: around);
      await open(tester);
    }

    Future<void> doubleTap(WidgetTester tester, Offset at) async {
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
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
      await tester.pumpMono(gallery(photos(3)), around: const Around(size: _narrow));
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
      tester.view.physicalSize = Size(_narrow.height, _narrow.width) * tester.view.devicePixelRatio;
      await tester.pumpAndSettle();
      final photo = Zoomed.of(tester, stage);
      expect(photo.scale, 2);
      expect(photo.gapX, lessThanOrEqualTo(0.01));
      expect(photo.gapY, lessThanOrEqualTo(0.01));
    });

    testWidgets('the actions, the keys, and the wheel, and a different photo starts with no zoom', (tester) async {
      await show(tester, around: const Around(size: _wide));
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
      await tester.pumpMono(gallery(list, keeps: true), around: const Around(size: _narrow));
      await open(tester);
      await tester.fling(stage, const Offset(-150, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pumpAndSettle();
      expect(zoomOf(tester).$1, 1.5);
      await tester.pumpMono(gallery([list[0], list[2]], keeps: true), around: const Around(size: _narrow));
      await tester.pumpAndSettle();
      expect(find.descendant(of: viewer, matching: find.text('2 / 2')), findsOne);
      expect(zoomOf(tester).$1, 1);
      await tester.pumpMono(gallery(const [], keeps: true), around: const Around(size: _narrow));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('gallery/load: a photo loads when it is near the frame', (tester) async {
    final list = [for (var i = 0; i < 6; i++) MonoGalleryPhoto(image: _Photo(i, waits: true))];
    await tester.pumpMono(gallery(list), around: const Around(size: _narrow), settle: false);
    await tester.pump();
    expect(_Photo.loads.toSet(), {0}, reason: 'Only the first photo loads at once');
    (list[0].image! as _Photo).ready.complete();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(_Photo.loads.toSet(), {0, 1});
    await tester.fling(frame, const Offset(-200, 0), 1200);
    await tester.pump(const Duration(seconds: 1));
    expect(_Photo.loads.toSet(), {0, 1, 2});
  });

  testWidgets('gallery/load: the viewer shows the photo of the gallery until the larger one is loaded', (tester) async {
    final (small, large, largest) = (_Photo(370), _Photo(800, waits: true), _Photo(1600, fails: true));
    final sizes = {370: small, 800: large, 1600: largest};
    await tester.pumpMono(
      gallery([MonoGalleryPhoto(sizes: sizes)]),
      around: const Around(size: _narrow),
    );
    expect(tester.view.devicePixelRatio, 1);
    expect(_Photo.loads, [370]);
    await tester.tap(frame);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_Photo.loads, [370, 800]);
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
    await tester.pumpAndSettle();
    expect(_Photo.loads, contains(1600));
    expect(find.descendant(of: viewer, matching: find.byType(MonoButton)), findsNothing);
    expect(tester.widgetList<RawImage>(images).where((image) => image.image != null), isNotEmpty);
  });

  testWidgets('a photo that does not load has the action Try again, also in the viewer', (tester) async {
    final photo = _Photo(1, fails: true);
    await tester.pumpMono(
      gallery([MonoGalleryPhoto(image: photo), ...photos(1)]),
      around: const Around(size: _narrow),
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

  testWidgets('gallery/announce: an arrow, a key, or a thumbnail tells the text and the position', (tester) async {
    Iterable<String> live() => find
        .byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false))
        .evaluate()
        .map((element) => (element.widget as Semantics).properties.label ?? '')
        .where((label) => label.isNotEmpty);
    await tester.pumpMono(
      gallery(photos(5, alts: {1: 'Back'})),
      around: const Around(size: _wide),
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
    await open(tester);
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
        around: Around(size: _wide, density: density),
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
    const around = Around(size: _wide, direction: TextDirection.rtl);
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
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.descendant(of: viewer, matching: find.text('2 / 3')), findsOne);
  });

  testWidgets('gallery/motion: with reduced motion, a new photo and a new zoom show at once', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        gallery(photos(3)),
        around: Around(size: _narrow, reducedMotion: reduced),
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
      await open(tester);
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
    final moments = await tester.pumpMono(gallery(photos(4)), around: const Around(size: _wide));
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
    await tester.pumpMono(gallery(list, initialIndex: 3, keeps: true), around: const Around(size: _wide));
    await tester.tab();
    expect(focused(), 'thumbnail 3');
    await tester.pumpMono(gallery(list.sublist(0, 2), keeps: true), around: const Around(size: _wide));
    await tester.pumpAndSettle();
    expect((focused(), counter(tester)), ('thumbnail 1', '2 / 2'));
    await tester.pumpMono(gallery(list.sublist(0, 2), keeps: true), around: const Around(size: _narrow));
    await tester.pumpAndSettle();
    expect(focused(), 'photos');
    await tester.pumpMono(gallery(const [], keeps: true), around: const Around(size: _narrow));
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

/// The photo that is in the frame.
Finder photoIn(Finder track) => find
    .descendant(
      of: find.descendant(
        of: track,
        matching: find.byWidgetPredicate(
          (widget) => widget is FractionalTranslation && widget.translation.dx.abs() < 0.001,
        ),
      ),
      matching: find.byType(ImageStates),
    )
    .first;

/// The gap between the photo with a zoom and the edges of its stage.
class Zoomed {
  Zoomed(this.scale, this.gapX, this.gapY);

  factory Zoomed.of(WidgetTester tester, Finder stage) {
    final box = tester.getRect(stage);
    final view = tester.getRect(photoIn(stage));
    final scale = view.width / box.width;
    final fitted = applyBoxFit(BoxFit.contain, const Size(800, 1000), box.size).destination * scale;
    final photo = Rect.fromCenter(center: view.center, width: fitted.width, height: fitted.height);
    double gap(double start, double end, double from, double to) =>
        end - start < to - from ? 0 : [start - from, to - end].reduce((a, b) => a > b ? a : b);
    return Zoomed(
      scale,
      gap(photo.left, photo.right, box.left, box.right),
      gap(photo.top, photo.bottom, box.top, box.bottom),
    );
  }

  final double scale;
  final double gapX;
  final double gapY;
}
