import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/mono_tester.dart' show MonoTester, Around, Windows;

void main() {
  final nav = GlobalKey<NavigatorState>();
  Widget text(String t) => Center(child: Text(t));

  testWidgets('home changes at runtime', (tester) async {
    await tester.pumpWidget(MonoApp(home: text('login')));
    await tester.pumpWidget(MonoApp(home: text('home')));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('routes, a deep initial route, and onUnknownRoute', (tester) async {
    await tester.pumpWidget(
      MonoApp(
        navigatorKey: nav,
        initialRoute: '/a/b',
        routes: {'/': (_) => text('root'), '/a': (_) => text('a'), '/a/b': (_) => text('b')},
        onUnknownRoute: (s) => MonoPageRoute<void>(settings: s, builder: (_) => text('unknown ${s.name}')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    unawaited(nav.currentState!.pushNamed<int>('/x'));
    await tester.pumpAndSettle();
    expect(find.text('unknown /x'), findsOneWidget);
  });

  testWidgets('pushNamed with a result type', (tester) async {
    await tester.pumpWidget(MonoApp(navigatorKey: nav, routes: {'/': (_) => text('root'), '/a': (_) => text('a')}));
    final result = nav.currentState!.pushNamed<String>('/a');
    await tester.pumpAndSettle();
    nav.currentState!.pop('ok');
    await tester.pumpAndSettle();
    expect(await result, 'ok');
  });

  testWidgets('language and direction change on a pushed page', (tester) async {
    Widget app(Locale l) => MonoApp(
      navigatorKey: nav,
      locale: l,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
        Locale('ku', 'IQ'),
        Locale.fromSubtags(languageCode: 'pa', countryCode: 'PK'),
      ],
      home: text('one'),
    );
    await tester.pumpWidget(app(const Locale('en')));
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => Text('${Directionality.of(c)}'))));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(const Locale('ar')));
    await tester.pumpAndSettle();
    expect(find.text('TextDirection.rtl'), findsOneWidget);
    await tester.pumpWidget(app(const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('TextDirection.ltr'), findsOneWidget);
  });

  testWidgets('theme, density, motion change during each part of a push', (tester) async {
    for (final to in [
      const Around(brightness: Brightness.light),
      const Around(density: MonoDensity.pointer, size: Windows.desktop),
      const Around(reducedMotion: true),
      const Around(textSize: 2),
      const Around(direction: TextDirection.rtl),
      const Around(moreContrast: true),
    ]) {
      await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null);
      unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => Text('two ${c.mono.brightness.name}'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null, around: to, settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('two ${to.brightness.name}'), findsOneWidget);
      nav.currentState!.pop();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null);
      expect(find.text('one'), findsOneWidget);
      expect(tester.getCenter(find.text('one')).dx, 195);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the app goes away in the middle of a motion, and it starts again', (tester) async {
    for (final d in MonoDensity.values) {
      await tester.pumpMono(
        text('one'),
        navigatorKey: nav,
        alignment: null,
        around: Around(density: d),
      );
      unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('two'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.tapAt(const Offset(10, 10));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('reassemble during a motion', (tester) async {
    await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null);
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('two'))));
    await tester.pump(const Duration(milliseconds: 100));
    unawaited(tester.binding.reassembleApplication());
    await tester.pumpAndSettle();
    expect(find.text('two'), findsOneWidget);
  });

  for (final first in [true, false]) {
    testWidgets('two panes: the back swipe of the ${first ? 'first' : 'second'} pane moves its page', (tester) async {
      final panes = [GlobalKey<NavigatorState>(), GlobalKey<NavigatorState>()];
      await tester.pumpMono(
        Row(
          children: [
            for (final (i, key) in panes.indexed)
              Expanded(
                child: Navigator(
                  key: key,
                  onGenerateRoute: (s) => MonoPageRoute<void>(settings: s, builder: (_) => text('first $i')),
                ),
              ),
          ],
        ),
        alignment: null,
        around: const Around(size: Windows.tablet),
      );
      for (final (i, key) in panes.indexed) {
        unawaited(key.currentState!.push(MonoPageRoute<void>(builder: (_) => text('second $i'))));
      }
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(Offset(first ? 2 : 834 / 2 + 2, 400));
      await finger.moveBy(const Offset(9, 0));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await finger.moveBy(const Offset(32, 0));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('first ${first ? 0 : 1}'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('a second finger at the edge during a swipe', (tester) async {
    await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null);
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('two'))));
    await tester.pumpAndSettle();
    final a = await tester.startGesture(const Offset(2, 400), pointer: 7);
    await a.moveBy(const Offset(9, 0));
    await a.moveBy(const Offset(100, 0));
    await tester.pump();
    final b = await tester.startGesture(const Offset(5, 600), pointer: 8);
    await b.moveBy(const Offset(50, 0));
    await tester.pump();
    await a.up();
    await tester.pump(const Duration(milliseconds: 50));
    await b.moveBy(const Offset(200, 0));
    await tester.pump();
    await b.up();
    await tester.pumpAndSettle();
    expect(nav.currentState!.userGestureInProgress, isFalse);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a pushed page by the app during a swipe, then the finger goes up', (tester) async {
    await tester.pumpMono(text('one'), navigatorKey: nav, alignment: null);
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('two'))));
    await tester.pumpAndSettle();
    final a = await tester.startGesture(const Offset(2, 400), pointer: 7);
    await a.moveBy(const Offset(9, 0));
    await a.moveBy(const Offset(300, 0));
    await tester.pump();
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('three'))));
    await tester.pump(const Duration(milliseconds: 100));
    await a.up();
    await tester.pumpAndSettle();
    expect(find.text('three'), findsOneWidget);
    expect(nav.currentState!.userGestureInProgress, isFalse);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('two')).dx, 195);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a MonoRoot in a WidgetsApp that is there, with a text field, and with the theme of the app', (
    tester,
  ) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    Widget app(Brightness b) => WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, child) => MonoRoot(brightness: b, child: child!),
      home: Center(
        child: MonoTextField(label: 'Name', controller: c),
      ),
      pageRouteBuilder: <T>(s, b) => MonoPageRoute<T>(settings: s, builder: b),
    );
    await tester.pumpWidget(app(Brightness.light));
    await tester.enterText(find.byType(EditableText), 'abc');
    await tester.pumpWidget(app(Brightness.dark));
    await tester.pumpAndSettle();
    expect(c.text, 'abc');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a MonoRoot around a WidgetsApp', (tester) async {
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MonoRoot(
            child: WidgetsApp(color: const Color(0xFF000000), builder: (c, _) => text('x')),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selected text of a SelectionArea has a color of the design', (tester) async {
    late BuildContext at;
    await tester.pumpMono(
      Builder(
        builder: (c) {
          at = c;
          return const Text('x');
        },
      ),
    );
    expect(DefaultSelectionStyle.of(at).selectionColor, isNotNull);
  });

  testWidgets('a router: a page changes its child and its motion, and the swipe tells the app', (tester) async {
    var pages = ['list', 'detail'];
    late StateSetter set;
    var word = 'a';
    await tester.pumpMono(
      StatefulBuilder(
        builder: (c, s) {
          set = s;
          return Navigator(
            pages: [for (final p in pages) MonoPage<void>(key: ValueKey(p), child: text('$p $word'))],
            onDidRemovePage: (page) => pages = [...pages]..remove((page.key! as ValueKey<String>).value),
          );
        },
      ),
      alignment: null,
    );
    set(() => word = 'b');
    await tester.pumpAndSettle();
    expect(find.text('detail b'), findsOneWidget);
    final finger = await tester.startGesture(const Offset(2, 400));
    await finger.moveBy(const Offset(9, 0));
    await finger.moveBy(const Offset(300, 0));
    await tester.pump(const Duration(milliseconds: 100));
    // The app builds again during the swipe.
    set(() => word = 'c');
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(pages, ['list']);
    expect(find.text('list c'), findsOneWidget);
    set(() => pages = ['list', 'detail', 'more']);
    await tester.pumpAndSettle();
    expect(find.text('more c'), findsOneWidget);
    set(() => pages = ['list']);
    await tester.pumpAndSettle();
    expect(find.text('list c'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('focus after a push and a pop with a key on a computer', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpMono(
      Focus(focusNode: node, child: const Text('one')),
      navigatorKey: nav,
      around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
    );
    node.requestFocus();
    await tester.pump();
    unawaited(nav.currentState!.push(MonoPageRoute<void>(builder: (c) => text('two'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(node.hasFocus, isFalse);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
  });
  testWidgets('trackpad: a scroll at the end of a list with a mouse wheel on a page', (tester) async {
    await tester.pumpMono(
      ListView(children: [for (var i = 0; i < 50; i++) SizedBox(height: 50, child: Text('$i'))]),
      alignment: null,
      around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
    );
    final p = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(p.hover(const Offset(300, 300)));
    await tester.sendEventToBinding(p.scroll(const Offset(0, 300)));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels, 300);
  }, variant: TargetPlatformVariant.desktop());
}
