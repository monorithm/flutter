import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/destination_stack.dart';
import 'package:monorithm_ui/src/app/mono_app.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/app/shared_photo.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  final navigatorKey = GlobalKey<NavigatorState>();

  Widget button(String name, VoidCallback onTap) => Center(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(width: 100, height: 60, child: Text(name)),
    ),
  );

  for (final density in MonoDensity.values) {
    testWidgets('app-shell/page-motion-input: a press during the return of a page operates the page below '
        '(${density.name})', (tester) async {
      var presses = 0;
      await tester.pumpMono(
        button('one', () => presses++),
        navigatorKey: navigatorKey,
        alignment: null,
        around: Around(density: density),
      );
      final place = tester.getCenter(find.text('one'));
      unawaited(navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const SizedBox.expand())));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(presses, 1);
    });
  }

  testWidgets('the same press operates with a route of the SDK', (tester) async {
    var presses = 0;
    await tester.pumpMono(button('one', () => presses++), navigatorKey: navigatorKey, alignment: null);
    final place = tester.getCenter(find.text('one'));
    unawaited(
      navigatorKey.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const SizedBox.expand(child: ColoredBox(color: Color(0xFF123456))),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigatorKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('a press on the status bar does not scroll a page that a page of the outer navigator covers', (
    tester,
  ) async {
    final inner = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      Navigator(
        key: inner,
        onGenerateRoute: (settings) => MonoPageRoute<void>(
          settings: settings,
          builder: (_) =>
              ListView(children: [for (var i = 0; i < 100; i++) SizedBox(height: 50, child: Text('row $i'))]),
        ),
      ),
      navigatorKey: navigatorKey,
      alignment: null,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final before = scroll.position.pixels;
    expect(before, greaterThan(500));
    unawaited(navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const Text('detail'))));
    await tester.pumpAndSettle();
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec.encodeMethodCall(const MethodCall('handleScrollToTop')),
      (_) {},
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, before);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a set of destinations that loses its current destination builds only the destinations that are there', (
    tester,
  ) async {
    var names = ['a', 'b', 'c'];
    var index = 2;
    late StateSetter set;
    await tester.pumpMono(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return DestinationStack(index: index, names: names, builder: (_, i) => Text(names[i]));
        },
      ),
      alignment: null,
    );
    set(() {
      names = ['a', 'b'];
      index = 0;
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'app-shell/page-motion: on a computer, a different destination goes out in 90 ms, then the new one comes in',
    (tester) async {
      var index = 0;
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return DestinationStack(index: index, names: const ['a', 'b'], builder: (_, i) => Text('content $i'));
          },
        ),
        alignment: null,
        around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
      );
      set(() => index = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 45));
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: find.text('content 1'), matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, 0);
    },
  );

  testWidgets('a page that the app does not permit to go comes back after the back swipe', (tester) async {
    await tester.pumpMono(
      Navigator(
        pages: const [
          MonoPage<void>(key: ValueKey(1), child: Text('list')),
          MonoPage<void>(key: ValueKey(2), child: Text('edit')),
        ],
        // As a router with a question at the exit of a page.
        // ignore: deprecated_member_use
        onPopPage: (_, _) => false,
      ),
      alignment: null,
    );
    final place = tester.getTopLeft(find.text('edit'));
    final finger = await tester.startGesture(const Offset(2, 400));
    await finger.moveBy(const Offset(9, 0));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      await finger.moveBy(const Offset(30, 0));
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('edit'), findsOneWidget);
    expect(tester.getTopLeft(find.text('edit')), place);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the status bar has the brightness of the theme that the app sets', (tester) async {
    await tester.pumpMono(const SizedBox.expand(), alignment: null, around: const Around(brightness: Brightness.light));
    await tester.pump();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('image-frame/shared-element: a photo also moves with MonoRoot in the builder of a WidgetsApp', (
    tester,
  ) async {
    Widget page(double size) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox.square(
        dimension: size,
        child: const SharedPhoto(
          tag: 'photo',
          child: ColoredBox(color: Color(0xFF00FF00)),
        ),
      ),
    );
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigatorKey,
        color: const Color(0xFF000000),
        home: page(100),
        pageRouteBuilder: <T>(settings, builder) => MonoPageRoute<T>(settings: settings, builder: builder),
        builder: (context, child) => MonoRoot(density: MonoDensity.touch, child: child!),
      ),
    );
    unawaited(navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => page(300))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    final width = tester
        .getSize(find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0xFF00FF00)).last)
        .width;
    expect(width, inExclusiveRange(100, 300));
    await tester.pumpAndSettle();
  });

  testWidgets('a page that returns to a cover does not leave a gap next to it', (tester) async {
    await tester.pumpMono(const SizedBox.expand(), alignment: null, navigatorKey: navigatorKey);
    unawaited(
      navigatorKey.currentState!.push(
        MonoPageRoute<void>(fullscreenDialog: true, builder: (_) => const Center(child: Text('cover'))),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const Center(child: Text('top')))));
    await tester.pumpAndSettle();
    navigatorKey.currentState!.pop();
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      final top = tester.getCenter(find.text('top')).dx - 195;
      final below = tester.getCenter(find.text('cover')).dx - 195;
      // The page below moves by 30 % of the distance of the page above it.
      expect(below, closeTo(-0.3 * (390 - top), 2), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
  });

  testWidgets('a page that comes in takes each press, and a page that goes away only a press at its place', (
    tester,
  ) async {
    var presses = 0;
    await tester.pumpMono(
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => presses++, child: const SizedBox.expand()),
      navigatorKey: navigatorKey,
      alignment: null,
    );
    unawaited(navigatorKey.currentState!.push(MonoPageRoute<void>(builder: (_) => const SizedBox.expand())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    // The new page is not at this place yet, but a second press on a row must not open a second page.
    await tester.tapAt(const Offset(20, 400));
    await tester.pumpAndSettle();
    expect(presses, 0);
    navigatorKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(370, 400));
    await tester.pump();
    expect(presses, 0);
    await tester.tapAt(const Offset(20, 400));
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('a page that the app does not permit to go also comes back after the gesture of Android', (tester) async {
    await tester.pumpMono(
      Navigator(
        pages: const [
          MonoPage<void>(key: ValueKey(1), child: Text('list')),
          MonoPage<void>(key: ValueKey(2), child: Text('edit')),
        ],
        // ignore: deprecated_member_use
        onPopPage: (_, _) => false,
      ),
      alignment: null,
    );
    final place = tester.getTopLeft(find.text('edit'));
    Future<void> send(String method, [Map<String, Object?>? event]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.backGesture.name,
          SystemChannels.backGesture.codec.encodeMethodCall(MethodCall(method, event)),
          (_) {},
        );
    Map<String, Object?> at(double progress) => {
      'touchOffset': <double>[5, 300],
      'progress': progress,
      'swipeEdge': 0,
    };
    await send('startBackGesture', at(0));
    await send('updateBackGestureProgress', at(0.6));
    await tester.pump();
    expect(tester.getTopLeft(find.text('edit')).dx, greaterThan(place.dx + 100));
    await send('commitBackGesture');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('edit')), place);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  for (final (name, size, steps) in [
    ('with a tab bar, a different destination has a cross-fade', Windows.phone, false),
    ('next to a rail, a different destination has the two steps', Windows.tablet, true),
  ]) {
    testWidgets(name, (tester) async {
      var index = 0;
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return DestinationStack(index: index, names: const ['a', 'b'], builder: (_, i) => Text('content $i'));
          },
        ),
        alignment: null,
        around: Around(size: size),
      );
      final place = tester.getTopLeft(find.text('content 0'));
      set(() => index = 1);
      await tester.pump();
      double opacity(int index) => tester
          .widget<FadeTransition>(
            find.ancestor(of: find.text('content $index'), matching: find.byType(FadeTransition)).first,
          )
          .opacity
          .value;
      await tester.pump(const Duration(milliseconds: 89));
      expect(opacity(1), steps ? 0 : greaterThan(0.3));
      expect(opacity(0), steps ? lessThan(0.1) : 1);
      expect(tester.getTopLeft(find.text('content 1')).dy - place.dy, steps ? 8 : 0);
      await tester.pumpAndSettle();
      expect(opacity(1), 1);
      expect(tester.getTopLeft(find.text('content 1')), place);
    });
  }

  testWidgets('an app gives its first pages, its language, and its color', (tester) async {
    Route<void> page(String name) => MonoPageRoute<void>(builder: (_) => Text(name));
    await tester.pumpWidget(
      MonoApp(
        navigatorKey: navigatorKey,
        initialRoute: '/list/7',
        onGenerateRoute: (settings) => page(settings.name!),
        onGenerateInitialRoutes: (name) => [page('list'), page(name)],
        supportedLocales: const [Locale('en'), Locale('fr')],
        localeResolutionCallback: (_, _) => const Locale('fr'),
        color: const Color(0xFF123456),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('/list/7'), findsOneWidget);
    expect(Localizations.localeOf(tester.element(find.text('/list/7'))), const Locale('fr'));
    expect(tester.widget<WidgetsApp>(find.byType(WidgetsApp)).color, const Color(0xFF123456));
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
  });
}
