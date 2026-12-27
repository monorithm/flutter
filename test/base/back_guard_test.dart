import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/common_tests.dart';

/// A tablet in landscape and a computer: a popover is next to its trigger.
const Around _tablet = Around(size: Size(1194, 834));
const Around _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

Widget _button(String name, VoidCallback onPressed) => MonoButton(onPressed: onPressed, child: Text(name));

final Finder _inside = find.text('Inside');

/// Shows the page "First" and opens the page "Second" above it. The second page has a popover and the button "Done" that calls
/// [act]. The result is the list of the results of the second page.
Future<List<Object?>> _openPages(
  WidgetTester tester,
  void Function(BuildContext context) act, {
  Around around = _tablet,
  Widget Function(Widget page)? wrap,
}) async {
  final results = <Object?>[];
  late BuildContext first;
  await tester.pumpMono(
    Builder(
      builder: (context) {
        first = context;
        return const Text('First');
      },
    ),
    around: around,
  );
  final page = Builder(
    builder: (context) => Column(
      children: [
        const Text('Second'),
        _button('Done', () => act(context)),
        MonoPopover(
          title: 'Share the list',
          contentBuilder: (context, close) => const Text('Inside'),
          builder: (context, controller) => _button('More', controller.toggle),
        ),
      ],
    ),
  );
  unawaited(
    Navigator.of(first)
        .push(
          MonoPageRoute<Object?>(
            settings: const RouteSettings(name: 'second'),
            builder: (_) => wrap == null ? page : wrap(page),
          ),
        )
        .then(results.add),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  expect(_inside, findsOneWidget);
  return results;
}

void main() {
  group('one press on a control of the page closes the popover of the page, and', () {
    fingerAndMouse('a pop gives the result to the page', (tester, press) async {
      final results = await _openPages(tester, (context) => Navigator.pop(context, 'done'));
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(_inside, findsNothing);
      expect(results, ['done']);
      expect(find.text('First'), findsOneWidget);
    });

    fingerAndMouse('maybePop gives the result to the page', (tester, press) async {
      final results = await _openPages(tester, (context) => Navigator.maybePop(context, 'done'));
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results, ['done']);
    });

    fingerAndMouse('a PopScope of the page gets the question one time', (tester, press) async {
      final asks = <bool>[];
      final results = await _openPages(
        tester,
        Navigator.maybePop,
        wrap: (page) => PopScope(canPop: false, onPopInvokedWithResult: (didPop, _) => asks.add(didPop), child: page),
      );
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(_inside, findsNothing);
      expect((asks.length, asks.first), (1, false));
      expect(results, isEmpty);
      expect(find.text('Second'), findsOneWidget);
    });

    fingerAndMouse('popUntil stops at the correct page', (tester, press) async {
      var name = 'second';
      final results = await _openPages(
        tester,
        (context) => Navigator.popUntil(context, (route) => route.settings.name == name || route.isFirst),
      );
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(_inside, findsNothing);
      expect(results, isEmpty);
      expect(find.text('Second'), findsOneWidget, reason: 'The page itself');
      name = '';
      await press(find.text('More'));
      await tester.pumpAndSettle();
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
      expect(find.text('First'), findsOneWidget);
    });

    fingerAndMouse('pushReplacement takes the place of the page', (tester, press) async {
      await _openPages(
        tester,
        (context) => Navigator.pushReplacement(context, MonoPageRoute<void>(builder: (_) => const Text('Third'))),
      );
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Third'), findsOneWidget);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
    });

    fingerAndMouse('Back closes the next page, and then this one', (tester, press) async {
      final results = await _openPages(
        tester,
        (context) => Navigator.push(context, MonoPageRoute<void>(builder: (_) => const Text('Third'))),
      );
      await press(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Third'), findsOneWidget);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
      expect(_inside, findsNothing);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(results, hasLength(1));
    });
  });

  testWidgets('a long press on a control of the page closes the popover, and then the page with a result', (
    tester,
  ) async {
    final results = await _openPages(tester, (context) => Navigator.pop(context, 'done'), around: _desktop);
    final mouse = await tester.startGesture(tester.getCenter(find.text('Done')), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(results, isEmpty);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(results, ['done']);
  });

  testWidgets('a press that leaves its control closes only the popover, and Back then closes the page', (tester) async {
    final results = await _openPages(tester, (context) => Navigator.pop(context, 'done'));
    final finger = await tester.startGesture(tester.getCenter(find.text('Done')));
    await finger.moveBy(const Offset(0, 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    expect(results, isEmpty);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(results, hasLength(1));
  });

  for (final (name, Future<Object?> Function(WidgetTester tester) close) in [
    ('Back', (WidgetTester tester) => tester.systemBack()),
    ('Escape', (WidgetTester tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
    (
      'a press on the page',
      (WidgetTester tester) => tester.tapAt(const Offset(1000, 600), kind: PointerDeviceKind.mouse),
    ),
  ]) {
    testWidgets('$name closes only the popover, and Back then closes the page', (tester) async {
      final results = await _openPages(tester, (context) {}, around: _desktop);
      await close(tester);
      await tester.pumpAndSettle();
      expect(_inside, findsNothing);
      expect(results, isEmpty);
      expect(find.text('Second'), findsOneWidget);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(results, hasLength(1));
    });
  }

  testWidgets('an action in a side sheet closes the popover of the page next to it, and the sheet with a result', (
    tester,
  ) async {
    final results = <String?>[];
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return MonoPopover(
            title: 'Share the list',
            contentBuilder: (context, close) => const Text('Inside'),
            builder: (context, controller) => _button('More', controller.toggle),
          );
        },
      ),
      around: _desktop,
    );
    unawaited(
      showMonoSheet<String>(
        context: page,
        title: 'Filters',
        builder: (context) => _button('Apply', () => Navigator.pop(context, 'applied')),
      ).then(results.add),
    );
    await tester.pumpAndSettle();
    await tester.click(find.text('More'));
    await tester.pumpAndSettle();
    expect(_inside, findsOneWidget);
    // Back and Escape close only the popover.
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    expect(find.text('Apply'), findsOneWidget);
    await tester.click(find.text('More'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    expect(find.text('Apply'), findsOneWidget);
    await tester.click(find.text('More'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    expect(results, ['applied']);
  });

  testWidgets('one finger that goes up does not stop the scroll of a different finger', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _openPages(
      tester,
      (context) {},
      wrap: (page) => Column(
        children: [
          page,
          Expanded(
            child: ListView(controller: scroll, children: const [SizedBox(height: 3000)]),
          ),
        ],
      ),
    );
    final first = await tester.startGesture(const Offset(300, 700));
    await first.moveBy(const Offset(0, -40));
    await tester.pump();
    final second = await tester.startGesture(tester.getCenter(find.text('Done')));
    await second.up();
    await tester.pump();
    final before = scroll.offset;
    await first.moveBy(const Offset(0, -100));
    await tester.pump();
    expect(scroll.offset - before, 100);
    await first.up();
    await tester.pumpAndSettle();
  });

  // Each of the two pages has an open surface next to its trigger.
  for (final (kind, isOwn, routeOf) in <(String, bool, Route<Object?> Function(WidgetBuilder builder))>[
    (
      'a MonoPageRoute',
      true,
      (builder) => MonoPageRoute(
        settings: const RouteSettings(name: 'second'),
        builder: builder,
      ),
    ),
    (
      'a PageRouteBuilder',
      false,
      (builder) => PageRouteBuilder(
        settings: const RouteSettings(name: 'second'),
        pageBuilder: (context, _, _) => builder(context),
      ),
    ),
  ]) {
    group('with an open surface on $kind,', () {
      late BuildContext first;
      late BuildContext second;
      late List<Object?> results;

      Future<void> open(WidgetTester tester, Finder trigger) async {
        results = [];
        await tester.pumpMono(
          Builder(
            builder: (context) {
              first = context;
              return const Text('First');
            },
          ),
          around: _tablet,
        );
        final route = routeOf((context) {
          second = context;
          return Column(
            children: [
              const Text('Second'),
              MonoPopover(
                title: 'Share the list',
                contentBuilder: (context, close) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Inside'),
                    _button('Send', () => Navigator.pop(context, 'sent')),
                    _button('Leave', () => Navigator.pop(context)),
                  ],
                ),
                builder: (context, controller) => _button('More', controller.toggle),
              ),
              const MonoSelect<int>(
                label: 'Size',
                options: [
                  MonoSelectOption(value: 1, label: 'Small'),
                  MonoSelectOption(value: 2, label: 'Large'),
                ],
                initialValue: 1,
              ),
            ],
          );
        });
        unawaited(Navigator.of(first).push(route).then(results.add));
        await tester.pumpAndSettle();
        await tester.tap(trigger);
        await tester.pumpAndSettle();
      }

      final popover = find.text('More');
      final select = find.text('Small');

      testWidgets('a pop of the app from the surface closes the page with its result', (tester) async {
        await open(tester, popover);
        await tester.tap(find.text('Send'));
        await tester.pumpAndSettle();
        expect(results, ['sent']);
        expect(find.text('Second'), findsNothing);
        expect(_inside, findsNothing);
        expect(find.text('First'), findsOneWidget);
      });

      // On a route that is not from this package, such a pop can also be a step of `popUntil`. A page that stays is better than
      // a page that the user loses.
      testWidgets(
        isOwn
            ? 'a pop with no result also closes the page'
            : 'a pop with no result closes only the surface, and the next one closes the page',
        (tester) async {
          await open(tester, popover);
          await tester.tap(find.text('Leave'));
          await tester.pumpAndSettle();
          expect(_inside, findsNothing);
          if (!isOwn) {
            expect(find.text('Second'), findsOneWidget);
            expect(results, isEmpty);
            Navigator.pop(second);
            await tester.pumpAndSettle();
          }
          expect(results, [null]);
          expect(find.text('First'), findsOneWidget);
        },
      );

      testWidgets('a pop at the end of a task closes the page with its result', (tester) async {
        await open(tester, select);
        expect(find.text('Large'), findsOneWidget);
        Navigator.pop(second, 'saved');
        await tester.pumpAndSettle();
        expect(results, ['saved']);
        expect(find.text('Large'), findsNothing);
        expect(find.text('First'), findsOneWidget);
      });

      testWidgets('Back and Escape close only the surface', (tester) async {
        for (final (trigger, inside) in [(popover, _inside), (select, find.text('Large'))]) {
          for (final back in [tester.systemBack, () => tester.sendKeyEvent(LogicalKeyboardKey.escape)]) {
            await open(tester, trigger);
            expect(inside, findsOneWidget);
            await back();
            await tester.pumpAndSettle();
            expect(inside, findsNothing);
            expect(find.text('Second'), findsOneWidget);
            expect(results, isEmpty);
            await tester.systemBack();
            await tester.pumpAndSettle();
            expect(results, [null]);
          }
        }
      });

      testWidgets('popUntil goes to the page, and not to the page below it, for each test of the app', (tester) async {
        for (final (test, isSecond) in <(String, bool Function(Route<Object?> route))>[
          ('withName', ModalRoute.withName('second')),
          ('the name', (route) => route.settings.name == 'second'),
          ('the type', (route) => route is PageRoute),
          ('the route', (route) => route == ModalRoute.of(second)),
          ('the arguments', (route) => route.settings.arguments == null && route is ModalRoute),
        ]) {
          for (final hasResult in [false, true]) {
            for (final trigger in [popover, select]) {
              await tester.pumpWidget(const SizedBox());
              await open(tester, trigger);
              hasResult ? Navigator.popUntilWithResult(second, isSecond, 'done') : Navigator.popUntil(second, isSecond);
              await tester.pumpAndSettle();
              expect(find.text('Second'), findsOneWidget, reason: '$test, $hasResult, $trigger');
              expect(results, isEmpty, reason: '$test, $hasResult, $trigger');
            }
          }
        }
        Navigator.popUntil(second, (route) => route.isFirst);
        await tester.pumpAndSettle();
        expect(results, [null]);
        expect(find.text('First'), findsOneWidget);
      });
    });
  }

  testWidgets('a MonoPage of a list of pages closes together with its popover, and popUntil does not close it', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final gone = <Object?>[];
    await tester.pumpMono(
      Navigator(
        key: navigator,
        pages: [
          const MonoPage<void>(name: 'first', key: ValueKey(1), child: Text('First')),
          MonoPage<void>(
            name: 'second',
            key: const ValueKey(2),
            child: MonoPopover(
              title: 'Share the list',
              contentBuilder: (context, close) => const Text('Inside'),
              builder: (context, controller) => _button('More', controller.toggle),
            ),
          ),
        ],
        onDidRemovePage: (page) => gone.add(page.name),
      ),
      around: _tablet,
      alignment: null,
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(_inside, findsOneWidget);
    navigator.currentState!.popUntil((route) => route is PageRoute);
    await tester.pumpAndSettle();
    expect(find.text('More'), findsOneWidget);
    expect(gone, isEmpty);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(gone, ['second']);
    expect(_inside, findsNothing);
    expect(find.text('First'), findsOneWidget);
  });

  testWidgets('Back on the first page of the app closes only the surface', (tester) async {
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return MonoPopover(
            title: 'Share the list',
            contentBuilder: (context, close) => const Text('Inside'),
            builder: (context, controller) => _button('More', controller.toggle),
          );
        },
      ),
      around: _tablet,
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(ModalRoute.of(page)!.isFirst, isTrue);
    await tester.systemBack();
    await tester.pumpAndSettle();
    expect(_inside, findsNothing);
    expect(find.text('More'), findsOneWidget);
  });
}
