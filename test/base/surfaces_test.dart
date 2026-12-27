import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/app/open_surfaces.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/base/bar_text.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/side_space.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';

import '../common/common_tests.dart';

Widget _button(String label, VoidCallback onPressed, {FocusNode? node}) => Pressable(
  source: 'button',
  onPressed: onPressed,
  focusNode: node,
  builder: (context, state) => Text(label, textDirection: TextDirection.ltr),
);

class _Popover extends StatefulWidget {
  const _Popover({super.key, this.side = SurfaceSide.below, this.align = SurfaceAlign.start, this.height = 100});

  final SurfaceSide side;
  final SurfaceAlign align;
  final double height;

  @override
  State<_Popover> createState() => _PopoverState();
}

class _PopoverState extends State<_Popover> {
  final MonoOverlayController controller = MonoOverlayController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnchoredSurface(
    controller: controller,
    source: 'popover',
    side: widget.side,
    align: widget.align,
    surface: (context) => ColoredBox(
      key: const Key('surface'),
      color: context.mono.color.raised,
      child: SizedBox(width: 160, height: widget.height, child: _button('Inside', () {})),
    ),
    child: _button('Trigger', controller.toggle),
  );
}

void main() {
  group('anchored', () {
    Finder surface() => find.byKey(const Key('surface'));

    fingerAndMouse('opens below the trigger, and a press on the trigger closes it', (tester, press) async {
      final moments = await tester.pumpMono(const _Popover());
      await press(find.text('Trigger'));
      await tester.pumpAndSettle();
      final trigger = tester.getRect(find.byType(AnchoredSurface));
      expect(tester.getRect(surface()).topLeft, trigger.bottomLeft + const Offset(0, 4));
      await press(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(moments.where((event) => event.source == 'popover').map((event) => event.moment), [
        MonoMoment.open,
        MonoMoment.close,
      ]);
    });

    testWidgets('a press outside closes it', (tester) async {
      await tester.pumpMono(const _Popover());
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
    });

    testWidgets('the start edge is the right edge in a layout from right to left', (tester) async {
      await tester.pumpMono(const _Popover(), around: const Around(direction: TextDirection.rtl));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface()).right, tester.getRect(find.byType(AnchoredSurface)).right);
    });

    testWidgets('it opens above when there is no space below, and it stays in the window', (tester) async {
      await tester.pumpMono(const _Popover(height: 200), alignment: Alignment.bottomRight);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(surface());
      expect(rect.bottom, lessThanOrEqualTo(tester.getRect(find.byType(AnchoredSurface)).top));
      expect(rect.right, lessThanOrEqualTo(390 - 8));
    });

    testWidgets('the focus goes into the surface and back to the trigger', (tester) async {
      await tester.pumpMono(const _Popover());
      await tester.tab();
      final trigger = FocusManager.instance.primaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, isNot(trigger));
      expect(
        find.ancestor(
          of: find.text('Inside'),
          matching: find.byWidget(FocusManager.instance.primaryFocus!.context!.widget),
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(FocusManager.instance.primaryFocus, trigger);
    });

    testWidgets('it goes out of the tree while it is open', (tester) async {
      await tester.pumpMono(const _Popover(side: SurfaceSide.above, align: SurfaceAlign.end));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface()).bottom, lessThan(tester.getRect(find.byType(AnchoredSurface)).top));
      expect(tester.getRect(surface()).right, tester.getRect(find.byType(AnchoredSurface)).right);
      await tester.pumpMono(const SizedBox());
      expect(surface(), findsNothing);
      expect(tester.takeException(), isNull);
    });

    backTests(
      'anchored',
      page: (context) => const _Popover(),
      open: (tester) => tester.tap(find.text('Trigger')),
      surface: surface,
    );
    changeTests(
      'anchored',
      page: (context) => const _Popover(),
      open: (tester) => tester.tap(find.text('Trigger')),
      content: surface,
    );
  });

  group('modal', () {
    const motion = ModalMotion(
      enter: Duration(milliseconds: 200),
      exit: Duration(milliseconds: 100),
      enterCurve: Curves.easeOut,
      exitCurve: Curves.easeIn,
    );
    Object? result;
    Widget page(BuildContext context) => _button('Open', () async {
      result = await showModalSurface<String>(
        context: context,
        source: 'dialog',
        motion: motion,
        builder: (context, animation) => Center(
          child: FadeTransition(
            opacity: animation,
            child: ColoredBox(
              key: const Key('dialog'),
              color: context.mono.color.surface,
              child: SizedBox(width: 200, height: 200, child: _button('Yes', () => Navigator.pop(context, 'yes'))),
            ),
          ),
        ),
      );
    });
    Finder dialog() => find.byKey(const Key('dialog'));

    fingerAndMouse('gives its result and the moments', (tester, press) async {
      final moments = await tester.pumpMono(Builder(builder: page));
      await press(find.text('Open'));
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      await press(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(result, 'yes');
      expect(dialog(), findsNothing);
      expect(moments.where((event) => event.source == 'dialog').map((event) => event.moment), [
        MonoMoment.open,
        MonoMoment.close,
      ]);
    });

    testWidgets('a press on the scrim closes it, and the focus goes back', (tester) async {
      await tester.pumpMono(Builder(builder: page));
      await tester.tab();
      final opener = FocusManager.instance.primaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(result, isNull);
      expect(FocusManager.instance.primaryFocus, opener);
    });

    testWidgets('with the option for no animations, the fade has its own time', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpMono(Builder(builder: page), around: const Around(reducedMotion: true));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: dialog(), matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, inExclusiveRange(0.2, 1));
    });

    backTests('modal', page: page, open: (tester) => tester.tap(find.text('Open')), surface: dialog);
    changeTests('modal', page: page, open: (tester) => tester.tap(find.text('Open')), content: dialog);
  });

  group('anchored, more:', () {
    late MonoOverlayController controller;
    setUp(() => controller = MonoOverlayController());
    tearDown(() => controller.dispose());

    Widget surfaceOf(
      MonoOverlayController controller, {
      Key key = const Key('surface'),
      double height = 100,
      double width = 160,
      Widget? content,
      Widget? trigger,
      SurfaceSide side = SurfaceSide.below,
      SurfaceAlign align = SurfaceAlign.start,
      bool movesFocus = true,
    }) => AnchoredSurface(
      controller: controller,
      source: 'popover',
      movesFocus: movesFocus,
      side: side,
      align: align,
      surface: (context) => ColoredBox(
        key: key,
        color: context.mono.color.raised,
        child: SizedBox(width: width, height: height, child: content ?? _button('Inside', () {})),
      ),
      child: trigger ?? _button('Trigger', controller.toggle),
    );
    Finder surface() => find.byKey(const Key('surface'));

    Future<void> open(WidgetTester tester) async {
      controller.open();
      await tester.pumpAndSettle();
      expect(surface(), findsOneWidget);
    }

    testWidgets('it stays above the on-screen keyboard and out of the safe areas', (tester) async {
      const around = Around(padding: EdgeInsets.only(top: 50, bottom: 34));
      await tester.pumpMono(surfaceOf(controller, height: 300), alignment: const Alignment(0, 0.1), around: around);
      await open(tester);
      final trigger = find.byType(AnchoredSurface);
      expect(tester.getRect(surface()).top, greaterThan(tester.getRect(trigger).bottom));
      await tester.pumpMono(
        surfaceOf(controller, height: 300),
        alignment: const Alignment(0, 0.1),
        around: around.copyWith(keyboard: 336),
      );
      expect(tester.getRect(surface()).bottom, lessThanOrEqualTo(tester.getRect(trigger).top));
      expect(tester.getRect(surface()).top, greaterThanOrEqualTo(58));
    });

    testWidgets('a parent that removes its bars from the values of the window changes nothing', (tester) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(viewPadding: EdgeInsets.zero, viewInsets: EdgeInsets.zero),
            child: Align(alignment: const Alignment(0, 0.2), child: surfaceOf(controller, height: 800)),
          ),
        ),
        alignment: null,
        around: const Around(padding: EdgeInsets.only(top: 50), keyboard: 300),
      );
      await open(tester);
      final rect = tester.getRect(surface());
      expect(rect.top, greaterThanOrEqualTo(58));
      expect(rect.bottom, lessThanOrEqualTo(844 - 300 - 8));
    });

    testWidgets('with little space on the two sides, it covers its trigger and has the free height', (tester) async {
      await tester.pumpMono(
        surfaceOf(controller, height: 400),
        around: const Around(size: Windows.landscape, keyboard: 200),
        alignment: const Alignment(0, -0.55),
      );
      await open(tester);
      final rect = tester.getRect(surface());
      expect(rect.top, 8);
      expect(rect.bottom, 390 - 200 - 8);
    });

    testWidgets('a trigger that keeps the focus, for example a text, is never covered', (tester) async {
      await tester.pumpMono(
        surfaceOf(controller, height: 400, movesFocus: false),
        around: const Around(size: Windows.landscape, keyboard: 200),
        alignment: const Alignment(0, -0.55),
      );
      await open(tester);
      final rect = tester.getRect(surface());
      final trigger = tester.getRect(find.byType(AnchoredSurface));
      expect(rect.overlaps(trigger), isFalse, reason: '$rect $trigger');
      expect(rect.height, greaterThan(40));
      expect(rect.bottom, lessThanOrEqualTo(390 - 200 - 8));
    });

    testWidgets('it stays on its side of a hinge', (tester) async {
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTWH(380, 0, 20, 1194),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.unknown,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      await tester.pumpMono(
        Padding(padding: const EdgeInsets.only(left: 300, top: 40), child: surfaceOf(controller)),
        alignment: Alignment.topLeft,
        around: const Around(size: Windows.tablet),
      );
      await open(tester);
      expect(tester.getRect(surface()).right, 380 - 8);
      expect(
        besideHinge(EdgeInsets.zero, const Size(800, 600), const Rect.fromLTWH(0, 300, 800, 0), Rect.zero),
        const EdgeInsets.only(bottom: 300),
      );
    });

    testWidgets('it grows from the corner at its trigger', (tester) async {
      for (final (alignment, direction, side) in [
        (Alignment.topCenter, TextDirection.ltr, SurfaceSide.below),
        (Alignment.bottomCenter, TextDirection.ltr, SurfaceSide.below),
        (Alignment.topCenter, TextDirection.rtl, SurfaceSide.below),
        (Alignment.centerLeft, TextDirection.ltr, SurfaceSide.end),
      ]) {
        await tester.pumpMono(
          surfaceOf(controller, side: side),
          alignment: alignment,
          around: Around(direction: direction),
        );
        controller.open();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1));
        final start = tester.getRect(surface());
        await tester.pumpAndSettle();
        final end = tester.getRect(surface());
        expect(start.width, lessThan(end.width));
        final trigger = tester.getRect(find.byType(AnchoredSurface));
        if (side == SurfaceSide.end) {
          expect(end.left - start.left, closeTo(4, 0.1), reason: 'It starts 4 px nearer to its trigger');
        } else if (direction == TextDirection.ltr) {
          expect(start.left, closeTo(end.left, 0.01));
        } else {
          expect(start.right, closeTo(end.right, 0.01));
        }
        if (side == SurfaceSide.end) {
          expect(start.top, closeTo(end.top, 0.01));
        } else if (end.top > trigger.top) {
          expect(end.top - start.top, closeTo(4, 0.1));
        } else {
          expect(start.bottom - end.bottom, closeTo(4, 0.1));
        }
        controller.close();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.getRect(surface()), end, reason: 'It only fades out');
        await tester.pumpAndSettle();
      }
    });

    testWidgets('with reduced motion, it does not move', (tester) async {
      await tester.pumpMono(surfaceOf(controller), around: const Around(reducedMotion: true));
      await expectNoMovement(tester, surface(), change: () async => controller.open());
      await expectNoMovement(tester, surface(), change: () async => controller.close());
    });

    testWidgets('it follows its trigger at a scroll, in the same frame', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 300),
            Align(alignment: Alignment.centerLeft, child: surfaceOf(controller)),
            const SizedBox(height: 1500),
          ],
        ),
        alignment: null,
      );
      await open(tester);
      for (final offset in [50.0, 150.0]) {
        scroll.jumpTo(offset);
        await tester.pump();
        expect(tester.getRect(surface()).top, tester.getRect(find.byType(AnchoredSurface)).bottom + 4);
      }
    });

    testWidgets('a lazy list keeps the row of its trigger, and the surface stays in the window', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView.builder(
          controller: scroll,
          itemCount: 100,
          itemBuilder: (context, i) => SizedBox(
            height: 60,
            child: i == 3 ? Align(alignment: Alignment.centerLeft, child: surfaceOf(controller)) : null,
          ),
        ),
        alignment: null,
      );
      await open(tester);
      // The finders do not search in a row that the list keeps out of view, although its surface shows above the page.
      final surface = find.byKey(const Key('surface'), skipOffstage: false);
      scroll.jumpTo(100);
      await tester.pumpAndSettle();
      final last = tester.getRect(surface);
      scroll.jumpTo(3000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(surface), last);
      expect(surface.hitTestable(), findsOne);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(tester.getRect(surface).top, tester.getRect(find.byType(AnchoredSurface)).bottom + 4);
      scroll.jumpTo(3000);
      await tester.pumpAndSettle();
      controller.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(surface, findsOne, reason: 'It has its exit');
      await tester.pumpAndSettle();
      expect(surface, findsNothing);
      expect(find.byType(AnchoredSurface, skipOffstage: false), findsNothing, reason: 'The list removes the row again');
    });

    testWidgets(
      'a screen reader finds the surface one time in each frame, while the page hides and shows its trigger',
      (tester) async {
        final controller = MonoOverlayController();
        addTearDown(controller.dispose);
        Widget page({required bool shows}) => Offstage(
          offstage: !shows,
          child: AnchoredSurface(
            controller: controller,
            source: 'popover',
            staysWhenHidden: true,
            surface: (context) => _button('Inside', () {}),
            child: _button('Trigger', controller.toggle),
          ),
        );
        await tester.pumpMono(page(shows: true));
        controller.open();
        await tester.pumpAndSettle();
        await tester.pumpMono(page(shows: false));
        // The user starts the screen reader while the surface is open.
        final reader = tester.ensureSemantics();
        await tester.pump();
        for (final shows in [false, true, false, true, false]) {
          await tester.pumpMono(page(shows: shows), settle: false);
          expect(tester.spoken(), unorderedEquals([if (shows) 'Trigger', 'Inside']));
        }
        controller.close();
        await tester.pump();
        expect(tester.spoken(), isEmpty, reason: 'The surface is in its exit');
        reader.dispose();
      },
      semanticsEnabled: false,
    );

    testWidgets('a screen reader finds a trigger that the user scrolls out of view, and then its surface', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              surfaceOf(controller, content: const Text('Inside')),
              const SizedBox(height: 3000),
              const Text('End'),
            ],
          ),
        ),
        alignment: null,
      );
      await open(tester);
      scroll.jumpTo(2000);
      await tester.pump();
      expect(tester.spoken(), ['Trigger', 'Inside', 'End']);
      controller.close();
      await tester.pumpAndSettle();
      expect(tester.spoken(), ['Trigger', 'End']);
    });

    group('a screen reader finds the surface one time in each frame, while the page opens and closes', () {
      Widget part(double height, Widget child) => ClipRect(
        child: Align(alignment: Alignment.topCenter, heightFactor: height, child: child),
      );
      for (final (name, Widget Function(double height, Widget trigger) build) in [
        ('a part with only the trigger', part),
        (
          'a part with a name and a space around the trigger',
          (height, trigger) => part(
            height,
            Semantics(
              container: true,
              label: 'Part',
              child: Padding(padding: const EdgeInsets.all(40), child: trigger),
            ),
          ),
        ),
        (
          'a part with a text next to the trigger',
          (height, trigger) => part(
            height,
            Padding(
              padding: const EdgeInsets.all(40),
              child: Column(children: [const Text('Text'), trigger]),
            ),
          ),
        ),
        (
          'a part that reads as one text',
          (height, trigger) => part(height, MergeSemantics(child: Column(children: [const Text('Text'), trigger]))),
        ),
        (
          'a part with a list',
          (height, trigger) => part(height, SizedBox(height: 200, child: ListView(children: [trigger]))),
        ),
        (
          'a part whose name changes',
          (height, trigger) => part(
            height,
            Semantics(
              container: height == 1,
              label: height == 0 ? null : 'Part',
              child: Padding(padding: const EdgeInsets.all(40), child: trigger),
            ),
          ),
        ),
      ]) {
        testWidgets(name, (tester) async {
          Widget page(double height) => build(
            height,
            AnchoredSurface(
              controller: controller,
              source: 'popover',
              staysWhenHidden: true,
              surface: (context) => _button('Inside', () {}),
              child: _button('Trigger', controller.toggle),
            ),
          );
          await tester.pumpMono(page(1));
          controller.open();
          await tester.pumpAndSettle();
          final errors = <String>[];
          for (final height in [1.0, 0.0, 0.01, 0.3, 1.0, 0.3, 0.01, 0.0, 0.0, 1.0, 0.0, 1.0]) {
            await tester.pumpMono(page(height), settle: false);
            final error = tester.takeException();
            final times = tester.spoken().where((text) => text.contains('Inside')).length;
            if (error != null || times != 1) errors.add('$height: ${error == null ? '$times' : 'error'}');
          }
          expect(errors, isEmpty);
        });
      }
    });

    testWidgets('a trigger with a size of zero in a motion does not move the surface', (tester) async {
      Widget page(double scale) => Transform.scale(scale: scale, child: surfaceOf(controller));
      await tester.pumpMono(page(1));
      await open(tester);
      final place = tester.getRect(surface());
      await tester.pumpMono(page(0));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(surface()), place);
    });

    testWidgets('the app can open the surface of a trigger that never showed', (tester) async {
      controller.open();
      await tester.pumpMono(Transform.scale(scale: 0, child: surfaceOf(controller)));
      expect(tester.takeException(), isNull);
      expect((Offset.zero & Windows.phone).contains(tester.getCenter(surface())), isTrue);
    });

    testWidgets('one press outside closes one surface of two', (tester) async {
      final inner = MonoOverlayController();
      addTearDown(inner.dispose);
      await tester.pumpMono(
        surfaceOf(
          controller,
          width: 240,
          height: 300,
          content: Align(
            alignment: Alignment.topLeft,
            child: surfaceOf(inner, key: const Key('inner'), trigger: _button('Next', inner.toggle)),
          ),
        ),
      );
      await open(tester);
      inner.open();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('inner')), findsOneWidget);
      // In the inner surface, nothing closes.
      await tester.tapAt(tester.getRect(find.byKey(const Key('inner'))).bottomRight - const Offset(5, 5));
      await tester.pumpAndSettle();
      expect((controller.isOpen, inner.isOpen), (true, true));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect((controller.isOpen, inner.isOpen), (true, false));
      inner.open();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect((controller.isOpen, inner.isOpen), (true, false));
      inner.open();
      await tester.pumpAndSettle();
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect((controller.isOpen, inner.isOpen), (true, false));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
    });

    testWidgets('it closes when a new page covers its trigger, also in a second navigator', (tester) async {
      for (final isNested in [false, true]) {
        final root = GlobalKey<NavigatorState>();
        final nested = GlobalKey<NavigatorState>();
        final page = Center(child: surfaceOf(controller));
        await tester.pumpMono(
          KeyedSubtree(
            key: UniqueKey(),
            child: isNested
                ? Navigator(
                    key: nested,
                    onGenerateRoute: (settings) => MonoPageRoute<void>(settings: settings, builder: (_) => page),
                  )
                : page,
          ),
          alignment: null,
          navigatorKey: root,
        );
        await open(tester);
        (isNested ? nested : root).currentState!.push(MonoPageRoute<void>(builder: (_) => const Text('Next page')));
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse, reason: 'nested: $isNested');
        expect(surface(), findsNothing);
        expect(find.text('Next page'), findsOneWidget);
        expect(tester.takeException(), isNull);
        (isNested ? nested : root).currentState!.pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('it closes when a parent hides its trigger', (tester) async {
      Widget page(int index) => IndexedStack(
        index: index,
        children: [
          Center(child: surfaceOf(controller)),
          const Text('Two'),
        ],
      );
      await tester.pumpMono(page(0), alignment: null);
      await open(tester);
      await tester.pumpMono(page(1), alignment: null);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(surface(), findsNothing);
    });

    testWidgets('it stays open when its trigger moves to a different place of the tree', (tester) async {
      final key = GlobalKey();
      Widget page({required bool isFirst}) {
        final content = KeyedSubtree(key: key, child: surfaceOf(controller));
        return Column(children: isFirst ? [content, const Text('B')] : [const Text('B'), Center(child: content)]);
      }

      await tester.pumpMono(page(isFirst: true));
      await open(tester);
      await tester.pumpMono(page(isFirst: false));
      expect(tester.takeException(), isNull);
      expect(surface(), findsOneWidget);
      expect(tester.getRect(surface()).top, tester.getRect(find.byType(AnchoredSurface)).bottom + 4);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
    });

    testWidgets('after a press with a finger, the focus goes to the trigger and not to a field', (tester) async {
      final other = FocusNode();
      final trigger = FocusNode();
      addTearDown(other.dispose);
      addTearDown(trigger.dispose);
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button('Other', () {}, node: other),
            surfaceOf(controller, trigger: _button('Trigger', controller.toggle, node: trigger)),
          ],
        ),
      );
      other.requestFocus();
      await tester.pump();
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(other.hasFocus, isFalse);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(trigger.hasFocus, isTrue);
    });

    testWidgets('a press on a different control closes it, and that control operates and keeps the focus', (
      tester,
    ) async {
      var presses = 0;
      final other = FocusNode();
      addTearDown(other.dispose);
      await tester.pumpMono(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button('Other', () => presses++, node: other),
            surfaceOf(controller),
          ],
        ),
      );
      await open(tester);
      await tester.click(find.text('Other'));
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(presses, 1);
      expect(other.hasFocus, isTrue);
    });

    testWidgets('a surface that opens at the start of a press does not end the press', (tester) async {
      final events = <String>[];
      await tester.pumpMono(
        surfaceOf(
          controller,
          trigger: Listener(
            onPointerDown: (_) => controller.open(),
            onPointerUp: (_) => events.add('up'),
            onPointerCancel: (_) => events.add('cancel'),
            child: const SizedBox.square(
              dimension: 44,
              child: ColoredBox(color: Color.from(alpha: 1, red: 1, green: 0, blue: 0)),
            ),
          ),
        ),
      );
      final press = await tester.startGesture(tester.getCenter(find.byType(AnchoredSurface)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(surface(), findsOneWidget);
      await press.up();
      await tester.pumpAndSettle();
      expect(events, ['up']);
      await tester.systemBack();
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
    });

    testWidgets('the part of the page around a trigger that goes away gets the focus', (tester) async {
      Widget page({required bool hasRow}) => FocusHome(
        child: SizedBox.expand(child: Center(child: hasRow ? surfaceOf(controller) : const Text('Empty'))),
      );
      await tester.pumpMono(page(hasRow: true), alignment: null);
      await open(tester);
      final inside = FocusManager.instance.primaryFocus;
      await tester.pumpMono(page(hasRow: false), alignment: null);
      expect(surface(), findsNothing);
      expect(FocusManager.instance.primaryFocus, isNot(inside));
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
      expect(tester.takeException(), isNull);
      // The guard of Back went away with it.
      expect(await tester.binding.handlePopRoute(), isFalse);
    });

    testWidgets('a controller that is open at the start, and a new controller during a build', (tester) async {
      controller.open();
      await tester.pumpMono(surfaceOf(controller));
      expect(surface(), findsOneWidget);
      final next = MonoOverlayController();
      addTearDown(next.dispose);
      await tester.pumpMono(surfaceOf(next));
      expect(surface(), findsNothing);
      final third = MonoOverlayController(isOpen: true);
      addTearDown(third.dispose);
      await tester.pumpMono(surfaceOf(third));
      expect(tester.takeException(), isNull);
      expect(surface(), findsOneWidget);
    });

    testWidgets('it opens again during its exit, and it goes away in the middle of a motion', (tester) async {
      await tester.pumpMono(surfaceOf(controller));
      await open(tester);
      controller.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await open(tester);
      controller.close();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpMono(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('anchored in a modal:', () {
    final controller = MonoOverlayController();
    tearDownAll(controller.dispose);
    Future<List<MonoMomentEvent>> open(WidgetTester tester, {bool dismissible = true}) async {
      final moments = await tester.pumpMono(
        Builder(
          builder: (context) => _button(
            'Open',
            () => showModalSurface<void>(
              context: context,
              source: 'dialog',
              dismissible: dismissible,
              motion: const ModalMotion(
                enter: Duration(milliseconds: 200),
                exit: Duration(milliseconds: 100),
                enterCurve: Curves.easeOut,
                exitCurve: Curves.easeIn,
              ),
              builder: (context, animation) => Center(
                child: ColoredBox(
                  key: const Key('dialog'),
                  color: context.mono.color.surface,
                  child: SizedBox(
                    width: 200,
                    height: 200,
                    child: Center(
                      child: AnchoredSurface(
                        controller: controller,
                        source: 'popover',
                        surface: (context) => ColoredBox(
                          key: const Key('surface'),
                          color: context.mono.color.raised,
                          child: SizedBox(width: 100, height: 100, child: _button('Inside', () {})),
                        ),
                        child: _button('Trigger', controller.toggle),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      return moments;
    }

    Finder dialog() => find.byKey(const Key('dialog'));
    Finder surface() => find.byKey(const Key('surface'));

    fingerAndMouse('it is above the dialog, and the press on the scrim closes only the surface', (tester, press) async {
      await open(tester);
      await press(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Inside').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(dialog(), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
    });

    testWidgets('Escape and Back close the surface first, then the dialog', (tester) async {
      for (final byKey in [true, false]) {
        await open(tester);
        Future<void> back() async {
          byKey ? await tester.sendKeyEvent(LogicalKeyboardKey.escape) : await tester.systemBack();
          await tester.pumpAndSettle();
        }

        await tester.tap(find.text('Trigger'));
        await tester.pumpAndSettle();
        await back();
        expect(surface(), findsNothing);
        expect(dialog(), findsOneWidget);
        await back();
        expect(dialog(), findsNothing);
      }
    });

    testWidgets('the surface closes together with the dialog', (tester) async {
      await open(tester);
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      final navigator = Navigator.of(tester.element(dialog()));
      navigator.popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      expect(surface(), findsNothing);
      expect(dialog(), findsNothing);
      expect(controller.isOpen, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog that needs an answer stays after a press on the scrim, with no sound', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final moments = await open(tester, dismissible: false);
      calls.clear();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      expect(calls.where((call) => call.startsWith('SystemSound')), isEmpty);
      expect(moments.where((event) => event.moment == MonoMoment.close), isEmpty);
    });

    testWidgets('two quick presses on the scrim close one dialog, and not the page', (tester) async {
      await open(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('the name tip of a control in a bar has the full text size', (tester) async {
      await tester.pumpMono(
        BarText(
          child: MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
        ),
        around: const Around(textSize: 2),
      );
      await tester.hover(find.byType(MonoIconButton));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      final text = tester.renderObject<RenderParagraph>(find.text('Search'));
      expect(text.textScaler.scale(10), 20);
    });

    testWidgets('a surface of the page does not go below an open side sheet; a surface in the sheet does not move', (
      tester,
    ) async {
      final holder = Object();
      for (final direction in TextDirection.values) {
        for (final isInSheet in [false, true]) {
          final popover = Align(
            alignment: isInSheet ? AlignmentDirectional.topEnd : const AlignmentDirectional(-0.1, -1),
            child: _Popover(key: ValueKey((direction, isInSheet)), align: SurfaceAlign.center),
          );
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpMono(
            isInSheet ? const SizedBox() : popover,
            navigatorKey: navigator,
            around: Around(direction: direction),
          );
          // A sheet is above the page, not in it.
          if (isInSheet) {
            navigator.currentState!
                .push(PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => popover))
                .ignore();
            await tester.pumpAndSettle();
          }
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          final before = tester.getRect(find.byKey(const Key('surface')));
          final space = SideSpace.of(tester.element(find.text('Trigger')))..hold(holder, 150);
          await tester.pumpAndSettle();
          final after = tester.getRect(find.byKey(const Key('surface')));
          if (isInSheet) {
            expect(after, before);
          } else if (direction == TextDirection.ltr) {
            expect(after.right, lessThanOrEqualTo(240));
          } else {
            expect(after.left, greaterThanOrEqualTo(150));
          }
          space.release(holder);
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byKey(const Key('surface'))), before);
        }
      }
    });

    testWidgets('a surface of a trigger in a bar has the full text size', (tester) async {
      await tester.pumpMono(const BarText(child: _Popover()), around: const Around(textSize: 2));
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      double scale(String text) => MediaQuery.textScalerOf(tester.element(find.text(text))).scale(10);
      expect(scale('Trigger'), 13);
      expect(scale('Inside'), 20);
    });

    testWidgets('the control that opened a dialog goes away: the next control gets the focus', (tester) async {
      late StateSetter update;
      var isThere = true;
      late BuildContext page;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isThere)
                  Builder(
                    builder: (context) {
                      page = context;
                      return _button(
                        'Delete',
                        () => showModalSurface<void>(
                          context: context,
                          source: 'dialog',
                          motion: const ModalMotion(
                            enter: Duration(milliseconds: 200),
                            exit: Duration(milliseconds: 100),
                            enterCurve: Curves.easeOut,
                            exitCurve: Curves.easeIn,
                          ),
                          builder: (context, animation) =>
                              FadeTransition(opacity: animation, child: _button('Yes', () => Navigator.pop(context))),
                        ),
                      );
                    },
                  ),
                _button('Next', () {}),
              ],
            );
          },
        ),
      );
      expect(page.mounted, isTrue);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      update(() => isThere = false);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      // The exit starts slowly.
      final opacity = tester.widget<FadeTransition>(
        find.ancestor(of: find.text('Yes'), matching: find.byType(FadeTransition)).first,
      );
      expect(opacity.opacity.value, greaterThan(0.8));
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(find.descendant(of: find.byWidget(focused.widget), matching: find.text('Next')), findsOneWidget);
    });

    testWidgets('each surface is in the list of the open surfaces, from its first frame to the end of its exit', (
      tester,
    ) async {
      await open(tester);
      expect(OpenSurfaces.any, isTrue);
      controller.open();
      await tester.pumpAndSettle();
      controller.close();
      await tester.pumpAndSettle();
      expect(OpenSurfaces.any, isTrue);
      Navigator.pop(tester.element(find.byKey(const Key('dialog'))));
      await tester.pump(const Duration(milliseconds: 20));
      expect(OpenSurfaces.any, isTrue);
      await tester.pumpAndSettle();
      expect(OpenSurfaces.any, isFalse);

      await tester.pumpMono(const _Popover());
      await tester.tap(find.text('Trigger'));
      await tester.pump();
      expect(OpenSurfaces.any, isTrue);
      await tester.pumpMono(const SizedBox());
      expect(OpenSurfaces.any, isFalse);
    });
  });
}
