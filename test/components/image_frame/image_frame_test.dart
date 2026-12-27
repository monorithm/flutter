import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/shared_photo.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/image_frame/image_frame.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/late_image.dart';
import '../../common/sample_image.dart';

void main() {
  // n/a image-frame/forced-colors: Flutter has no forced colors.

  setUp(() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  Finder frame() => find.byType(MonoImageFrame);
  Finder shape() => find.byType(SkeletonShape);
  Finder retry() => find.text('Try again');
  Iterable<RawImage> photos(WidgetTester tester) =>
      tester.widgetList<RawImage>(find.byType(RawImage)).where((raw) => raw.image != null);

  Widget sized(double width, Widget child) => SizedBox(width: width, child: child);

  testWidgets('image-frame/ratio image-frame/no-shift: the size of each ratio, the same in each state', (tester) async {
    for (final (ratio, height) in [
      (MonoImageFrameRatio.square, 180.0),
      (MonoImageFrameRatio.portrait, 225.0),
      (MonoImageFrameRatio.story, 320.0),
      (MonoImageFrameRatio.wide, 101.25),
    ]) {
      final photo = LateImage('$ratio');
      Future<void> show({bool processing = false}) => tester.pumpMono(
        sized(180, MonoImageFrame(image: photo, alt: 'Hills', ratio: ratio, processing: processing)),
        settle: false,
      );
      void hasSize() => expect(tester.getSize(frame()), Size(180, height), reason: '$ratio');
      await show();
      hasSize();
      photo.fail();
      await tester.pumpAndSettle();
      hasSize();
      await show(processing: true);
      hasSize();
      await show();
      photo.load();
      await tester.pumpAndSettle();
      expect(photos(tester), hasLength(1));
      hasSize();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('image-frame/fill: the photo covers the frame, and right-to-left does not mirror it', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        const MonoImageFrame(image: SampleImage(1, height: 300), alt: 'Hills'),
        around: Around(direction: direction),
      );
      final raw = tester.widget<RawImage>(find.byType(RawImage));
      expect((raw.fit, raw.matchTextDirection), (BoxFit.cover, false));
      expect(tester.getRect(find.byType(RawImage)), tester.getRect(frame()));
    }
  });

  testWidgets('image-frame/radius image-frame/loading: the corners, the color, the ring, and the shape', (
    tester,
  ) async {
    for (final radius in MonoImageFrameRadius.values) {
      await tester.pumpMono(MonoImageFrame(image: LateImage('$radius'), alt: 'Hills', radius: radius), settle: false);
      final mono = tester.monoAt(frame());
      final value = switch (radius) {
        MonoImageFrameRadius.lg => mono.radius.lg,
        MonoImageFrameRadius.md => mono.radius.md,
        MonoImageFrameRadius.none => 0.0,
      };
      final clip = find.descendant(of: frame(), matching: find.byType(ClipRRect));
      expect(tester.widget<ClipRRect>(clip).borderRadius, BorderRadius.circular(value));
      final box = tester.widget<DecoratedBox>(find.descendant(of: clip, matching: find.byType(DecoratedBox)).first);
      final look = box.decoration as BoxDecoration;
      expect(look.color, isSameColorAs(mono.color.raised));
      expect((look.border! as Border).top.width, 1);
      expect(tester.widget<SkeletonShape>(shape()).radius, value);
      expect(tester.getSize(shape()), tester.getSize(frame()));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(Text), findsNothing);
    }
  });

  testWidgets('image-frame/thumbnail: the thumbnail shows first, and the sharp image fades in above it', (
    tester,
  ) async {
    final (small, sharp) = (LateImage('small'), LateImage('sharp'));
    await tester.pumpMono(MonoImageFrame(image: sharp, thumbnail: small, alt: 'Hills'), settle: false);
    expect(shape(), findsOneWidget);
    small.load();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(photos(tester), hasLength(1));
    expect(shape(), findsNothing);
    sharp.load();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(photos(tester), hasLength(2));
    final fade = tester.widgetList<FadeTransition>(find.byType(FadeTransition)).last.opacity.value;
    expect(fade, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(photos(tester), hasLength(1));
  });

  testWidgets('image-frame/thumbnail: a thumbnail that fails leaves the shape', (tester) async {
    final (small, sharp) = (LateImage('small'), LateImage('sharp'));
    await tester.pumpMono(MonoImageFrame(image: sharp, thumbnail: small, alt: 'Hills'), settle: false);
    small.fail();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(shape(), findsOneWidget);
    expect(retry(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('image-frame/lazy: a list loads only the images near the screen', (tester) async {
    final images = [for (var i = 0; i < 20; i++) LateImage('$i')];
    await tester.pumpMono(
      ListView.builder(
        itemCount: images.length,
        itemBuilder: (context, i) => MonoImageFrame(image: images[i], alt: 'Hills $i', first: i == 0),
      ),
      settle: false,
    );
    expect((images.first.requests, images.last.requests), (1, 0));
    images.first.load();
    await tester.pump();
    await tester.pump();
    // The first image has no fade.
    expect(photos(tester), hasLength(1));
    final fades = find.ancestor(of: find.byWidget(photos(tester).single), matching: find.byType(FadeTransition));
    expect(tester.widgetList<FadeTransition>(fades).every((fade) => fade.opacity.value == 1), isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(images.last.requests, 1);
    await tester.pumpMono(const SizedBox());
  });

  testWidgets('image-frame/source: the smallest size that fills the frame; a larger one only when it grows', (
    tester,
  ) async {
    final sizes = {
      for (final width in [960, 240, 480]) width: LateImage('$width'),
    };
    Future<void> show(double width) =>
        tester.pumpMono(sized(width, MonoImageFrame(image: null, sizes: sizes, alt: 'Hills')), settle: false);
    List<int> requests() => [
      for (final width in [240, 480, 960]) sizes[width]!.requests,
    ];
    var loads = 0;
    await tester.pumpMono(
      sized(200, MonoImageFrame(image: null, sizes: sizes, alt: 'Hills', onLoad: () => loads++)),
      settle: false,
    );
    expect(requests(), [1, 0, 0]);
    sizes[240]!.load();
    await tester.pumpAndSettle();
    await show(100);
    expect(requests(), [1, 0, 0]);
    await show(300);
    expect(requests(), [1, 1, 0]);
    // The size before it shows until then, and it stays when the load fails.
    expect(photos(tester), hasLength(1));
    sizes[480]!.fail();
    await tester.pumpAndSettle();
    expect(photos(tester), hasLength(1));
    expect(retry(), findsNothing);
    expect(loads, 1);
  });

  testWidgets('image-frame/failed: a sign, a text, and an action; the page continues', (tester) async {
    var errors = 0;
    final photo = LateImage('one');
    await tester.pumpMono(sized(180, MonoImageFrame(image: photo, alt: 'Hills', onError: () => errors++)));
    photo.fail();
    await tester.pumpAndSettle();
    expect(errors, 1);
    expect(find.text('Cannot show the image'), findsOneWidget);
    expect(find.byType(MonoButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('image-frame/failed: a frame less than 144 px wide shows only the action, with its name', (tester) async {
    for (final (width, full) in [(144.0, true), (143.0, false), (64.0, false), (32.0, false)]) {
      final photo = LateImage('$width');
      await tester.pumpMono(sized(width, MonoImageFrame(image: photo, alt: 'Hills')));
      photo.fail();
      await tester.pumpAndSettle();
      expect(find.byType(MonoButton), full ? findsOneWidget : findsNothing, reason: '$width');
      expect(find.byType(MonoIconButton), full ? findsNothing : findsOneWidget);
      if (!full) expect(tester.semanticsOf(find.byType(MonoIconButton)).label, 'Try again');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('image-frame/failed: with a text that has no space, only the action shows', (tester) async {
    for (final (ratio, size) in [(MonoImageFrameRatio.wide, 1.0), (MonoImageFrameRatio.square, 3.0)]) {
      final photo = LateImage('$ratio');
      await tester.pumpMono(
        sized(150, MonoImageFrame(image: photo, alt: 'Hills', ratio: ratio)),
        around: Around(textSize: size),
      );
      photo.fail();
      await tester.pumpAndSettle();
      expect(find.byType(MonoIconButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('image-frame/failed: the small action shows its name to a mouse, and not to a finger', (tester) async {
    final photo = LateImage('one');
    await tester.pumpMono(sized(96, MonoImageFrame(image: photo, alt: 'Hills')));
    photo.fail();
    await tester.pumpAndSettle();
    expect(retry(), findsNothing);
    await tester.longPress(find.byType(MonoIconButton));
    await tester.pumpAndSettle();
    expect(retry(), findsNothing);
    photo.fail();
    await tester.pumpAndSettle();
    await tester.hover(find.byType(MonoIconButton));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(retry(), findsOneWidget);
  });

  fingerAndMouse('image-frame/retry: Try again loads the image again', (tester, press) async {
    var retries = 0;
    final photo = LateImage('one');
    await tester.pumpMono(MonoImageFrame(image: photo, alt: 'Hills', onRetry: () => retries++));
    photo.fail();
    await tester.pumpAndSettle();
    await press(retry());
    await tester.pump();
    expect((retries, photo.requests), (1, 2));
    expect(shape(), findsOneWidget);
    photo.load();
    await tester.pumpAndSettle();
    expect(photos(tester), hasLength(1));
  });

  testWidgets('image-frame/retry: the focus stays in the frame, and goes back to the action', (tester) async {
    final photo = LateImage('one');
    await tester.pumpMono(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          sized(200, MonoImageFrame(image: photo, alt: 'Hills')),
          MonoButton(onPressed: () {}, child: const Text('After')),
        ],
      ),
    );
    photo.fail();
    await tester.pumpAndSettle();
    await tester.tab();
    bool inFrame() =>
        FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoImageFrame>() != null;
    bool onAction() => FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoButton>() != null;
    expect(onAction(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    expect((inFrame(), onAction()), (true, false));
    photo.fail();
    await tester.pumpAndSettle();
    expect((inFrame(), onAction()), (true, true));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    photo.load();
    await tester.pumpAndSettle();
    expect(inFrame(), isTrue);
    await tester.tab();
    expect((inFrame(), onAction()), (false, true));
  });

  testWidgets('image-frame/processing: a spinner and a text, and then an image that failed loads again', (
    tester,
  ) async {
    final photo = LateImage('one');
    Future<void> show({required bool processing}) =>
        tester.pumpMono(sized(180, MonoImageFrame(image: photo, alt: 'Hills', processing: processing)), settle: false);
    await show(processing: false);
    photo.fail();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(retry(), findsOneWidget);
    await show(processing: true);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Processing'), findsOneWidget);
    expect(tester.getSize(find.byType(Spinner)), const Size.square(20));
    // The announcer tells it one time. Then only the spinner has it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(tester.spoken().where((text) => text.contains('Processing')), hasLength(1));
    await show(processing: false);
    expect(photo.requests, 2);
    photo.load();
    await tester.pumpAndSettle();
    expect(photos(tester), hasLength(1));
    await tester.pumpMono(sized(64, MonoImageFrame(image: photo, alt: 'Hills', processing: true)), settle: false);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(Spinner), findsOneWidget);
  });

  testWidgets('image-frame/name: the alternative text is the name in each state, and a decoration has none', (
    tester,
  ) async {
    final (photo, small) = (LateImage('one'), LateImage('small'));
    Widget one({String alt = 'Hills', bool processing = false}) =>
        MonoImageFrame(image: photo, thumbnail: small, alt: alt, processing: processing);
    void named() {
      final data = tester.semanticsOf(frame());
      expect((data.label, data.flagsCollection.isImage), ('Hills', true));
    }

    await tester.pumpMono(one(), settle: false);
    named();
    small.load();
    await tester.pump();
    await tester.pump();
    expect(tester.spoken(), ['Hills']);
    photo.fail();
    await tester.pumpAndSettle();
    named();
    expect(tester.spoken(), ['Hills', 'Cannot show the image', 'Try again']);
    await tester.pumpMono(one(processing: true), settle: false);
    named();
    await tester.pumpMono(one(), settle: false);
    photo.load();
    await tester.pumpAndSettle();
    expect(tester.spoken(), ['Hills']);
    await tester.pumpMono(one(alt: ''));
    expect(tester.spoken(), isEmpty);
  });

  testWidgets('image-frame/motion: with reduced motion, no shimmer and no fade', (tester) async {
    final photo = LateImage('one');
    await tester.pumpMono(
      MonoImageFrame(image: photo, alt: 'Hills'),
      around: const Around(reducedMotion: true),
      settle: false,
    );
    expect(tester.hasRunningAnimations, isFalse);
    photo.load();
    await tester.pump();
    await tester.pump();
    expect(photos(tester), hasLength(1));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('image-frame/shared-element:', () {
    const photo = SampleImage(1, height: 1000);
    Widget card(BuildContext context) => Align(
      alignment: Alignment.topLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          sized(100, const MonoImageFrame(image: photo, alt: 'Card', ratio: MonoImageFrameRatio.square, heroTag: 1)),
          MonoButton(
            onPressed: () => Navigator.of(context).push(
              MonoPageRoute<void>(
                builder: (context) => const Center(
                  child: MonoImageFrame(image: photo, alt: 'Page', heroTag: 1),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ],
      ),
    );

    testWidgets('the photo moves from the card to the page and back, and keeps its proportions', (tester) async {
      await tester.pumpMono(Builder(builder: card));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();
      final widths = <double>[];
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 90));
        final raw = find.byType(RawImage);
        widths.addAll(
          tester.widgetList<RawImage>(raw).map((one) {
            expect(one.fit, BoxFit.cover);
            return tester.getSize(find.byWidget(one)).width;
          }),
        );
      }
      expect(widths.any((width) => width > 101 && width < 389), isTrue, reason: '$widths');
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MonoImageFrame)).width, 390);
      Navigator.of(tester.element(find.byType(MonoImageFrame))).pop();
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MonoImageFrame)).width, 100);
      expect(photos(tester), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a photo from the network does not go away in the motion, and tells its load one time', (tester) async {
      final late = LateImage('one');
      var loads = 0;
      await tester.pumpMono(
        Builder(
          builder: (context) => Column(
            children: [
              sized(100, MonoImageFrame(image: late, alt: 'Card', heroTag: 1)),
              MonoButton(
                onPressed: () => Navigator.of(context).push(
                  MonoPageRoute<void>(
                    builder: (context) => Center(
                      child: MonoImageFrame(image: late, alt: 'Page', heroTag: 1, onLoad: () => loads++),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ],
          ),
        ),
      );
      late.load();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(photos(tester), isNotEmpty);
        if (i == 1) late.load();
      }
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(late.open, 0);
    });

    testWidgets('with reduced motion, the photo does not move', (tester) async {
      await tester.pumpMono(Builder(builder: card), around: const Around(reducedMotion: true));
      expect(tester.widget<SharedPhoto>(find.byType(SharedPhoto)).tag, 1);
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        for (final raw in photos(tester)) {
          expect(tester.getSize(find.byWidget(raw)).width, anyOf(100, 390));
        }
      }
      await tester.pumpAndSettle();
    });
  });

  testWidgets('image-frame/density: the text and the target of the action', (tester) async {
    for (final (density, text, target) in [(MonoDensity.pointer, 12.0, 24.0), (MonoDensity.touch, 13.0, 44.0)]) {
      for (final width in [200.0, 64.0]) {
        final photo = LateImage('$density $width');
        await tester.pumpMono(
          sized(width, MonoImageFrame(image: photo, alt: 'Hills')),
          around: Around(density: density),
        );
        photo.fail();
        await tester.pumpAndSettle();
        final action = width < 144 ? find.byType(MonoIconButton) : find.byType(MonoButton);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(target));
        if (width < 144) continue;
        final message = find.text('Cannot show the image');
        expect(tester.renderObject<RenderParagraph>(message).text.style!.fontSize, text);
      }
    }
  });

  testWidgets('image-frame/no-direct-feedback: only the action gives a moment', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final photo = LateImage('one');
    final moments = await tester.pumpMono(MonoImageFrame(image: photo, alt: 'Hills'));
    photo.fail();
    await tester.pumpAndSettle();
    expect(moments, isEmpty);
    await tester.tap(retry());
    await tester.pump();
    expect(moments.map((event) => event.source), ['button']);
    expect(calls.where((call) => call.startsWith('Haptic') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('a new image does not show the old one, and it can go away while it loads', (tester) async {
    final (one, two) = (LateImage('one'), LateImage('two'));
    await tester.pumpMono(MonoImageFrame(image: one, alt: 'Hills'));
    one.load();
    await tester.pumpAndSettle();
    await tester.pumpMono(MonoImageFrame(image: two, alt: 'Hills'), settle: false);
    expect(photos(tester), isEmpty);
    expect(shape(), findsOneWidget);
    two.fail();
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
    // With no image, it waits.
    await tester.pumpMono(const MonoImageFrame(image: null, alt: 'Hills'), settle: false);
    expect(shape(), findsOneWidget);
  });

  testWidgets('the content on the image fills the frame', (tester) async {
    await tester.pumpMono(
      const MonoImageFrame(
        image: SampleImage(1),
        alt: 'Hills',
        child: Align(alignment: AlignmentDirectional.bottomEnd, child: Text('1 of 5')),
      ),
    );
    expect(tester.getBottomRight(find.text('1 of 5')), tester.getBottomRight(frame()));
    expect(tester.spoken(), ['Hills', '1 of 5']);
  });

  final samples = <String, WidgetBuilder>{
    'failed': (context) => sized(200, const MonoImageFrame(image: BrokenImage(), alt: 'Hills')),
    'small': (context) => sized(64, const MonoImageFrame(image: BrokenImage(), alt: 'Hills')),
    'processing': (context) => sized(200, const MonoImageFrame(image: null, alt: 'Hills', processing: true)),
    'loaded': (context) => const MonoImageFrame(image: SampleImage(1), alt: 'Hills'),
  };
  sizeTests('image-frame', samples);
  contrastTests('image-frame', samples);
}
