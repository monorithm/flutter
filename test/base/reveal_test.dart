import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/bottom_edge.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/reveal.dart';

import '../common/common_tests.dart';

void main() {
  final part = find.byType(Reveal);

  Future<void> show(
    WidgetTester tester, {
    required bool open,
    bool keeps = false,
    Around around = const Around(),
    Duration? duration,
    Widget? child,
  }) => tester.pumpMono(
    Reveal(
      open: open,
      keepsContent: keeps,
      duration: duration,
      child: child ?? const SizedBox(width: 80, height: 240, child: Text('content')),
    ),
    around: around,
    settle: false,
  );

  testWidgets('the height opens and closes in the time of its travel', (tester) async {
    await show(tester, open: false);
    expect(find.text('content', skipOffstage: false), findsNothing);
    expect(tester.getSize(part).height, 0);
    await show(tester, open: true);
    expect(tester.getSize(part).height, 0);
    final time = travelTime(tester.monoAt(part), 240);
    await tester.pump();
    await tester.pump(time ~/ 2);
    expect(tester.getSize(part).height, closeTo(120, 3));
    await tester.pump(time ~/ 2 + const Duration(milliseconds: 2));
    expect(tester.getSize(part).height, 240);
    await show(tester, open: false);
    await tester.pump(time ~/ 2);
    expect(tester.getSize(part).height, closeTo(120, 3));
    await show(tester, open: true);
    expect(tester.getSize(part).height, closeTo(120, 3), reason: 'A new direction starts at the height of this frame');
    await tester.pumpAndSettle();
    expect(tester.getSize(part).height, 240);
    await show(tester, open: false);
    await tester.pumpAndSettle();
    expect(find.text('content', skipOffstage: false), findsNothing);
  });

  testWidgets('the parent gets each change of the height before its layout', (tester) async {
    for (final time in [const Duration(milliseconds: 200), Duration.zero]) {
      for (final open in [true, false]) {
        var sum = 0.0;
        var before = 0.0;
        double height() => tester.getSize(find.byType(Reveal)).height;
        Widget build(bool open) => Reveal(
          key: ValueKey(time),
          open: open,
          keepsContent: true,
          duration: time,
          onMove: (change) {
            before = height();
            sum += change;
          },
          child: const SizedBox(width: 100, height: 100),
        );
        await tester.pumpMono(const SizedBox());
        await tester.pumpMono(build(!open));
        final start = height();
        await tester.pumpMono(build(open), settle: false);
        for (var frame = 0; frame < 15; frame++) {
          final last = height();
          await tester.pump(const Duration(milliseconds: 16));
          expect(start + sum, closeTo(height(), 0.01), reason: '$time, frame $frame');
          if (height() != last) expect(before, last);
        }
        expect(sum, open ? 100 : -100);
      }
    }
  });

  testWidgets('with reduced motion, the height changes at once and the content fades', (tester) async {
    const around = Around(reducedMotion: true);
    await show(tester, open: false, around: around);
    await show(tester, open: true, around: around);
    expect(tester.getSize(part).height, 240);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    final fade = tester.widget<FadeTransition>(find.descendant(of: part, matching: find.byType(FadeTransition)));
    expect(fade.opacity.value, closeTo(0.5, 0.1));
    expect(tester.getSize(part).height, 240);
    await tester.pumpAndSettle();
    await show(tester, open: false, around: around, duration: Duration.zero);
    expect(tester.getSize(part).height, 0);
  });

  testWidgets('kept content has its state, but no focus, no semantics, and no tickers', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final child = Column(
      children: [
        const _Clock(),
        Pressable(
          source: 'button',
          focusNode: node,
          onPressed: () {},
          builder: (context, state) => const Text('inside'),
        ),
      ],
    );
    await show(tester, open: true, keeps: true, child: child);
    final clock = tester.state<_ClockState>(find.byType(_Clock));
    node.requestFocus();
    await tester.pump(const Duration(milliseconds: 300));
    expect(node.hasFocus, isTrue);
    await show(tester, open: false, keeps: true, child: child);
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    expect(tester.getSize(part).height, 0);
    expect(tester.spoken(), isEmpty);
    expect(tester.state<_ClockState>(find.byType(_Clock, skipOffstage: false)), clock);
    expect(clock.controller.isAnimating && !clock.muted, isFalse);
    expect(Visibility.of(clock.context), isFalse);
    await tester.tab();
    expect(node.hasFocus, isFalse);
    await show(tester, open: true, keeps: true, child: child);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('inside').hitTestable(), findsOneWidget);
  });

  testWidgets('openAround opens each closed part around a place, from the inner one to the outer one', (tester) async {
    final log = <String>[];
    Widget page({required bool isOpen}) => Reveal(
      open: isOpen,
      keepsContent: true,
      onOpen: () => log.add('section'),
      child: ClosedPart(
        onOpen: isOpen ? null : () => log.add('panel'),
        child: Reveal(
          open: isOpen,
          keepsContent: true,
          onOpen: () => log.add('inner section'),
          child: const Text('field'),
        ),
      ),
    );
    await tester.pumpMono(page(isOpen: false));
    final field = tester.element(find.text('field', skipOffstage: false));
    expect(Reveal.openAround(field), isTrue);
    expect(log, ['inner section', 'panel', 'section']);
    await tester.pumpMono(page(isOpen: true));
    expect(Reveal.openAround(field), isFalse);
    expect(log, hasLength(3));
  });

  testWidgets('the end in the middle of a motion gives no error', (tester) async {
    await show(tester, open: false);
    await show(tester, open: true);
    await tester.pumpWidget(const SizedBox());
    await show(tester, open: true);
    await show(tester, open: false);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('each part at the bottom edge counts one time', (tester) async {
    late double inner, outer;
    Future<void> at(Around around) => tester.pumpMono(
      BottomEdge(
        bars: 90,
        child: Builder(
          builder: (context) {
            outer = BottomEdge.of(context);
            return BottomEdge(
              barsAboveKeyboard: 60,
              child: Builder(
                builder: (context) {
                  inner = BottomEdge.of(context);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      ),
      around: around,
    );

    await at(const Around(padding: EdgeInsets.only(bottom: 34)));
    expect((outer, inner), (90, 150));
    await at(const Around(padding: EdgeInsets.only(bottom: 34), keyboard: 300));
    expect((outer, inner), (300, 360));
    await at(const Around(padding: EdgeInsets.only(bottom: 34), keyboard: 50));
    expect((outer, inner), (90, 150));
  });

  testWidgets('only the part of a view that the bars cover counts', (tester) async {
    late BuildContext inside;
    final view = GlobalKey();
    Future<double> covered(double bottom, {double keyboard = 0}) async {
      await tester.pumpMono(
        BottomEdge(
          bars: 90,
          child: Builder(
            builder: (context) {
              inside = context;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    bottom: bottom,
                    width: 100,
                    height: 200,
                    child: SizedBox(key: view),
                  ),
                ],
              );
            },
          ),
        ),
        alignment: null,
        around: Around(keyboard: keyboard),
      );
      return BottomEdge.coveredOf(inside, view.currentContext!.findRenderObject()! as RenderBox);
    }

    expect(await covered(0), 90);
    expect(await covered(40), 50);
    expect(await covered(100), 0);
    expect(await covered(0, keyboard: 600), 200);
  });

  testWidgets('the content has the same width with and with no reduced motion', (tester) async {
    double width() => tester.getSize(find.byKey(const ValueKey('content'))).width;
    for (final alignment in [CrossAxisAlignment.stretch, CrossAxisAlignment.start]) {
      final widths = <double>[];
      for (final reduced in [true, false]) {
        await tester.pumpMono(
          Column(
            crossAxisAlignment: alignment,
            children: const [
              Reveal(
                open: true,
                child: SizedBox(key: ValueKey('content'), height: 20, child: Text('short')),
              ),
            ],
          ),
          around: Around(reducedMotion: reduced),
        );
        widths.add(width());
      }
      expect(widths.toSet(), hasLength(1), reason: '$alignment');
      expect(widths.first == 390, alignment == CrossAxisAlignment.stretch);
    }
  });

  testWidgets('while a surface moves, the covered part is the part after the movement', (tester) async {
    final view = GlobalKey();
    Future<double> covered(double wayUp) async {
      await tester.pumpMono(
        Align(
          alignment: Alignment.bottomCenter,
          child: _OnItsWay(
            wayUp: wayUp,
            child: SizedBox(key: view, width: 100, height: 200),
          ),
        ),
        alignment: null,
        around: const Around(keyboard: 120),
      );
      final place = view.currentContext!;
      return BottomEdge.coveredOf(place, place.findRenderObject()! as RenderBox);
    }

    expect(await covered(0), 120);
    expect(await covered(50), 70);
    expect(await covered(300), 0);
    expect(await covered(-30), 150);
  });
}

class _OnItsWay extends SingleChildRenderObjectWidget {
  const _OnItsWay({required this.wayUp, required super.child});

  final double wayUp;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOnItsWay()..wayUp = wayUp;

  @override
  void updateRenderObject(BuildContext context, _RenderOnItsWay renderObject) => renderObject.wayUp = wayUp;
}

class _RenderOnItsWay extends RenderProxyBox implements SurfaceOnItsWay {
  @override
  double wayUp = 0;
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))
    ..repeat();
  bool get muted => !TickerMode.valuesOf(context).enabled;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: 10, child: RotationTransition(turns: controller));
}
