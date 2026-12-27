import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/image_states.dart';
import 'package:monorithm_ui/src/base/media_button.dart';
import 'package:monorithm_ui/src/components/gallery/gallery.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_parts.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_viewer.dart';
import 'package:monorithm_ui/src/components/gallery/photo_track.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';

import '../../common/common_tests.dart';

/// A photo of 800 x 1000 pixels that loads at once, or when the test tells it.
class Photo extends ImageProvider<Photo> {
  Photo(this.id, {this.waits = false, this.fails = false});

  final int id;
  final bool waits;
  bool fails;
  final Completer<void> ready = Completer();
  static final List<int> loads = [];
  static late ui.Image image;

  @override
  Future<Photo> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(Photo key, ImageDecoderCallback decode) {
    loads.add(id);
    if (fails) return OneFrameImageStreamCompleter(Future<ImageInfo>.error(StateError('no photo')));
    final info = ImageInfo(image: image.clone());
    return OneFrameImageStreamCompleter(waits ? ready.future.then((_) => info) : SynchronousFuture(info));
  }
}

/// Makes the picture of each [Photo]. Call it at the start of `main`.
void makePhotos() {
  setUpAll(() async => Photo.image = await createTestImage(width: 800, height: 1000));
  setUp(Photo.loads.clear);
}

/// The window with the thumbnails, and the window of a phone.
const Size wide = Windows.tablet;
const Size narrow = Windows.phone;

List<MonoGalleryPhoto> photos(int count, {Map<int, String> alts = const {}}) => [
  for (var i = 0; i < count; i++) MonoGalleryPhoto(image: Photo(i), alt: alts[i]),
];

Widget gallery(
  List<MonoGalleryPhoto> photos, {
  int? index,
  int initialIndex = 0,
  ValueChanged<int>? onIndexChanged,
  double width = 360,
  bool keeps = false,
}) => Align(
  alignment: Alignment.topCenter,
  child: SizedBox(
    width: width,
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

final Finder frame = find.byType(PhotoTrack);
final Finder viewer = find.byType(GalleryViewer);
final Finder stage = find.descendant(of: viewer, matching: find.byType(PhotoTrack));

/// A control on the photo, and an action in the bar of the viewer.
Finder media(String label) => find.byWidgetPredicate((widget) => widget is MediaButton && widget.label == label);
Finder action(String label) => find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == label);

String counter(WidgetTester tester) => tester.widget<PhotoCounter>(find.byType(PhotoCounter)).text;
String? focused() => FocusManager.instance.primaryFocus?.debugLabel;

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

/// The distance of the nearest photo from its place in the frame, in photos.
double placeOf(WidgetTester tester, Finder track) => tester
    .widgetList<FractionalTranslation>(find.descendant(of: track, matching: find.byType(FractionalTranslation)))
    .map((photo) => photo.translation.dx)
    .reduce((a, b) => a.abs() < b.abs() ? a : b);

/// The scale and the place of the photo in the viewer.
(double, Offset) zoomOf(WidgetTester tester) {
  final photo = tester.getRect(photoIn(stage));
  final box = tester.getRect(stage);
  return (photo.width / box.width, photo.center - box.center);
}

/// Opens the viewer with a press on the photo.
Future<void> openViewer(WidgetTester tester) async {
  await tester.tap(frame.first);
  await tester.pumpAndSettle();
  // Else the next tap is the second one of a double tap.
  await tester.pump(const Duration(milliseconds: 400));
  expect(viewer, findsOne);
}

Future<void> doubleTap(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tapAt(at);
  await tester.pumpAndSettle();
}

/// Moves the fingers in steps, as a real hand does: 10 steps of 16 ms.
Future<void> moveBy(WidgetTester tester, Map<TestGesture, Offset> fingers) async {
  for (var i = 0; i < 10; i++) {
    for (final MapEntry(key: finger, value: way) in fingers.entries) {
      await finger.moveBy(way / 10);
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
}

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
