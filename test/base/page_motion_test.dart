// The base must also operate below an app with Material.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show MaterialApp, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/destination_stack.dart';
import 'package:monorithm_ui/src/app/mono_app.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/open_surfaces.dart';
import 'package:monorithm_ui/src/app/page_look.dart';
import 'package:monorithm_ui/src/app/shared_photo.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

const Around _computer = Around(size: Windows.desktop, density: MonoDensity.pointer);

/// A page with its name in the center.
class _Named extends StatelessWidget {
  const _Named(this.name, {this.asks = false, this.child});

  final String name;
  final bool asks;
  final Widget? child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !asks,
    child: Center(child: child ?? Text(name)),
  );
}

void main() {
  final navigatorKey = GlobalKey<NavigatorState>();
  final innerKey = GlobalKey<NavigatorState>();

  Route<void> route(String name, {bool asks = false, bool cover = false, MonoPageMotion? motion, Widget? child}) =>
      MonoPageRoute<void>(
        fullscreenDialog: cover,
        motion: motion ?? MonoPageMotion.page,
        builder: (_) => _Named(name, asks: asks, child: child),
      );

  Future<void> show(WidgetTester tester, {Around around = const Around(), Widget? home}) =>
      tester.pumpMono(home ?? const _Named('one'), around: around, alignment: null, navigatorKey: navigatorKey);

  /// Opens a page and stops [after] its start.
  Future<void> push(WidgetTester tester, Route<void> route, {Duration? after, GlobalKey<NavigatorState>? key}) async {
    (key ?? navigatorKey).currentState!.push(route);
    await tester.pump();
    if (after == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(after);
    }
  }

  PageCanvas pageOf(WidgetTester tester, String name) =>
      tester.widget(find.ancestor(of: find.text(name), matching: find.byType(PageCanvas)).first);

  double opacityOf(WidgetTester tester, String name) => pageOf(tester, name).opacity;

  double dx(WidgetTester tester, String name) => tester.getCenter(find.text(name)).dx;
  double dy(WidgetTester tester, String name) => tester.getCenter(find.text(name)).dy;

  group('push', () {
    testWidgets('the page below becomes darker, and it is light again at the end', (tester) async {
      await show(tester, around: const Around(brightness: Brightness.light));
      await push(tester, route('two'), after: const Duration(milliseconds: 350));
      expect(pageOf(tester, 'two').veil.a, closeTo(0.3, 0.01));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(dx(tester, 'one'), 195);
    });

    testWidgets('a page goes out in 280 ms', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 279));
      expect(find.text('two'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(find.text('two'), findsNothing);
    });

    testWidgets('a page that turns back before its end does not jump', (tester) async {
      await show(tester);
      await push(tester, route('two'), after: const Duration(milliseconds: 120));
      final before = dx(tester, 'two');
      navigatorKey.currentState!.pop();
      await tester.pump();
      expect(dx(tester, 'two'), closeTo(before, 1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(dx(tester, 'two') - before, inInclusiveRange(0, 80));
      await tester.pumpAndSettle();
    });

    testWidgets('a cover comes from the bottom edge, and the page below stays', (tester) async {
      await show(tester);
      final center = tester.getCenter(find.text('one'));
      await push(tester, route('two', cover: true), after: const Duration(milliseconds: 1));
      expect(dy(tester, 'two') - center.dy, greaterThan(750));
      expect(dx(tester, 'two'), center.dx);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getCenter(find.text('one')), center);
      await tester.pump(const Duration(milliseconds: 190));
      expect(dy(tester, 'two'), greaterThan(center.dy));
      await tester.pump(const Duration(milliseconds: 10));
      expect(dy(tester, 'two'), center.dy);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
    });
  });

  group('back swipe on iOS', () {
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    Future<TestGesture> swipe(WidgetTester tester, double to, {bool rtl = false}) async {
      final finger = await tester.startGesture(Offset(rtl ? 388 : 2, 400));
      final sign = rtl ? -1 : 1;
      // The first movement starts the drag, and it is not a part of the distance.
      await finger.moveBy(Offset(9.0 * sign, 0));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveBy(Offset(to / 10 * sign, 0));
      }
      await tester.pump(const Duration(milliseconds: 100));
      return finger;
    }

    testWidgets('the page follows the finger, and goes away after one half', (tester) async {
      for (final direction in TextDirection.values) {
        final rtl = direction == TextDirection.rtl;
        await show(tester, around: Around(direction: direction));
        await push(tester, route('two'));
        final finger = await swipe(tester, 220, rtl: rtl);
        expect((dx(tester, 'two') - 195) * (rtl ? -1 : 1), closeTo(220, 1));
        expect((dx(tester, 'one') - 195) * (rtl ? -1 : 1), closeTo(-0.3 * (390 - 220), 1));
        await finger.up();
        await tester.pumpAndSettle();
        expect(find.text('two'), findsNothing);
        expect(dx(tester, 'one'), 195);
        expect(navigatorKey.currentState!.userGestureInProgress, isFalse);
      }
    }, variant: ios);

    testWidgets('the page comes back before one half', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      final finger = await swipe(tester, 120);
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(dx(tester, 'two'), inExclusiveRange(195, 315));
      await tester.pumpAndSettle();
      expect(dx(tester, 'two'), 195);
      expect(navigatorKey.currentState!.userGestureInProgress, isFalse);
    }, variant: ios);

    testWidgets('a fast swipe decides alone', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      await tester.flingFrom(const Offset(2, 400), const Offset(100, 0), 1500);
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
    }, variant: ios);

    testWidgets('a scroll up or down from the edge does not move the page', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      await tester.dragFrom(const Offset(2, 400), const Offset(30, 200));
      await tester.pump();
      expect(dx(tester, 'two'), 195);
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
    }, variant: ios);

    testWidgets('a page with a question does not follow the finger', (tester) async {
      await show(tester);
      await push(tester, route('two', asks: true));
      final finger = await swipe(tester, 300);
      expect(dx(tester, 'two'), 195);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
    }, variant: ios);

    testWidgets('a cover does not follow the finger', (tester) async {
      await show(tester);
      await push(tester, route('two', cover: true));
      final finger = await swipe(tester, 300);
      expect(dx(tester, 'two'), 195);
      await finger.up();
      await tester.pumpAndSettle();
    }, variant: ios);

    testWidgets('only the page of the inner navigator moves', (tester) async {
      await show(tester);
      await push(tester, route('outer', child: _inner(innerKey, 'inner one')));
      await push(tester, route('inner two'), key: innerKey);
      final finger = await swipe(tester, 300);
      expect(dx(tester, 'inner two'), closeTo(195 + 300, 1));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('inner two'), findsNothing);
      expect(find.text('inner one'), findsOneWidget);

      // On the first page of the inner navigator, the page around it moves.
      final second = await swipe(tester, 300);
      expect(dx(tester, 'inner one'), closeTo(195 + 300, 1));
      await second.up();
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(find.text('inner one'), findsNothing);
    }, variant: ios);

    testWidgets('a question of an inner page also stops the page around it', (tester) async {
      await show(tester);
      await push(tester, route('outer', child: _inner(innerKey, 'inner one')));
      await push(tester, route('inner two', asks: true), key: innerKey);
      final finger = await swipe(tester, 300);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('inner two'), findsOneWidget);
    }, variant: ios);

    testWidgets('a page that the app closes during the swipe goes away one time', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      final finger = await swipe(tester, 100);
      navigatorKey.currentState!.pop();
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(20, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(find.text('one'), findsOneWidget);
      expect(navigatorKey.currentState!.userGestureInProgress, isFalse);
    }, variant: ios);

    testWidgets('with reduced motion, the page does not move', (tester) async {
      await show(tester, around: const Around(reducedMotion: true));
      await push(tester, route('two'));
      final finger = await swipe(tester, 300);
      expect(dx(tester, 'two'), 195);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
    }, variant: ios);

    testWidgets('there is no swipe on Android', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      final finger = await swipe(tester, 300);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('back gesture of Android', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);

    Future<void> send(WidgetTester tester, String method, [double progress = 0, bool button = false]) async {
      final message = const StandardMethodCodec().encodeMethodCall(
        MethodCall(
          method,
          method.startsWith('commit') || method.startsWith('cancel')
              ? null
              : {
                  'touchOffset': button ? null : [5.0, 300.0],
                  'progress': progress,
                  'swipeEdge': 0,
                },
        ),
      );
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/backgesture', message, (_) {});
      await tester.pump();
    }

    testWidgets('the page follows the gesture, and comes back after a cancel', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.4);
      expect(dx(tester, 'two'), closeTo(195 + 0.4 * 390, 1));
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(dx(tester, 'two'), 195);
      expect(navigatorKey.currentState!.userGestureInProgress, isFalse);
    }, variant: android);

    testWidgets('the page goes away from the place of the gesture', (tester) async {
      await show(tester);
      await push(tester, route('two'));
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.4);
      final before = dx(tester, 'two');
      await send(tester, 'commitBackGesture');
      expect(dx(tester, 'two'), closeTo(before, 1));
      await tester.pump(const Duration(milliseconds: 32));
      expect(dx(tester, 'two'), greaterThan(before));
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(navigatorKey.currentState!.userGestureInProgress, isFalse);
    }, variant: android);

    testWidgets('a question gets a normal Back', (tester) async {
      await show(tester);
      var questions = 0;
      await push(
        tester,
        MonoPageRoute<void>(
          builder: (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (_, _) => questions++,
            child: const Center(child: Text('two')),
          ),
        ),
      );
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.4);
      expect(dx(tester, 'two'), 195);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(questions, 1);
      expect(find.text('two'), findsOneWidget);
    }, variant: android);

    testWidgets('only the page of the inner navigator moves', (tester) async {
      await show(tester);
      await push(tester, route('outer', child: _inner(innerKey, 'inner one')));
      await push(tester, route('inner two'), key: innerKey);
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.5);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('inner one'), findsOneWidget);
    }, variant: android);

    testWidgets('a page in a hidden destination does not move', (tester) async {
      await show(
        tester,
        home: DestinationStack(
          index: 0,
          names: const ['a', 'b'],
          builder: (_, index) => index == 0 ? _inner(innerKey, 'inner 0') : const Center(child: Text('one')),
        ),
      );
      await push(tester, route('two'), key: innerKey);
      await show(
        tester,
        home: DestinationStack(
          index: 1,
          names: const ['a', 'b'],
          builder: (_, index) => index == 0 ? _inner(innerKey, 'inner 0') : const Center(child: Text('one')),
        ),
      );
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.5);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(innerKey.currentState!.canPop(), isTrue);
    }, variant: android);

    testWidgets('a dialog above the page gets the Back', (tester) async {
      await show(tester);
      await push(tester, route('outer', child: _inner(innerKey, 'inner one')));
      await push(tester, route('inner two'), key: innerKey);
      navigatorKey.currentState!.push(
        RawDialogRoute<void>(pageBuilder: (_, _, _) => const Center(child: Text('dialog'))),
      );
      await tester.pumpAndSettle();
      await send(tester, 'startBackGesture');
      await send(tester, 'updateBackGestureProgress', 0.5);
      expect(dx(tester, 'inner two'), 195);
      await send(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
      expect(find.text('inner two'), findsOneWidget);
    }, variant: android);
  });

  group('app-shell/page-motion on a computer', () {
    testWidgets('app-shell/page-motion: the old content goes out in 90 ms, then the new content comes in for 210 ms', (
      tester,
    ) async {
      await show(tester, around: _computer);
      final center = tester.getCenter(find.text('one'));
      await push(tester, route('two'), after: const Duration(milliseconds: 45));
      expect(opacityOf(tester, 'two'), 0);
      expect(tester.getCenter(find.text('one')), center);
      await tester.pump(const Duration(milliseconds: 46));
      expect(opacityOf(tester, 'two'), inExclusiveRange(0, 0.1));
      expect(dy(tester, 'two') - center.dy, closeTo(8, 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacityOf(tester, 'two'), inExclusiveRange(0.3, 1));
      await tester.pump(const Duration(milliseconds: 110));
      expect(opacityOf(tester, 'two'), 1);
      expect(tester.getCenter(find.text('two')), center);
      await tester.pumpAndSettle();

      // Back has the same motion.
      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 45));
      expect(opacityOf(tester, 'two'), inExclusiveRange(0, 1));
      expect(tester.getCenter(find.text('two')), center);
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacityOf(tester, 'two'), 0);
      expect(dy(tester, 'one'), greaterThan(center.dy + 4));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('one')), center);
    });

    testWidgets('app-shell/page-motion-reduced: the content does not move', (tester) async {
      await show(tester, around: _computer.copyWith(reducedMotion: true));
      final center = tester.getCenter(find.text('one'));
      await push(tester, route('two'), after: const Duration(milliseconds: 89));
      expect(opacityOf(tester, 'two'), 0);
      await tester.pump(const Duration(milliseconds: 80));
      expect(opacityOf(tester, 'two'), inExclusiveRange(0, 1));
      expect(tester.getCenter(find.text('two')), center);
      await tester.pump(const Duration(milliseconds: 75));
      expect(opacityOf(tester, 'two'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('app-shell/page-motion-input: a press and a key show the full new content', (tester) async {
      for (final press in [true, false]) {
        await show(tester, around: _computer);
        await push(tester, route('two'), after: const Duration(milliseconds: 100));
        expect(opacityOf(tester, 'two'), lessThan(1));
        if (press) {
          await tester.tapAt(const Offset(10, 10));
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        }
        await tester.pump();
        expect(opacityOf(tester, 'two'), 1);
        expect(tester.getCenter(find.text('two')), const Offset(640, 400));
        // Also on the way back.
        navigatorKey.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
        expect(find.text('two'), findsNothing);
        expect(tester.getCenter(find.text('one')), const Offset(640, 400));
      }
    });

    testWidgets('app-shell/page-motion-cover: a dialog that opens ends the motion', (tester) async {
      await show(tester, around: _computer);
      await push(tester, route('two'), after: const Duration(milliseconds: 120));
      navigatorKey.currentState!.push(
        RawDialogRoute<void>(pageBuilder: (_, _, _) => const Center(child: Text('dialog'))),
      );
      await tester.pump();
      expect(opacityOf(tester, 'two'), 1);
      await tester.pumpAndSettle();
    });

    testWidgets('app-shell/page-motion-cover: below an open or a closing surface, the page changes immediately', (
      tester,
    ) async {
      await show(tester, around: _computer);
      final surface = Object();
      addTearDown(() => OpenSurfaces.instance.remove(surface));
      OpenSurfaces.instance.add(surface);
      await push(tester, route('two'), after: Duration.zero);
      expect(opacityOf(tester, 'two'), 1);
      expect(tester.hasRunningAnimations, isFalse);
      OpenSurfaces.instance.remove(surface);

      await push(tester, route('three'), after: const Duration(milliseconds: 100));
      expect(opacityOf(tester, 'three'), lessThan(1));
      OpenSurfaces.instance.add(surface);
      await tester.pump();
      expect(opacityOf(tester, 'three'), 1);
    });

    testWidgets('app-shell/page-motion-own: a page with no motion changes immediately', (tester) async {
      await show(tester, around: _computer);
      await push(tester, route('two', motion: MonoPageMotion.none), after: Duration.zero);
      expect(opacityOf(tester, 'two'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('two quick changes end on the last page', (tester) async {
      await show(tester, around: _computer);
      await push(tester, route('two'), after: const Duration(milliseconds: 60));
      navigatorKey.currentState!.push(route('three'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      var before = opacityOf(tester, 'three');
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = opacityOf(tester, 'three');
        expect(now - before, inInclusiveRange(0, 0.25));
        before = now;
      }
      expect(before, 1);
      expect(tester.getCenter(find.text('three')), const Offset(640, 400));
    });

    testWidgets('a page that takes the place of a different page hides it', (tester) async {
      await show(tester, around: _computer);
      await push(tester, route('two'));
      navigatorKey.currentState!.pushReplacement(route('three'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(pageOf(tester, 'three').veil, tester.monoAt(find.text('three')).color.bg);
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(opacityOf(tester, 'three'), 1);
    });
  });

  group('destinations', () {
    testWidgets('tab-bar/motion: the page of a destination has a cross-fade of 150 ms and does not move', (
      tester,
    ) async {
      await show(tester);
      await push(tester, route('two', motion: MonoPageMotion.destination), after: const Duration(milliseconds: 75));
      expect(opacityOf(tester, 'two'), inExclusiveRange(0, 1));
      expect(dx(tester, 'two'), 195);
      expect(dx(tester, 'one'), 195);
      await tester.pump(const Duration(milliseconds: 76));
      expect(opacityOf(tester, 'two'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('tab-bar/motion: the contents of the destinations have the same cross-fade and keep their state', (
      tester,
    ) async {
      final built = <int>[];
      Future<void> go(int index) => tester.pumpMono(
        DestinationStack(
          index: index,
          names: const ['a', 'b', 'c'],
          builder: (_, index) {
            if (!built.contains(index)) built.add(index);
            return ListView(children: [SizedBox(height: 4000, child: Text('content $index'))]);
          },
        ),
        alignment: null,
        settle: false,
      );
      await go(0);
      await tester.pumpAndSettle();
      expect(built, [0]);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();

      await go(2);
      await tester.pump(const Duration(milliseconds: 75));
      expect(built, [0, 2]);
      final fades = tester.widgetList<FadeTransition>(
        find.ancestor(of: find.text('content 2'), matching: find.byType(FadeTransition)),
      );
      expect(fades.map((fade) => fade.opacity.value).reduce((a, b) => a * b), inExclusiveRange(0, 1));
      expect(find.text('content 0'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(find.text('content 0'), findsNothing, reason: 'A key ends the fade');

      await go(0);
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels, greaterThan(200));
    });
  });

  testWidgets('a press on the status bar scrolls only the page on the screen to its start', (tester) async {
    Widget list(String name) => ListView(children: [SizedBox(height: 4000, child: Text(name))]);
    double offset(String name) => tester
        .state<ScrollableState>(
          find.ancestor(
            of: find.text(name, skipOffstage: false),
            matching: find.byType(Scrollable, skipOffstage: false),
          ),
        )
        .position
        .pixels;
    await show(tester, home: list('one'));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await push(tester, MonoPageRoute<void>(builder: (_) => list('two')));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(offset('two'), greaterThan(200));
    Future<void> pressStatusBar() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.statusBar.name,
        SystemChannels.statusBar.codec.encodeMethodCall(const MethodCall('handleScrollToTop')),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    final surface = Object();
    addTearDown(() => OpenSurfaces.instance.remove(surface));
    OpenSurfaces.instance.add(surface);
    await pressStatusBar();
    expect(offset('two'), greaterThan(200), reason: 'A surface is open');
    OpenSurfaces.instance.remove(surface);
    await pressStatusBar();
    expect(offset('two'), 0);
    expect(offset('one'), greaterThan(200));
  });

  group('photo', () {
    Widget photo(double size, double radius) => SizedBox.square(
      dimension: size,
      child: SharedPhoto(
        tag: 'photo',
        corners: BorderRadius.circular(radius),
        child: const ColoredBox(key: ValueKey('photo'), color: Color(0xFF336699)),
      ),
    );

    // Also on a computer, where the pages change with a fade in two steps.
    for (final density in MonoDensity.values) {
      testWidgets('image-frame/shared-element: a photo moves to its page in 360 ms (${density.name})', (tester) async {
        await show(
          tester,
          around: Around(density: density),
          home: Align(alignment: Alignment.topLeft, child: photo(100, 10)),
        );
        await push(tester, route('two', child: photo(300, 0)), after: const Duration(milliseconds: 180));
        final flight = find.byKey(const ValueKey('photo'));
        expect(flight, findsOneWidget);
        final size = tester.getSize(flight);
        expect(size.width, closeTo(200, 6));
        expect(size.aspectRatio, closeTo(1, 0.01));
        final corners = tester.widget<ClipRRect>(find.ancestor(of: flight, matching: find.byType(ClipRRect)).first);
        expect((corners.borderRadius as BorderRadius).topLeft.x, inExclusiveRange(3, 7));
        await tester.pump(const Duration(milliseconds: 181));
        await tester.pumpAndSettle();
        expect(tester.getSize(flight), const Size.square(300));
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(tester.getRect(flight), const Rect.fromLTWH(0, 0, 100, 100));
      });
    }

    /// A page with its name and a photo.
    Widget named(Widget child) => Column(children: [const Text('two'), child]);

    testWidgets('image-frame/shared-element: the photo also goes back in 360 ms, and a page with no photo of the page '
        'below in 280 ms', (tester) async {
      final flight = find.byKey(const ValueKey('photo'));
      Widget other(double size) => SizedBox.square(
        dimension: size,
        child: const SharedPhoto(tag: 'other', child: SizedBox.expand()),
      );
      Future<int> back(Widget page) async {
        await push(tester, route('two', child: named(page)));
        await tester.pumpAndSettle();
        navigatorKey.currentState!.pop();
        await tester.pump();
        var time = 0;
        for (; find.text('two').evaluate().isNotEmpty; time += 10) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        await tester.pumpAndSettle();
        return time;
      }

      await show(
        tester,
        home: Align(alignment: Alignment.topLeft, child: photo(100, 10)),
      );
      expect(await back(photo(300, 0)), closeTo(360, 20));
      expect(await back(other(300)), closeTo(280, 20));
      expect(await back(const SizedBox()), closeTo(280, 20));

      // Half of the way back.
      await push(tester, route('two', child: named(photo(300, 0))));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.getSize(flight).width, closeTo(200, 6));
      await tester.pumpAndSettle();
    });

    testWidgets('image-frame/shared-element: a photo in a navigator of the page below also goes back in 360 ms', (
      tester,
    ) async {
      await show(
        tester,
        home: Navigator(
          onGenerateRoute: (_) => MonoPageRoute<void>(
            builder: (_) => Align(alignment: Alignment.topLeft, child: photo(100, 10)),
          ),
        ),
      );
      await push(tester, route('two', child: named(photo(300, 0))));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('two'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('photo'))), const Size.square(100));
    });

    testWidgets('image-frame/shared-element: with reduced motion, the photo does not move', (tester) async {
      await show(
        tester,
        around: const Around(reducedMotion: true),
        home: Align(alignment: Alignment.topLeft, child: photo(100, 10)),
      );
      await push(tester, route('two', child: photo(300, 0)), after: const Duration(milliseconds: 70));
      expect(find.byKey(const ValueKey('photo')), findsNWidgets(2));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('after a press removes the control with the focus, the focus stays in the content of the page', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    late BuildContext control;
    await tester.pumpWidget(
      MonoApp(
        home: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, value, _) => value
              ? Builder(
                  builder: (context) {
                    control = context;
                    return Focus(focusNode: node, child: const SizedBox.square(dimension: 48));
                  },
                )
              : const SizedBox(),
        ),
      ),
    );
    await tester.tapAt(const Offset(400, 500));
    node.requestFocus();
    await tester.pump();
    keepFocusNear(control);
    shown.value = false;
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus!;
    expect(focused, isNot(isA<FocusScopeNode>()));
    expect(FocusHome.maybeOf(tester.element(find.byType(ValueListenableBuilder<bool>).last)), focused);
  });

  group('in a different app', () {
    testWidgets('a MonoRoot in the builder of a MaterialApp', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => MonoRoot(density: MonoDensity.touch, child: child!),
          home: const _Named('one'),
        ),
      );
      final center = dx(tester, 'one');
      await push(tester, route('two'), after: const Duration(milliseconds: 359));
      expect(dx(tester, 'one') - center, closeTo(-0.3 * 800, 3), reason: 'The page of Material also moves');
      await tester.pumpAndSettle();
      await push(tester, MaterialPageRoute<void>(builder: (_) => const _Named('three')));
      expect(find.text('three'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(dx(tester, 'two'), center);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(dx(tester, 'one'), center);
    });

    testWidgets('a router with a list of pages', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Windows.phone;
      addTearDown(tester.view.reset);
      final pages = _Pages();
      await tester.pumpWidget(
        MonoApp.router(
          density: MonoDensity.touch,
          routerConfig: RouterConfig(routerDelegate: pages, backButtonDispatcher: RootBackButtonDispatcher()),
        ),
      );
      pages.names = ['one', 'two'];
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(dx(tester, 'two'), greaterThan(500));
      await tester.pumpAndSettle();
      expect(dx(tester, 'two'), 195);

      // The router replaces the full list.
      pages.names = ['three'];
      await tester.pumpAndSettle();
      expect(find.text('three'), findsOneWidget);
      expect(find.text('two'), findsNothing);

      pages.names = ['three', 'four'];
      await tester.pumpAndSettle();
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(pages.names, ['three']);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _inner(GlobalKey<NavigatorState> key, String name) => HeroControllerScope.none(
  child: Navigator(
    key: key,
    onGenerateRoute: (settings) => MonoPageRoute<void>(settings: settings, builder: (_) => _Named(name)),
  ),
);

class _Pages extends RouterDelegate<Object> with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey();

  List<String> _names = ['one'];
  List<String> get names => _names;
  set names(List<String> value) {
    _names = value;
    notifyListeners();
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [for (final name in _names) MonoPage<void>(key: ValueKey(name), child: _Named(name))],
    onDidRemovePage: (page) => _names = [..._names]..remove((page.key! as ValueKey<String>).value),
  );

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}
