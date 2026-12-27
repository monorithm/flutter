import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/cover_image.dart';
import 'package:monorithm_ui/src/base/image_states.dart';

import '../common/common_tests.dart';
import '../common/late_image.dart';

void main() {
  setUp(() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  group('CoverImage', () {
    Future<ui.TargetImageSize> target(CoverImage image, {required int width, required int height}) async {
      late ui.TargetImageSize size;
      final asks = image.image;
      final key = await image.obtainKey(ImageConfiguration.empty);
      CoverImage(asks, width: image.width, height: image.height, cover: image.cover).loadImage(key, (
        buffer, {
        getTargetSize,
      }) {
        size = getTargetSize!(width, height);
        return Future.error('no codec');
      });
      return size;
    }

    testWidgets('the photo covers the box, fits in it, and never grows', (tester) async {
      final buffer = await tester.runAsync(() => ui.ImmutableBuffer.fromUint8List(Uint8List(1)));
      final asks = _Asks(buffer!);
      final cover = await target(CoverImage(asks, width: 200, height: 400), width: 1600, height: 800);
      expect((cover.width, cover.height), (800, 400));
      final fit = await target(CoverImage(asks, width: 200, height: 400, cover: false), width: 1600, height: 800);
      expect((fit.width, fit.height), (200, 100));
      final small = await target(CoverImage(asks, width: 200, height: 400), width: 100, height: 100);
      expect((small.width, small.height), (null, null));
    });

    testWidgets('only the photo that showed is in the memory, and not one with the same hash code', (tester) async {
      final (one, two) = (_SameHash('one'), _SameHash('two'));
      await tester.pumpMono(_box(one));
      one.load();
      await tester.pumpAndSettle();
      expect(CoverImage.inMemory(one, ImageConfiguration.empty), isNotNull);
      expect(CoverImage.inMemory(two, ImageConfiguration.empty), isNull);
    });

    testWidgets('the bytes of a photo go away with its place', (tester) async {
      Future<WeakReference<Uint8List>> show() async {
        final bytes = base64Decode(_pixel);
        await tester.runAsync(() async {
          await tester.pumpMono(_box(MemoryImage(bytes)));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();
        expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
        return WeakReference(bytes);
      }

      final bytes = await show();
      await tester.pumpMono(const SizedBox());
      await tester.pumpWidget(const SizedBox());
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await tester.runAsync(() async {
        // Each new list can start the collection of the old objects.
        for (var i = 0; i < 300 && bytes.target != null; i++) {
          Uint8List(4 << 20);
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
      });
      expect(bytes.target, isNull);
    });
  });

  group('ImageStates', () {
    late List<ImageState> states;
    setUp(() => states = []);

    Widget box(ImageProvider? image, {double side = 100, int retry = 0, bool fades = true}) => SizedBox.square(
      dimension: side,
      child: ImageStates(
        image: image,
        retryCount: retry,
        fades: fades,
        onStateChanged: states.add,
        placeholder: (context, state) => Text(state.name),
      ),
    );

    double opacity(WidgetTester tester) => tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value;
    ui.Image? shown(WidgetTester tester) => tester.widget<RawImage>(find.byType(RawImage).last).image;

    testWidgets('the photo fades in above the placeholder, and then the placeholder goes away', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo));
      expect(find.text('loading'), findsOneWidget);
      photo.load();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(opacity(tester), inExclusiveRange(0, 1));
      expect(find.byType(Text), findsOneWidget);
      await tester.pumpAndSettle();
      expect(opacity(tester), 1);
      expect(find.byType(Text), findsNothing);
      expect(states, [ImageState.loaded]);
    });

    testWidgets('a photo that is in the memory shows in the first frame', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo));
      photo.load();
      await tester.pumpAndSettle();
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(box(photo), settle: false);
      expect(shown(tester), isNotNull);
      await tester.pump();
      expect(opacity(tester), 1);
      expect(photo.requests, 1);
    });

    testWidgets('with no fade, it shows as soon as its data comes', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo, fades: false));
      photo.load();
      await tester.pump();
      await tester.pump();
      expect(shown(tester), isNotNull);
      expect(find.byType(FadeTransition), findsNothing);
      await tester.pump();
      expect(find.byType(Text), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a photo that fails tells it, and a new number asks for it again', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo));
      photo.fail();
      await tester.pumpAndSettle();
      expect(find.text('failed'), findsOneWidget);
      await tester.pumpMono(box(photo, retry: 1));
      expect(find.text('loading'), findsOneWidget);
      expect(photo.requests, 2);
      photo.load();
      await tester.pumpAndSettle();
      expect(find.byType(Text), findsNothing);
      expect(states, [ImageState.failed, ImageState.loading, ImageState.loaded]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a photo at its own size also loads again after a failure, and it tells the cause', (tester) async {
      final photo = LateImage('one');
      final errors = <Object>[];
      Widget own(int retry) => ImageStates(
        image: photo,
        resizes: false,
        retryCount: retry,
        onStateChanged: states.add,
        onError: (error, stackTrace) => errors.add(error),
        placeholder: (context, state) => const SizedBox(),
      );
      await tester.pumpMono(own(0));
      photo.fail();
      await tester.pumpAndSettle();
      expect(errors, [isA<StateError>()]);
      await tester.pumpMono(own(1));
      expect(photo.requests, 2);
      photo.load();
      await tester.pumpAndSettle();
      expect(states, [ImageState.failed, ImageState.loading, ImageState.loaded]);
    });

    testWidgets('a different photo does not show the old one while it loads', (tester) async {
      final (one, two) = (LateImage('one'), LateImage('two'));
      await tester.pumpMono(box(one));
      one.load();
      await tester.pumpAndSettle();
      await tester.pumpMono(box(two), settle: false);
      expect(shown(tester), isNull);
      expect(find.text('loading'), findsOneWidget);
      await tester.pumpMono(box(null));
      expect(find.text('failed'), findsOneWidget);
      expect(states, [ImageState.loaded, ImageState.loading, ImageState.failed]);
    });

    testWidgets('a larger box loads one larger size, and the old one stays, also when the load fails', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo));
      photo.load();
      await tester.pumpAndSettle();
      for (final side in [101.0, 105.0, 80.0]) {
        await tester.pumpMono(box(photo, side: side));
      }
      expect(photo.requests, 1);
      await tester.pumpMono(box(photo, side: 300));
      expect(photo.requests, 2);
      expect(shown(tester), isNotNull);
      expect(opacity(tester), 1);
      photo.fail();
      await tester.pumpAndSettle();
      expect(shown(tester), isNotNull);
      expect(find.byType(Text), findsNothing);
      expect(states, [ImageState.loaded]);
    });

    testWidgets('a smaller size of a different place shows while the larger one loads', (tester) async {
      final photo = LateImage('one');
      Widget places({required bool page}) => Column(children: [box(photo, side: 60), if (page) box(photo, side: 300)]);
      await tester.pumpMono(places(page: false));
      photo.load();
      await tester.pumpAndSettle();
      await tester.pumpMono(places(page: true), settle: false);
      expect(photo.open, 1);
      expect(tester.widgetList<RawImage>(find.byType(RawImage)).where((raw) => raw.image != null), hasLength(2));
      photo.load();
      await tester.pumpAndSettle();
      expect(find.byType(RawImage), findsNWidgets(2));
      expect(opacityOfAll(tester), everyElement(1));
    });

    testWidgets('a smaller size of a different place stays when the larger one fails', (tester) async {
      final photo = LateImage('one');
      Widget places({required bool page}) => Column(children: [box(photo, side: 60), if (page) box(photo, side: 200)]);
      await tester.pumpMono(places(page: false));
      photo.load();
      await tester.pumpAndSettle();
      await tester.pumpMono(places(page: true), settle: false);
      photo.fail();
      await tester.pumpAndSettle();
      expect(tester.widgetList<RawImage>(find.byType(RawImage)).map((raw) => raw.image), [isNotNull, isNotNull]);
      expect(find.byType(Text), findsNothing);
      expect(states, [ImageState.loaded, ImageState.loaded]);
      // A larger box asks for the next size.
      await tester.pumpMono(Column(children: [box(photo, side: 60), box(photo, side: 390)]), settle: false);
      expect(photo.open, 1);
      photo.load();
      await tester.pumpAndSettle();
      expect(tester.widgetList<RawImage>(find.byType(RawImage)).map((raw) => raw.image), [isNotNull, isNotNull]);
    });

    testWidgets('it goes away while the photo loads', (tester) async {
      final photo = LateImage('one');
      await tester.pumpMono(box(photo));
      photo.load();
      await tester.pumpMono(const SizedBox());
      expect(tester.takeException(), isNull);
      expect(states, isEmpty);
    });
  });
}

List<double> opacityOfAll(WidgetTester tester) => [
  for (final fade in tester.widgetList<FadeTransition>(find.byType(FadeTransition))) fade.opacity.value,
];

/// A photo in a box of 100 px.
Widget _box(ImageProvider image) => SizedBox.square(
  dimension: 100,
  child: ImageStates(image: image, placeholder: (context, state) => const SizedBox()),
);

/// A PNG of one pixel.
const String _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

/// A photo with the hash code of each other one.
class _SameHash extends LateImage {
  _SameHash(super.name);

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => 1;
}

/// Asks the codec for the size.
class _Asks extends ImageProvider<_Asks> {
  _Asks(this.buffer);

  final ui.ImmutableBuffer buffer;

  @override
  Future<_Asks> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Asks key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: decode(buffer), scale: 1);
}
