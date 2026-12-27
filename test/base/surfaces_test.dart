import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/modal_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';

import '../common/common_tests.dart';

Widget _button(String label, VoidCallback onPressed, {FocusNode? node}) => Pressable(
  source: 'button',
  onPressed: onPressed,
  focusNode: node,
  builder: (context, state) => Text(label, textDirection: TextDirection.ltr),
);

class _Popover extends StatefulWidget {
  const _Popover({this.side = SurfaceSide.below, this.align = SurfaceAlign.start, this.height = 100});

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
}
