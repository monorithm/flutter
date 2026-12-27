import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/card/card.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/image_frame/image_frame.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/late_image.dart';
import '../../common/sample_image.dart';

void main() {
  setUp(() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  Finder frame() => find.byType(MonoImageFrame);
  Finder retry() => find.text('Try again');
  Iterable<RawImage> photos(WidgetTester tester) =>
      tester.widgetList<RawImage>(find.byType(RawImage)).where((raw) => raw.image != null);
  Widget sized(double width, Widget child) => SizedBox(width: width, child: child);
  Future<void> some(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  bool inFrame() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoImageFrame>() != null;

  testWidgets('image-frame/failed: a loaded photo that does not load after the processing shows Try again', (t) async {
    final photo = LateImage('one');
    Future<void> show(bool processing) =>
        t.pumpMono(sized(200, MonoImageFrame(image: photo, alt: 'Hills', processing: processing)), settle: false);
    await show(false);
    photo.load();
    await some(t);
    await show(true);
    await some(t);
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await show(false);
    await some(t);
    expect(photo.requests, 2);
    photo.fail();
    await some(t);
    expect(retry(), findsOneWidget);
  });

  testWidgets('image-frame/retry: with sizes, Try again asks for the photo again', (t) async {
    final photo = LateImage('one');
    await t.pumpMono(sized(200, MonoImageFrame(image: null, sizes: {480: photo}, alt: 'Hills')), settle: false);
    photo.fail();
    await some(t);
    await t.tap(retry());
    await some(t);
    expect(photo.requests, 2);
  });

  testWidgets('image-frame/thumbnail: a thumbnail that failed loads again with Try again', (t) async {
    final (photo, small) = (LateImage('one'), LateImage('small'));
    await t.pumpMono(sized(200, MonoImageFrame(image: photo, thumbnail: small, alt: 'Hills')), settle: false);
    small.fail();
    photo.fail();
    await some(t);
    await t.tap(retry());
    await some(t);
    expect((photo.requests, small.requests), (2, 2));
  });

  testWidgets('image-frame/source: after a size that failed, a larger frame loads the next size', (t) async {
    final sizes = {
      for (final w in [240, 480, 960]) w: LateImage('$w'),
    };
    Future<void> show(double width) => t.pumpMono(
      Align(
        alignment: Alignment.topLeft,
        child: OverflowBox(
          maxWidth: 1000,
          alignment: Alignment.topLeft,
          child: sized(width, MonoImageFrame(image: null, sizes: sizes, alt: 'Hills')),
        ),
      ),
      settle: false,
    );
    await show(200);
    sizes[240]!.load();
    await some(t);
    await show(300);
    sizes[480]!.fail();
    await some(t);
    await show(900);
    await some(t);
    expect(sizes[960]!.requests, 1);
  });

  for (final (name, next) in [('processing', true), ('a new image', false)]) {
    testWidgets('image-frame/retry: the focus on Try again stays in the frame when the app starts $name', (t) async {
      final (photo, two) = (LateImage('one'), LateImage('two'));
      Future<void> show(bool changed) => t.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MonoButton(onPressed: () {}, child: const Text('Before')),
            sized(
              200,
              MonoImageFrame(image: changed && !next ? two : photo, alt: 'Hills', processing: changed && next),
            ),
            MonoButton(onPressed: () {}, child: const Text('After')),
          ],
        ),
        settle: false,
      );
      await show(false);
      photo.fail();
      await some(t);
      await t.tab();
      await t.tab();
      expect(inFrame(), isTrue);
      await show(true);
      await some(t);
      expect(inFrame(), isTrue, reason: '${FocusManager.instance.primaryFocus}');
    });
  }

  testWidgets('image-frame/retry: the focus stays when the frame gets small', (t) async {
    final photo = LateImage('one');
    Future<void> show(double w) => t.pumpMono(sized(w, MonoImageFrame(image: photo, alt: 'Hills')), settle: false);
    await show(200);
    photo.fail();
    await some(t);
    await t.tab();
    expect(inFrame(), isTrue);
    await show(100);
    await some(t);
    expect(find.byType(MonoIconButton), findsOneWidget);
    expect(inFrame(), isTrue);
  });

  testWidgets('image-frame/ratio: the frame keeps its ratio in a cell of a GridView', (t) async {
    await t.pumpMono(
      GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
        itemCount: 2,
        itemBuilder: (context, i) => MonoImageFrame(image: SampleImage(i), alt: 'Hills'),
      ),
    );
    final size = t.getSize(find.byType(ClipRRect).first);
    expect(size.aspectRatio, closeTo(4 / 5, 0.01));
  });

  testWidgets('the frame can be in an IntrinsicWidth, as each image of Flutter', (t) async {
    await t.pumpMono(
      const IntrinsicWidth(
        child: Column(
          children: [
            Text('Title'),
            MonoImageFrame(image: SampleImage(1), alt: 'Hills'),
          ],
        ),
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('a parent with a free width and a height gives the frame its ratio', (t) async {
    await t.pumpMono(
      const Center(
        child: SizedBox(
          height: 100,
          child: MonoImageFrame(image: SampleImage(1), alt: 'Hills'),
        ),
      ),
    );
    expect(t.getSize(frame()), const Size(80, 100));
  });

  testWidgets('image-frame/failed: a photo that comes back after the processing calls onLoad one time', (t) async {
    final photo = LateImage('one');
    var loads = 0;
    Future<void> show(bool processing) => t.pumpMono(
      sized(200, MonoImageFrame(image: photo, alt: 'Hills', processing: processing, onLoad: () => loads++)),
      settle: false,
    );
    await show(false);
    photo.load();
    await some(t);
    await show(true);
    await some(t);
    await show(false);
    await some(t);
    expect(photos(t), hasLength(1));
    expect(loads, 1);
  });

  testWidgets('a card grid with frames of two ratios', (t) async {
    await t.pumpMono(
      const SingleChildScrollView(
        child: MonoCardGrid(
          children: [
            MonoCard(
              children: [
                MonoCardMedia(
                  counter: 'Photo 1 of 2',
                  child: MonoImageFrame(image: BrokenImage(), alt: 'A'),
                ),
              ],
            ),
            MonoCard(
              children: [
                MonoCardMedia(
                  child: MonoImageFrame(image: SampleImage(1), alt: 'B', ratio: MonoImageFrameRatio.square),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(t.takeException(), isNull);
    for (final e in frame().evaluate()) {
      final s = e.size!;
      expect(s.aspectRatio, closeTo((e.widget as MonoImageFrame).ratio.value, 0.01));
    }
  });

  testWidgets('no overflow of a message at each width', (t) async {
    final bad = <String>[];
    for (final density in MonoDensity.values) {
      for (final text in [1.0, 1.3, 2.0, 3.0]) {
        for (final ratio in [MonoImageFrameRatio.square, MonoImageFrameRatio.wide]) {
          for (var w = 100.0; w < 390; w += 7) {
            for (final processing in [false, true]) {
              await t.pumpMono(
                sized(
                  w,
                  MonoImageFrame(
                    image: const BrokenImage(),
                    alt: 'Hills',
                    ratio: ratio,
                    processing: processing,
                    failedLabel: 'Das Bild kann nicht angezeigt werden',
                    processingLabel: 'Das Bild wird vorbereitet',
                    retryLabel: 'Noch einmal versuchen',
                  ),
                ),
                around: Around(textSize: text, density: density),
                settle: false,
              );
              await t.pump(const Duration(milliseconds: 10));
              await t.pump(const Duration(milliseconds: 10));
              final e = t.takeException();
              if (e != null) bad.add('$density $text $ratio $w $processing ${e.toString().split('\n').first}');
            }
          }
        }
      }
    }
    expect(bad, isEmpty);
  });

  Future<GlobalKey<NavigatorState>> open(WidgetTester t, Widget card, Widget page, {bool pageAbove = true}) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpMono(
      Align(alignment: Alignment.topLeft, child: sized(100, card)),
      navigatorKey: nav,
      settle: false,
    );
    return nav;
  }

  testWidgets('image-frame/shared-element: a load that fails in the middle of the motion', (t) async {
    final (one, two) = (LateImage('one'), LateImage('two'));
    final nav = await open(t, MonoImageFrame(image: one, alt: 'Card', heroTag: 1), const SizedBox());
    one.load();
    await some(t);
    var errors = 0;
    nav.currentState!.push(
      MonoPageRoute<void>(
        builder: (_) => Center(
          child: MonoImageFrame(image: two, thumbnail: one, alt: 'Page', heroTag: 1, onError: () => errors++),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    two.fail();
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
    expect((errors, retry().evaluate().length), (1, 1));
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(photos(t), hasLength(1));
  });

  testWidgets('image-frame/shared-element: Back in the middle of the motion, and dispose', (t) async {
    const photo = SampleImage(1, height: 1000);
    final nav = await open(t, const MonoImageFrame(image: photo, alt: 'Card', heroTag: 1), const SizedBox());
    for (final wait in [30, 120, 250]) {
      nav.currentState!.push(
        MonoPageRoute<void>(
          builder: (_) => const Center(
            child: MonoImageFrame(image: photo, alt: 'Page', heroTag: 1),
          ),
        ),
      );
      await t.pump();
      await t.pump(Duration(milliseconds: wait));
      nav.currentState!.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(photos(t), isNotEmpty);
      await t.pumpAndSettle();
      expect(t.getSize(frame()).width, 100);
      expect(photos(t), hasLength(1));
    }
    nav.currentState!.push(
      MonoPageRoute<void>(
        builder: (_) => const Center(
          child: MonoImageFrame(image: photo, alt: 'Page', heroTag: 1),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
  });

  testWidgets('image-frame/failed: a photo that showed on the card stays when its larger size fails', (t) async {
    final one = LateImage('one');
    final nav = await open(t, MonoImageFrame(image: one, alt: 'Card'), const SizedBox());
    one.load();
    await some(t);
    nav.currentState!.push(
      MonoPageRoute<void>(
        builder: (_) => Center(
          child: MonoImageFrame(image: one, alt: 'Page'),
        ),
      ),
    );
    await some(t);
    await some(t);
    expect(photos(t), isNotEmpty);
    one.fail();
    await some(t);
    expect(retry(), findsNothing);
  });

  testWidgets('a new image in the middle of the motion: onLoad comes only for the new image', (t) async {
    final (one, two) = (LateImage('one'), LateImage('two'));
    final nav = await open(t, const MonoImageFrame(image: SampleImage(3), alt: 'Card', heroTag: 1), const SizedBox());
    await some(t);
    final now = ValueNotifier<ImageProvider>(one);
    final loads = <String>[];
    nav.currentState!.push(
      MonoPageRoute<void>(
        builder: (_) => ValueListenableBuilder(
          valueListenable: now,
          builder: (_, image, _) => Center(
            child: MonoImageFrame(
              image: image,
              alt: 'Page',
              heroTag: 1,
              onLoad: () => loads.add((image as LateImage).name),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    now.value = two;
    await t.pump(const Duration(milliseconds: 30));
    one.load();
    await some(t);
    await t.pumpAndSettle();
    expect(loads, isEmpty);
    two.fail();
    await some(t);
    expect(retry(), findsOneWidget);
  });

  testWidgets('many images in a lazy list: fast scroll, there and back', (t) async {
    final images = [for (var i = 0; i < 200; i++) LateImage('$i', width: 200, height: 200)];
    await t.pumpMono(
      ListView.builder(
        itemCount: 200,
        itemBuilder: (c, i) => MonoImageFrame(image: images[i], alt: 'Hills $i'),
      ),
      settle: false,
    );
    await t.fling(find.byType(ListView), const Offset(0, -3000), 8000);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final asked = images.where((i) => i.requests > 0).length;
    expect(asked, lessThan(40));
    for (final i in images) {
      i.load();
    }
    await some(t);
    expect(photos(t), isNotEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('image-frame/failed: a new image in the middle of the motion that fails shows Try again', (t) async {
    final (one, two) = (LateImage('one'), LateImage('two'));
    final nav = await open(t, const MonoImageFrame(image: SampleImage(3), alt: 'Card', heroTag: 1), const SizedBox());
    await some(t);
    final now = ValueNotifier<ImageProvider>(one);
    nav.currentState!.push(
      MonoPageRoute<void>(
        builder: (_) => ValueListenableBuilder(
          valueListenable: now,
          builder: (_, image, _) => Center(
            child: MonoImageFrame(image: image, alt: 'Page', heroTag: 1),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    now.value = two;
    await t.pump(const Duration(milliseconds: 30));
    one.load();
    await some(t);
    await some(t);
    two.fail();
    await some(t);
    expect(retry(), findsOneWidget);
  });

  testWidgets('image-frame/failed: the message fits with the bold text of the user', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(boldText: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final bad = <String>[];
    for (final scale in [1.0, 1.3, 1.5, 2.0]) {
      for (final ratio in [MonoImageFrameRatio.wide, MonoImageFrameRatio.square]) {
        for (var w = 144.0; w < 260; w += 2) {
          await t.pumpMono(
            sized(w, MonoImageFrame(image: const BrokenImage(), alt: 'Hills', ratio: ratio)),
            around: Around(textSize: scale),
            settle: false,
          );
          await t.pump(const Duration(milliseconds: 10));
          await t.pump(const Duration(milliseconds: 10));
          final e = t.takeException();
          if (e != null) bad.add('$w $scale $ratio ${e.toString().split('\n').first}');
        }
      }
    }
    expect(bad, isEmpty);
  });

  testWidgets('image-frame/failed: the message fits with the line height and the letter space of the user', (t) async {
    t.platformDispatcher
      ..lineHeightScaleFactorOverrideTestValue = 2
      ..letterSpacingOverrideTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final bad = <String>[];
    for (var w = 144.0; w < 390; w += 3) {
      await t.pumpMono(
        sized(w, const MonoImageFrame(image: BrokenImage(), alt: 'Hills', ratio: MonoImageFrameRatio.wide)),
        settle: false,
      );
      await t.pump(const Duration(milliseconds: 10));
      await t.pump(const Duration(milliseconds: 10));
      final e = t.takeException();
      if (e != null) bad.add('$w ${e.toString().split('\n').first}');
    }
    expect(bad, isEmpty);
  });

  testWidgets('image-frame/failed: a shade on the image does not stop the press on Try again', (t) async {
    final photo = LateImage('one');
    await t.pumpMono(
      sized(
        200,
        MonoImageFrame(
          image: photo,
          alt: 'Hills',
          child: const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x00000000), Color(0x80000000)])),
          ),
        ),
      ),
      settle: false,
    );
    photo.fail();
    await some(t);
    await t.tap(retry(), warnIfMissed: false);
    await some(t);
    expect(photo.requests, 2);
  });

  for (final keeps in [false, true]) {
    testWidgets('CoverImage: the bytes of a photo go away with its frame (cover: $keeps)', (t) async {
      late WeakReference<Uint8List> weak;
      Future<void> show() async {
        final bytes = Uint8List.fromList(onePixel);
        weak = WeakReference(bytes);
        final photo = MemoryImage(bytes);
        await t.runAsync(() async {
          await t.pumpMono(
            sized(
              100,
              keeps ? MonoImageFrame(image: photo, alt: 'A') : MonoImageFrame(image: null, sizes: {1: photo}, alt: 'A'),
            ),
            settle: false,
          );
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await some(t);
        expect(photos(t), hasLength(1));
      }

      await show();
      await t.pumpMono(const SizedBox());
      await t.pumpMono(const Text('x'));
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() async {
        var trash = <Uint8List>[];
        for (var i = 0; i < 300 && weak.target != null; i++) {
          trash.add(Uint8List(4 << 20));
          if (trash.length > 20) trash = [];
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
      });
      expect(weak.target, isNull);
    });
  }
}

final List<int> onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);
