import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/gallery/gallery_parts.dart';

import '../../common/common_tests.dart';
import 'gallery_samples.dart';

/// The forms of a page.
enum _Form { child, slivers, actions, still }

void main() {
  makePhotos();

  Widget travelBag() => MonoGallery(key: UniqueKey(), title: 'Travel bag', photos: photos(4));
  const text = Text('Made of canvas');
  final pressed = <String>[];
  setUp(pressed.clear);
  Widget button(String name) => MonoButton(onPressed: () => pressed.add(name), child: Text(name));

  Widget page(_Form form, {Widget? gallery, double? maxWidth}) {
    final parts = [gallery ?? travelBag(), text, button('Save')];
    final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: parts);
    return switch (form) {
      _Form.slivers => MonoPageBody.slivers(
        maxWidth: maxWidth,
        slivers: [
          SliverToBoxAdapter(child: parts.first),
          SliverList.list(children: parts.sublist(1)),
          const SliverToBoxAdapter(child: SizedBox(height: 900)),
        ],
      ),
      _Form.still => MonoPageBody(maxWidth: maxWidth, scrolls: false, child: column),
      _ => MonoPageBody(
        maxWidth: maxWidth,
        actionBar: form == _Form.actions ? MonoActionBar(primary: button('Buy')) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [column, const SizedBox(height: 900)]),
      ),
    };
  }

  Future<void> show(WidgetTester tester, Widget page, {Around around = const Around()}) async {
    // Closes the viewer of the last page.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpMono(page, around: around, alignment: null);
    await tester.pumpAndSettle();
  }

  for (final form in _Form.values) {
    testWidgets('gallery/swipe: in a page, the photo goes over the margin to the two edges (${form.name})', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        await show(tester, page(form), around: Around(direction: direction));
        final photo = tester.getRect(frame);
        expect((photo.left, photo.right, photo.height), (0, 390, 390 / 0.8));
        final line = tester.getRect(find.text('Made of canvas'));
        expect(direction == TextDirection.ltr ? line.left : line.right, direction == TextDirection.ltr ? 16 : 374);
        expect(tester.getCenter(find.byType(PhotoDots)).dx, 195);
      }
    });

    testWidgets('gallery/swipe: a press and a swipe operate also in the margin (${form.name})', (tester) async {
      for (final x in [0.0, 5.0, 385.0, 389.9]) {
        await show(tester, page(form));
        await tester.tapAt(Offset(x, 300));
        await tester.pumpAndSettle();
        expect(viewer, findsOne, reason: 'A press at $x');
      }
      await show(tester, page(form));
      await tester.dragFrom(const Offset(385, 300), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(counter(tester), '2 / 4');
      await tester.dragFrom(const Offset(5, 300), const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(counter(tester), '1 / 4');
      if (form == _Form.still) return;
      await tester.dragFrom(const Offset(5, 300), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(frame).top, lessThan(-100), reason: 'The page scrolls');
      expect(viewer, findsNothing);
    });

    testWidgets('the margin next to other content gives no press (${form.name})', (tester) async {
      await show(tester, page(form));
      await tester.tapAt(Offset(5, tester.getCenter(find.text('Save')).dy));
      await tester.tapAt(Offset(5, tester.getRect(frame).top - 5));
      await tester.pumpAndSettle();
      expect(pressed, isEmpty);
      expect(viewer, findsNothing);
      await tester.tap(find.text('Save'));
      expect(pressed, ['Save']);
    });
  }

  testWidgets('the margin next to the action bar gives no press to the photo below the bar', (tester) async {
    await show(tester, page(_Form.actions), around: const Around(size: Size(390, 420)));
    final buy = tester.getRect(find.text('Buy'));
    expect(tester.getRect(frame).bottom, greaterThan(buy.bottom));
    for (final x in [5.0, 385.0]) {
      await tester.tapAt(Offset(x, buy.center.dy));
    }
    await tester.pumpAndSettle();
    expect(pressed, isEmpty);
    expect(viewer, findsNothing);
  });

  testWidgets('a part of the app that takes the presses away also takes them in the margin', (tester) async {
    await show(tester, page(_Form.child, gallery: IgnorePointer(child: travelBag())));
    for (final x in [5.0, 195.0]) {
      await tester.tapAt(Offset(x, 300));
    }
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
  });

  testWidgets('gallery/swipe: in a card, in a column, in a scroll view, and in a wide window, the gallery stays in its '
      'place', (tester) async {
    final places = <String, (Widget Function(Widget gallery), Rect Function(double top))>{
      'a card': ((gallery) => MonoCard(children: [gallery]), (top) => Rect.fromLTRB(32, top, 358, top)),
      'the media of a card': (
        (gallery) => MonoCard(children: [MonoCardMedia(child: gallery)]),
        (top) => Rect.fromLTRB(16, top, 374, top),
      ),
      'a column of a row': (
        (gallery) => Row(
          children: [
            Expanded(child: gallery),
            const Expanded(child: text),
          ],
        ),
        (top) => Rect.fromLTRB(16, top, 195, top),
      ),
      'a padding': (
        (gallery) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: gallery),
        (top) => Rect.fromLTRB(20, top, 370, top),
      ),
      'a clip': ((gallery) => ClipRect(child: gallery), (top) => Rect.fromLTRB(16, top, 374, top)),
      'a list': (
        (gallery) => SizedBox(
          height: 600,
          child: ListView(padding: EdgeInsets.zero, children: [gallery]),
        ),
        (top) => Rect.fromLTRB(16, top, 374, top),
      ),
      'a swipe': (
        (gallery) => SizedBox(height: 600, child: PageView(children: [gallery])),
        (top) => Rect.fromLTRB(16, top, 374, top),
      ),
    };
    for (final form in _Form.values) {
      for (final MapEntry(key: name, value: (around, place)) in places.entries) {
        await show(tester, page(form, gallery: around(travelBag())));
        final photo = tester.getRect(frame);
        final expected = place(photo.top);
        expect((photo.left, photo.right), (expected.left, expected.right), reason: '$name, ${form.name}');
      }
      await show(tester, page(form), around: const Around(size: wide));
      expect(tester.getRect(find.byType(PhotoThumbnails)).left, 24 - 4, reason: 'A wide window, ${form.name}');
      expect(tester.getRect(frame).right, wide.width - 24, reason: 'A wide window, ${form.name}');
    }
  });

  testWidgets('in a wide window, the photo next to the text of the item is not higher than the window', (tester) async {
    for (final size in [Windows.landscape.flipped, Windows.tablet, Windows.desktop]) {
      final gallery = travelBag();
      await show(
        tester,
        MonoPageBody(
          child: Builder(
            builder: (context) => switch (MonoWindow.of(context).layout) {
              MonoLayout.phone => Column(children: [gallery, text]),
              _ => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: context.mono.space.x6,
                children: [
                  Expanded(child: gallery),
                  const Expanded(child: text),
                ],
              ),
            },
          ),
        ),
        around: Around(size: size),
      );
      expect(tester.getRect(frame).bottom, lessThan(size.height), reason: '$size');
      expect(tester.getRect(find.text('Made of canvas')).bottom, lessThan(size.height), reason: '$size');
    }
  });

  testWidgets('gallery/swipe: in a sheet above a page, the gallery stays in its place', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => MonoPageBody(
          child: MonoButton(
            onPressed: () => showMonoSheet<void>(context: context, title: 'Photos', builder: (_) => travelBag()),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final photo = tester.getRect(frame);
    expect((photo.left, photo.right), (16, 374));
  });

  testWidgets('gallery/swipe: the photo stays out of the safe area at a side, and it leaves a narrow column', (
    tester,
  ) async {
    const around = Around(size: Size(700, 1000), padding: EdgeInsets.only(left: 40));
    for (final form in _Form.values) {
      for (final maxWidth in [null, 420.0]) {
        await show(tester, page(form, maxWidth: maxWidth), around: around);
        final photo = tester.getRect(frame);
        expect((photo.left, photo.right), (40, 700), reason: '${form.name}, $maxWidth');
        final side = maxWidth == null ? 16 : (700 - 40 - maxWidth) / 2;
        expect(tester.getRect(find.text('Made of canvas')).left, 40 + side);
        for (final (x, opens) in [(35.0, false), (45.0, true)]) {
          await tester.tapAt(Offset(x, 200));
          await tester.pumpAndSettle();
          expect(viewer, opens ? findsOne : findsNothing, reason: 'A press at $x, ${form.name}, $maxWidth');
        }
      }
    }
  });

  testWidgets('gallery/swipe: when the window becomes wider, the photo keeps its two edges', (tester) async {
    for (final form in _Form.values) {
      final here = page(form, maxWidth: 420);
      for (final width in [500.0, 600.0, 700.0]) {
        await tester.pumpMono(here, around: Around(size: Size(width, 1000)), alignment: null);
        await tester.pumpAndSettle();
        final photo = tester.getRect(frame);
        expect((photo.left, photo.right), (0, width), reason: form.name);
      }
    }
  });

  testWidgets('on an iPhone, the swipe from the start edge goes back, also on the photo', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(const Text('First page'), alignment: null, navigatorKey: navigator);
    navigator.currentState!.push(MonoPageRoute<void>(builder: (_) => page(_Form.child)));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(5, 300), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('First page'), findsOne);
    expect(frame, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  group('with a mouse,', () {
    const around = Around(density: MonoDensity.pointer);
    late TestGesture mouse;
    Future<void> press(WidgetTester tester, Offset at, {Offset by = Offset.zero}) async {
      await mouse.moveTo(at);
      // The scrollbar and the arrows start to show.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await mouse.down(at);
      await mouse.moveBy(by);
      await mouse.up();
      await tester.pumpAndSettle();
    }

    Future<void> start(WidgetTester tester) async {
      await show(tester, page(_Form.child), around: around);
      mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
    }

    testWidgets('gallery/arrows: an arrow starts 12 px from the edge of the page, and the photo is next to it', (
      tester,
    ) async {
      await start(tester);
      final height = tester.getCenter(frame).dy;
      await press(tester, Offset(390 - 13, height));
      expect(viewer, findsNothing);
      expect(counter(tester), '2 / 4');
      await press(tester, Offset(390 - 11, height));
      expect(viewer, findsOne);
    });

    testWidgets('the scrollbar at the edge of the page takes the press', (tester) async {
      await start(tester);
      await press(tester, Offset(386, tester.getCenter(frame).dy), by: const Offset(0, 100));
      expect(viewer, findsNothing);
      expect(tester.getRect(frame).top, lessThan(-100));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });
}
