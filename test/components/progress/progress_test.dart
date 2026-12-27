import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/value_track.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/progress/progress.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

void main() {
  // n/a progress/forced-colors: Flutter has no forced colors.
  // n/a progress/always-on: a watch is out of the scope of this package.
  // n/a progress/xr: an XR headset is out of the scope of this package.
  // n/a progress/spinner-use: a rule for the app; the documentation of MonoSpinner tells it.
  // n/a progress/skeleton-use: a rule for the app; the documentation of MonoSkeleton tells it.
  // n/a progress/media-timeline: the timeline of a video is a slider and not this component.

  const second = Duration(seconds: 1);
  Finder bar() => find.byType(MonoProgressBar);
  Finder track() => find.byType(ValueTrack);
  Finder shape() => find.byType(SkeletonShape);
  Finder paint(Finder of) => find.descendant(of: of, matching: find.byType(CustomPaint));

  /// The left and the right edge of the fill, as a part of the track.
  (double, double) fill(WidgetTester tester, [Finder? of]) {
    final canvas = _Canvas();
    final box = tester.renderObject<RenderCustomPaint>(paint(of ?? track()));
    box.painter!.paint(canvas, box.size);
    final rect = canvas.rrects.last.$1;
    return (rect.left / box.size.width, rect.right / box.size.width);
  }

  Color fillColor(WidgetTester tester) {
    final canvas = _Canvas();
    final box = tester.renderObject<RenderCustomPaint>(paint(track()));
    box.painter!.paint(canvas, box.size);
    return canvas.rrects.last.$2.color;
  }

  /// The messages of the announcer.
  Future<List<String>> listen(WidgetTester tester, Future<void> Function() work) async {
    final told = <String>[];
    void look() {
      for (final node in tester.semantics.simulatedAccessibilityTraversal()) {
        final data = node.getSemanticsData();
        if (data.flagsCollection.isLiveRegion && data.label.isNotEmpty) {
          if (told.isEmpty || told.last != data.label) told.add(data.label);
        }
      }
    }

    await work();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      look();
    }
    return told;
  }

  group('bar', () {
    testWidgets('progress/role progress/name: a progress bar with its name and its values', (tester) async {
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading 3 photos', value: 0.64));
      final data = tester.semanticsOf(bar());
      expect(data.role, SemanticsRole.progressBar);
      expect((data.label, data.value), ('Uploading 3 photos', '64%'));
      expect((data.minValue, data.maxValue), ('0', '100'));
    });

    testWidgets('progress/value-text: the value in words, with a range of the app', (tester) async {
      await tester.pumpMono(
        const MonoProgressBar(label: 'Uploading a file', value: 96, max: 240, valueText: '96 of 240 KB'),
      );
      final data = tester.semanticsOf(bar());
      expect((data.label, data.value), ('Uploading a file, 96 of 240 KB', '40%'));
      expect(find.text('40%'), findsOneWidget);
      expect(fill(tester).$2, closeTo(0.4, 0.001));
    });

    testWidgets('progress/indeterminate: no value and no percentage', (tester) async {
      for (final value in [null, double.nan, double.infinity]) {
        await tester.pumpMono(MonoProgressBar(label: 'Preparing the export', value: value), settle: false);
        final data = tester.semanticsOf(bar());
        expect((data.label, data.value), ('Preparing the export', ''));
        expect(data.role, SemanticsRole.loadingSpinner);
        expect(find.textContaining('%'), findsNothing);
      }
    });

    testWidgets('progress/done: 100 % shows only at the maximum', (tester) async {
      for (final (value, text) in [(0.9999, '99%'), (0.29, '29%'), (0.57, '57%'), (1.0, '100%'), (-0.2, '0%')]) {
        await tester.pumpMono(MonoProgressBar(label: 'Uploading', value: value));
        expect(find.text(text), findsOneWidget, reason: '$value');
        await tester.pumpMono(MonoProgressBar(label: 'Uploading', value: value * 100, max: 100));
        expect(find.text(text), findsOneWidget, reason: '$value of 100');
      }
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading', value: 5, min: 10, max: 10));
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('a value above 1 with no maximum tells the app to give the maximum', (tester) async {
      final tells = throwsA(
        isA<AssertionError>().having((error) => error.message, 'message', contains('Give max, for example max: 100')),
      );
      expect(() => MonoProgressBar(label: 'Uploading', value: 40), tells);
      // The sum of small parts can be a little more than 1.
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading', value: 1 + 1e-9));
      expect(find.text('100%'), findsOneWidget);
      // The app gave the maximum, and it can become smaller than the value.
      for (final max in [100.0, 1.0]) {
        await tester.pumpMono(MonoProgressBar(label: 'Uploading', value: 120, max: max));
        expect(find.text('100%'), findsOneWidget, reason: 'The maximum is $max');
      }
    });

    testWidgets('progress/bar progress/label progress/density: the sizes and the colors', (tester) async {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          const MonoProgressBar(label: 'Uploading 3 photos', value: 0.64),
          around: Around(density: density),
        );
        final mono = tester.monoAt(bar());
        final label = tester.getRect(find.text('Uploading 3 photos'));
        final percent = tester.getRect(find.text('64%'));
        final line = tester.getRect(track());
        expect(line.height, 6);
        expect(line.top - label.bottom, 8);
        expect(label.left, line.left);
        expect(percent.right, line.right);
        TextStyle style(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
        expect(style('64%').fontSize, density == MonoDensity.pointer ? 13 : 14);
        expect(style('Uploading 3 photos').color, mono.color.fg);
        expect(style('64%').color, mono.color.fgMuted);
        expect(style('64%').fontFeatures, const [FontFeature.tabularFigures()]);
        expect(fillColor(tester), isSameColorAs(mono.color.accent));
      }
    });

    testWidgets('progress/value-sign progress/direction: the fill grows from the start side', (tester) async {
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading', value: 0.64));
      expect(fill(tester).$1, 0);
      expect(fill(tester).$2, closeTo(0.64, 0.001));
      await tester.pumpMono(
        const MonoProgressBar(label: 'Uploading', value: 0.64),
        around: const Around(direction: TextDirection.rtl, locale: Locale('ar', 'EG')),
      );
      expect(fill(tester).$1, closeTo(0.36, 0.001));
      expect(fill(tester).$2, 1);
      expect(tester.getRect(find.text('Uploading')).right, tester.getRect(track()).right);
      expect(tester.getRect(find.textContaining('\u0666\u0664')).left, tester.getRect(track()).left);
    });

    testWidgets('progress/bar-motion: a larger value moves with the spring, and a smaller one jumps', (tester) async {
      Future<void> show(double value) =>
          tester.pumpMono(MonoProgressBar(label: 'Uploading', value: value), settle: false);
      await show(0.2);
      await show(0.8);
      await tester.pump(const Duration(milliseconds: 60));
      expect(fill(tester).$2, inExclusiveRange(0.21, 0.8));
      await tester.pumpAndSettle();
      expect(fill(tester).$2, closeTo(0.8, 0.001));
      await show(0.1);
      expect(fill(tester).$2, closeTo(0.1, 0.001));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('progress/indeterminate-motion: from the start edge to the end edge in 1,500 ms', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          MonoProgressBar(key: ValueKey(direction), label: 'Preparing'),
          around: Around(direction: direction),
          settle: false,
        );
        final sign = direction == TextDirection.ltr ? 1 : -1;
        expect(fill(tester).$1, closeTo(-1.0 * sign, 0.01));
        await tester.pump(const Duration(milliseconds: 750));
        expect(fill(tester).$1, closeTo(0, 0.01));
        await tester.pump(const Duration(milliseconds: 375));
        expect(fill(tester).$1, closeTo(0.5 * sign, 0.01));
        await tester.pump(const Duration(milliseconds: 375));
        expect(fill(tester).$1, closeTo(-1.0 * sign, 0.01));
      }
    });

    testWidgets('progress/motion: with reduced motion, the bar jumps, and a bar with no value pulses', (tester) async {
      const around = Around(reducedMotion: true);
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading', value: 0.2), around: around);
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading', value: 0.8), around: around, settle: false);
      expect(fill(tester).$2, closeTo(0.8, 0.001));
      await tester.pumpMono(const MonoProgressBar(label: 'Uploading'), around: around, settle: false);
      expect(fill(tester), (0, 1));
      expect(fillColor(tester).a, closeTo(1, 0.01));
      await tester.pump(second);
      expect(fill(tester), (0, 1));
      expect(fillColor(tester).a, closeTo(0.4, 0.01));
      await tester.pump(second);
      expect(fillColor(tester).a, closeTo(1, 0.01));
    });

    testWidgets('progress/announce-once: the task one time, then the result one time', (tester) async {
      Future<void> show(double value) =>
          tester.pumpMono(MonoProgressBar(label: 'Uploading', value: value, resultLabel: 'Uploaded'), settle: false);
      expect(await listen(tester, () => show(0.1)), ['Uploading']);
      expect(await listen(tester, () => show(0.6)), isEmpty);
      // The sum of ten times 0.1 is a little less than 1.
      final sum = List.filled(10, 0.1).fold(0.0, (sum, part) => sum + part);
      expect(sum, lessThan(1));
      expect(await listen(tester, () => show(sum)), ['Uploaded']);
      expect(find.text('100%'), findsOneWidget);
    });
  });

  group('spinner', () {
    testWidgets('progress/spinner-delay progress/size: it shows after 400 ms, and the layout does not change', (
      tester,
    ) async {
      await tester.pumpMono(const MonoSpinner(label: 'Saving'), settle: false);
      expect(paint(find.byType(Spinner)), findsNothing);
      final size = tester.getSize(find.byType(MonoSpinner));
      await tester.pump(const Duration(milliseconds: 390));
      expect(paint(find.byType(Spinner)), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(paint(find.byType(Spinner)), findsOneWidget);
      expect(tester.getSize(find.byType(MonoSpinner)), size);
    });

    testWidgets('progress/spinner-name: a text tells the activity one time, after the delay', (tester) async {
      await tester.pumpMono(const MonoSpinner(label: 'Saving'), settle: false);
      expect(tester.spoken(), isNot(contains('Saving')));
      expect(await listen(tester, () => tester.pump(const Duration(milliseconds: 400))), ['Saving']);
      expect(tester.semanticsOf(find.byType(Spinner)).label, 'Saving');
    });

    testWidgets('progress/spinner progress/spinner-direction: the icon size, the text color, clockwise in 1 s', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        const color = Color.from(alpha: 1, red: 0, green: 1, blue: 0);
        await tester.pumpMono(
          DefaultTextStyle.merge(
            style: const TextStyle(color: color),
            child: MonoSpinner(key: ValueKey(direction), label: 'Saving'),
          ),
          around: Around(direction: direction),
          settle: false,
        );
        await tester.pump(const Duration(milliseconds: 410));
        await tester.pump();
        expect(tester.getSize(paint(find.byType(Spinner))), const Size.square(20));
        double turn() {
          final matrix = tester
              .widget<Transform>(find.descendant(of: find.byType(Spinner), matching: find.byType(Transform)))
              .transform;
          return math.atan2(matrix.entry(1, 0), matrix.entry(0, 0));
        }

        final start = turn();
        await tester.pump(const Duration(milliseconds: 250));
        expect((turn() - start) % (2 * math.pi), closeTo(math.pi / 2, 0.01));
        await tester.pump(const Duration(milliseconds: 750));
        expect(turn(), closeTo(start, 0.01));
        final canvas = _Canvas();
        tester.renderObject<RenderCustomPaint>(paint(find.byType(Spinner))).painter!.paint(canvas, const Size(20, 20));
        expect(canvas.arcs.last.color, isSameColorAs(color));
        expect(canvas.arcs.last.strokeWidth, 2);
      }
    });

    testWidgets('progress/motion: with reduced motion, it does not turn, and it pulses', (tester) async {
      await tester.pumpMono(
        const MonoSpinner(label: 'Saving'),
        around: const Around(reducedMotion: true),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.descendant(of: find.byType(Spinner), matching: find.byType(Transform)), findsNothing);
      final values = <double>[];
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        values.add(
          tester.widget<Opacity>(find.descendant(of: find.byType(Spinner), matching: find.byType(Opacity))).opacity,
        );
      }
      expect(values.reduce(math.min), closeTo(0.4, 0.001));
      expect(values.reduce(math.max), closeTo(1, 0.001));
    });
  });

  group('skeleton', () {
    Widget skeleton({
      bool loading = true,
      Widget? child,
      Size size = const Size(300, 200),
      String? status,
      String? result,
      Key? key,
    }) => MonoSkeleton(
      key: key,
      label: 'Loading products',
      loading: loading,
      statusLabel: status,
      resultLabel: result,
      shapes: SizedBox.fromSize(size: size, child: const MonoSkeletonShape.media(radius: 12)),
      child: child ?? const Text('24 products'),
    );

    ({Color fill, Shader? light, RRect shape}) look(WidgetTester tester, [Finder? of]) {
      final canvas = _Canvas();
      final box = tester.renderObject<RenderCustomPaint>(paint(of ?? shape()));
      box.painter!.paint(canvas, box.size);
      return (
        fill: canvas.rrects.first.$2.color,
        light: canvas.rrects.length > 1 ? canvas.rrects.last.$2.shader : null,
        shape: canvas.rrects.first.$1,
      );
    }

    testWidgets('progress/skeleton-busy progress/name: the region has a name, and the shapes have none', (
      tester,
    ) async {
      await tester.pumpMono(skeleton(), settle: false);
      expect(tester.spoken(), ['Loading products']);
      await tester.pumpMono(skeleton(loading: false), settle: false);
      await tester.pump(second);
      expect(tester.spoken(), ['24 products']);
    });

    testWidgets('progress/announce-once: the load one time, then the result', (tester) async {
      final load = await listen(tester, () => tester.pumpMono(skeleton(result: '24 products'), settle: false));
      expect(load, ['Loading products']);
      final result = await listen(
        tester,
        () => tester.pumpMono(skeleton(result: '24 products', loading: false), settle: false),
      );
      expect(result, ['24 products']);
    });

    testWidgets('progress/skeleton-shape progress/size: the color, the radius, and the height of a line', (
      tester,
    ) async {
      for (final textSize in [1.0, 2.0]) {
        await tester.pumpMono(
          const MonoSkeleton(
            label: 'Loading',
            loading: true,
            shapes: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MonoSkeletonShape(widthFactor: 0.5),
                MonoSkeletonShape(size: MonoTextSize.title3),
                MonoSkeletonShape.media(width: 40, height: 40, radius: 9999),
              ],
            ),
          ),
          around: Around(textSize: textSize),
          settle: false,
        );
        final mono = tester.monoAt(shape().first);
        expect(tester.getTopLeft(paint(shape().at(0))).dx, tester.getTopLeft(find.byType(MonoSkeleton)).dx);
        expect(tester.getSize(paint(shape().at(0))), Size(195, mono.metrics(MonoTextSize.body).lineHeight * textSize));
        expect(tester.getSize(paint(shape().at(1))).height, mono.metrics(MonoTextSize.title3).lineHeight * textSize);
        expect(look(tester, shape().at(0)).fill, isSameColorAs(mono.color.selected));
        expect(look(tester, shape().at(0)).shape.tlRadiusX, 6);
        expect(look(tester, shape().at(2)).shape.tlRadiusX, 20);
      }
    });

    testWidgets('progress/shimmer progress/shimmer-stop: it moves for 5 s, then a status text shows', (tester) async {
      await tester.pumpMono(skeleton(status: 'The load takes longer'), settle: false);
      final size = tester.getSize(find.byType(MonoSkeleton));
      await tester.pump(const Duration(milliseconds: 300));
      expect(look(tester).light, isNotNull);
      await tester.pump(const Duration(milliseconds: 4600));
      expect(look(tester).light, isNotNull);
      expect(find.text('The load takes longer'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(look(tester).light, isNull);
      expect(find.text('The load takes longer'), findsOneWidget);
      expect(tester.getSize(find.byType(MonoSkeleton)), size);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.spoken(), isNot(contains('The load takes longer | The load takes longer')));
    });

    testWidgets('progress/shimmer-direction: from the start edge to the end edge', (tester) async {
      // The band has its light in the middle: compare the color of the picture at the two sides.
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          skeleton(key: ValueKey(direction)),
          around: Around(direction: direction),
          settle: false,
        );
        final places = <double>[];
        for (var i = 0; i < 2; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          final box = tester.renderObject<RenderCustomPaint>(paint(shape()));
          final painter = box.painter!;
          places.add((await tester.runAsync(() => _brightest(painter, box.size)))!);
        }
        expect(places[1] > places[0], direction == TextDirection.ltr, reason: '$direction $places');
      }
    });

    testWidgets('progress/motion: with reduced motion, no shimmer, and the status text shows after 5 s', (
      tester,
    ) async {
      await tester.pumpMono(skeleton(), around: const Around(reducedMotion: true), settle: false);
      await tester.pump(second);
      expect(look(tester).light, isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('Loading products'), findsOneWidget);
    });

    testWidgets('progress/status-room: one line in a low region, and no text in a narrow one', (tester) async {
      const long = 'The load of the products takes longer than usual, please wait';
      for (final (size, textSize, shows) in [
        (const Size(200, 60), 1.0, true),
        (const Size(90, 200), 1.0, false),
        (const Size(150, 200), 2.0, false),
      ]) {
        await tester.pumpMono(
          skeleton(key: ValueKey(size), size: size, status: long),
          around: Around(textSize: textSize),
          settle: false,
        );
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();
        expect(find.text(long), shows ? findsOneWidget : findsNothing, reason: '$size');
        if (!shows) continue;
        expect(tester.renderObject<RenderParagraph>(find.text(long)).maxLines, 1);
        final region = tester.getRect(find.byType(MonoSkeleton));
        final text = tester.getRect(find.text(long));
        expect(region.expandToInclude(text), region);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('progress/target: a press on the status text goes to the content below', (tester) async {
      await tester.pumpMono(skeleton(), settle: false);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      final text = find.text('Loading products');
      final hit = tester.hitTestOnBinding(tester.getCenter(text)).path.map((entry) => entry.target);
      expect(hit, contains(tester.renderObject(paint(shape()))));
      expect(hit, isNot(contains(tester.renderObject(text))));
    });

    testWidgets('the status text has a contrast of 4.5 on a shape', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          skeleton(key: ValueKey(brightness)),
          around: Around(brightness: brightness),
          settle: false,
        );
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();
        await expectTextContrast(tester);
        final mono = tester.monoAt(find.text('Loading products'));
        final box = tester.widget<DecoratedBox>(
          find.ancestor(of: find.text('Loading products'), matching: find.byType(DecoratedBox)).first,
        );
        expect((box.decoration as BoxDecoration).color, mono.color.surface);
      }
    });

    testWidgets('progress/focus-stays: a new load gives the focus to the next control', (tester) async {
      Widget page({required bool loading}) => FocusHome(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MonoButton(onPressed: () {}, child: const Text('Before')),
            skeleton(
              loading: loading,
              child: MonoButton(onPressed: () {}, child: const Text('Product')),
            ),
            MonoButton(onPressed: () {}, child: const Text('After')),
          ],
        ),
      );
      await tester.pumpMono(page(loading: false));
      await tester.tab(times: 2);
      await tester.pumpMono(page(loading: true), settle: false);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(find.descendant(of: find.byWidget(focused.widget), matching: find.text('After')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a region in a region has no shimmer, name, or status of its own', (tester) async {
      await tester.pumpMono(
        SkeletonRegion(
          label: 'Loading 2 cards',
          child: Row(
            children: [
              for (final name in ['One', 'Two'])
                Expanded(
                  child: SkeletonRegion(label: name, child: const SkeletonShape(height: 120)),
                ),
            ],
          ),
        ),
        settle: false,
      );
      expect(tester.spoken(), ['Loading 2 cards']);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('One'), findsNothing);
      expect(find.text('Loading 2 cards'), findsOneWidget);
    });
  });

  final samples = <String, WidgetBuilder>{
    'bar': (context) => const MonoProgressBar(
      label: 'Uploading three photos of the new product to the shop',
      value: 0.64,
      valueText: '96 of 240 KB',
    ),
    'indeterminate': (context) => const MonoProgressBar(label: 'Preparing the export of all orders of the last year'),
    'spinner': (context) => const MonoSpinner(label: 'Saving'),
    'skeleton': (context) => const MonoSkeleton(
      label: 'Loading the products of the shop',
      loading: true,
      shapes: Column(children: [MonoSkeletonShape(), MonoSkeletonShape(widthFactor: 0.5)]),
    ),
  };

  testWidgets('progress/keyboard progress/focus progress/moment progress/no-direct-feedback progress/no-disabled: '
      'no focus, no press, no moment, and no feedback', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final MapEntry(key: name, value: build) in samples.entries) {
      final moments = await tester.pumpMono(Builder(key: ValueKey(name), builder: build), settle: false);
      calls.clear();
      await tester.pump(second);
      await tester.tapAt(const Offset(195, 422));
      await tester.tab();
      await tester.pump(const Duration(seconds: 6));
      final focused = FocusManager.instance.primaryFocus;
      expect(focused is FocusScopeNode || focused?.context == null, isTrue, reason: '$name: $focused');
      expect(moments, isEmpty);
      expect(calls.where((call) => call.startsWith('Haptic') || call.startsWith('SystemSound')), isEmpty);
      expect(tester.semanticsOf(find.byKey(ValueKey(name))).flagsCollection.isEnabled, Tristate.none);
    }
  });

  testWidgets('progress/animate: the motion changes no size', (tester) async {
    for (final MapEntry(key: name, value: build) in samples.entries) {
      await tester.pumpMono(Builder(key: ValueKey(name), builder: build), settle: false);
      final size = tester.getSize(find.byKey(ValueKey(name)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 130));
        expect(tester.getSize(find.byKey(ValueKey(name))), size, reason: name);
      }
    }
  });

  testWidgets('it goes away in the middle of a motion', (tester) async {
    for (final build in samples.values) {
      await tester.pumpMono(Builder(builder: build), settle: false);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpMono(const SizedBox(), settle: false);
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
    }
  });

  sizeTests('progress', samples);
  contrastTests('progress', samples);
}

/// The center of the light on a dark ground, from 0 to 1.
Future<double> _brightest(CustomPainter painter, Size size) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = (await image.toByteData())!;
  final row = size.height ~/ 2 * image.width;
  var best = -1;
  var sum = 0.0;
  var count = 0;
  for (var x = 0; x < image.width; x++) {
    final value = data.getUint8((row + x) * 4);
    if (value > best) {
      best = value;
      sum = 0;
      count = 0;
    }
    if (value == best) {
      sum += x;
      count++;
    }
  }
  image.dispose();
  picture.dispose();
  return sum / count / image.width;
}

/// Keeps the shapes that a painter draws.
class _Canvas extends Fake implements Canvas {
  final List<(RRect, Paint)> rrects = [];
  final List<Paint> arcs = [];

  @override
  void save() {}
  @override
  void restore() {}
  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) {}
  @override
  void drawRect(Rect rect, Paint paint) {}
  @override
  void drawRRect(RRect rrect, Paint paint) => rrects.add((rrect, Paint.from(paint)));
  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) =>
      arcs.add(Paint.from(paint));
}
