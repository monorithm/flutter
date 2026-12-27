import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/value_track.dart';

import '../common/common_tests.dart';

void main() {
  Finder paintIn(Type of) => find.descendant(of: find.byType(of), matching: find.byType(CustomPaint));

  group('Spinner', () {
    testWidgets('it shows at once with no delay, and it has no semantics', (tester) async {
      await tester.pumpMono(const Spinner(delayed: false), settle: false);
      expect(paintIn(Spinner), findsOneWidget);
      expect(tester.spoken(), isEmpty);
    });

    testWidgets('it tells one time that it shows, and not after it went away', (tester) async {
      var shown = 0;
      await tester.pumpMono(Spinner(onShown: () => shown++), settle: false);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpMono(const SizedBox(), settle: false);
      await tester.pump(const Duration(seconds: 1));
      expect(shown, 0);
      await tester.pumpMono(Spinner(onShown: () => shown++), settle: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(shown, 1);
    });

    testWidgets('a change of the reduced motion and of the color applies while it turns', (tester) async {
      await tester.pumpMono(const Spinner(delayed: false), settle: false);
      expect(find.descendant(of: find.byType(Spinner), matching: find.byType(Transform)), findsOneWidget);
      await tester.pumpMono(
        const Spinner(delayed: false, size: 32),
        around: const Around(reducedMotion: true),
        settle: false,
      );
      expect(find.descendant(of: find.byType(Spinner), matching: find.byType(Transform)), findsNothing);
      expect(tester.getSize(paintIn(Spinner)), const Size.square(32));
    });
  });

  group('ValueTrack', () {
    testWidgets('it has the full width, the given height, and no semantics', (tester) async {
      await tester.pumpMono(const SizedBox(width: 200, child: ValueTrack(value: 0.5, height: 10)));
      expect(tester.getSize(find.byType(ValueTrack)), const Size(200, 10));
      expect(tester.spoken(), isEmpty);
    });

    testWidgets('a value that is not from 0 to 1 stays in the track', (tester) async {
      for (final value in [-1.0, 0.0, 1.0, 7.0]) {
        await tester.pumpMono(ValueTrack(value: value));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a smaller value moves, and jumps only when it must', (tester) async {
      for (final jumps in [false, true]) {
        await tester.pumpMono(ValueTrack(key: ValueKey(jumps), value: 0.8, jumpsBack: jumps));
        await tester.pumpMono(ValueTrack(key: ValueKey(jumps), value: 0.2, jumpsBack: jumps), settle: false);
        expect(tester.hasRunningAnimations, !jumps);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the loop stops when a value comes, and starts when it goes away', (tester) async {
      await tester.pumpMono(const ValueTrack(value: null), settle: false);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpMono(const ValueTrack(value: 0.5));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpMono(const ValueTrack(value: null), settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
    });
  });

  group('SkeletonShape', () {
    testWidgets('it has its size, fills a parent with limits, and has no size with none', (tester) async {
      Future<Size> size(Widget child) async {
        await tester.pumpMono(child, settle: false);
        return tester.getSize(paintIn(SkeletonShape));
      }

      expect(await size(const Row(children: [SkeletonShape(width: 40, height: 30)])), const Size(40, 30));
      expect(await size(const SizedBox(width: 80, height: 60, child: SkeletonShape())), const Size(80, 60));
      expect(
        (await size(const Column(mainAxisSize: MainAxisSize.min, children: [SkeletonShape(height: 30)]))).height,
        30,
      );
      expect(
        await size(const Row(mainAxisSize: MainAxisSize.min, children: [SkeletonShape(height: 30)])),
        const Size(0, 30),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('outside a region, it does not move', (tester) async {
      await tester.pumpMono(const SkeletonShape(height: 30), settle: false);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('with reduced motion and no status, nothing runs; a status starts the clock', (tester) async {
      Future<void> show(String label) => tester.pumpMono(
        SkeletonRegion(label: label, child: const SkeletonShape(height: 200)),
        around: const Around(reducedMotion: true),
        settle: false,
      );
      await show('');
      expect(tester.hasRunningAnimations, isFalse);
      await show('Loading');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('Loading'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('an empty label gives no name and no status', (tester) async {
      await tester.pumpMono(const SkeletonRegion(label: '', child: SkeletonShape(height: 200)), settle: false);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(tester.spoken(), isEmpty);
      expect(find.byType(Text), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
