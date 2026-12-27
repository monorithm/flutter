import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/pages.g.dart' as gallery;
import 'package:monorithm_ui/monorithm_ui.dart';

import '../tool/tour.dart';

void main() {
  testWidgets('the tour opens and scrolls each page, and it finds the errors', (tester) async {
    ({double now, double farthest, double end}) scroll = (now: 0, farthest: 0, end: 0);
    final steps = <Duration>{};
    final long = GalleryPage(
      title: 'Long',
      group: GalleryGroup.base,
      builder: (context) {
        final position = Scrollable.of(context).position;
        position.addListener(() {
          final pixels = position.pixels;
          scroll = (now: pixels, farthest: math.max(scroll.farthest, pixels), end: position.maxScrollExtent);
          steps.add(tester.binding.currentSystemFrameTimeStamp);
        });
        // The sample is wider than the screen, but the tour must scroll the page.
        return const SizedBox(
          height: 4000,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: 2000,
            maxWidth: 2000,
            minHeight: 500,
            maxHeight: 500,
            child: SingleChildScrollView(child: SizedBox(height: 900)),
          ),
        );
      },
    );
    final broken = GalleryPage(
      title: 'Broken',
      group: GalleryGroup.base,
      builder: (_) => Column(
        children: [
          const Row(children: [SizedBox(width: 5000, height: 10)]),
          Builder(
            builder: (_) => const MonoPhoneField(label: 'Phone', defaultCountry: 'UK'),
          ),
        ],
      ),
    );
    final badge = gallery.pages.singleWhere((page) => page.title == 'Badge');
    gallery.pages.addAll([long, broken]);
    addTearDown(() => gallery.pages.removeWhere([long, broken].contains));

    final lines = <String>[];
    final tour = Tour(pages: [badge, long, broken], rounds: TourRound.values, write: lines.add);
    await tester.pumpWidget(tour.app);
    // The tour writes the full text of each error to the log.
    final print = debugPrint;
    final log = <String>[];
    debugPrint = (text, {wrapWidth}) => log.add('$text');
    var isRunning = true;
    unawaited(tour.run().whenComplete(() => isRunning = false));
    for (var i = 0; isRunning && i < 4000; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    debugPrint = print;
    await tester.pumpAndSettle();

    expect(lines, everyElement(startsWith('TOUR ')));
    expect(log.join(), allOf(contains('A RenderFlex overflowed by'), contains('EXCEPTION CAUGHT BY WIDGETS LIBRARY')));
    expect(lines.last, 'TOUR END');
    expect(tour.visits.map((visit) => visit.name), [
      for (final _ in TourRound.values) ...['home', 'badge', 'long', 'broken'],
    ]);
    expect(scroll.end, greaterThan(3000));
    expect([scroll.farthest, scroll.now], [scroll.end, 0]);
    expect(lines, contains(startsWith('TOUR 1.2/3 long: no errors, scrolled ${tour.visits[2].distance.round()} px, ')));
    expect(tour.visits[10].distance, scroll.end);
    // Each step of this test takes the time of three frames, thus the display loses two. No frame comes before the first step of a scroll.
    final lost = [
      for (final visit in tour.visits)
        if (visit.name == 'long') visit.lostFrames,
    ];
    expect(lost.reduce((a, b) => a + b), 2 * (steps.length - 2 * TourRound.values.length));
    expect(lines, contains(startsWith('TOUR LOST 1. ')));
    expect(lines, contains(startsWith('TOUR SUMMARY 12 visits, 2 errors, a debug build, 60 frames for each second, ')));
    expect(lines, contains(startsWith('TOUR 3.3/3 broken: 2 errors, ')));
    // The two errors of the page come in each round, and no other page has one.
    expect(
      tour.errors,
      unorderedEquals([
        allOf(
          startsWith('broken (the usual look; a text of 200 %; right to left, light): '),
          contains('does not know the country "UK"'),
          contains('| lib/src/components/phone_field/phone_field.dart:'),
        ),
        allOf(contains('A RenderFlex overflowed by'), contains('| example/test/tour_test.dart:')),
      ]),
    );
    // The screen shows the result at the end.
    expect(find.text('Result of the tour'), findsWidgets);
    expect(find.text('Errors: 2'), findsOneWidget);
  });

  test('a frame that needs more time than the display gives is slow', () {
    FrameTiming frame({required int build, required int raster}) => FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: build,
      rasterStart: build,
      rasterFinish: build + raster,
      rasterFinishWallTime: build + raster,
    );
    final visit = TourVisit('badge', TourRound.usual);
    for (final (build, raster) in [(9000, 9000), (20000, 4000), (3000, 30500)]) {
      visit.addFrame(frame(build: build, raster: raster), const Duration(microseconds: 16667));
    }
    // One frame came in time, and one came after three frames of the display.
    for (final time in [17000, 50000]) {
      visit.addScrollStep(Duration(microseconds: time), const Duration(microseconds: 16667));
    }
    expect(visit.times, '2 of 3 frames slow, 2 lost, build 20.0 ms, raster 30.5 ms');
  });
}
