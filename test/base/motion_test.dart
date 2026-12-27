import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/cross_fade.dart';
import 'package:monorithm_ui/src/base/held_size.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/reveal.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  test('the time grows with the travel and has a maximum', () {
    const mono = MonoTokens();
    expect(travelTime(mono, 0), const Duration(milliseconds: 150));
    expect(travelTime(mono, 100), greaterThan(travelTime(mono, 50)));
    expect(travelTime(mono, 100000), mono.timing.max);
    expect(travelTime(mono, double.nan), const Duration(milliseconds: 150));
    expect(travelTime(mono, 200, expressive: true), greaterThan(travelTime(mono, 200)));
  });

  Widget spring(double value, List<double> values) => Builder(
    builder: (context) => SpringValue(
      value: value,
      spring: context.mono.spring.control,
      builder: (context, value, _) {
        values.add(value);
        return const SizedBox();
      },
    ),
  );

  testWidgets('a spring goes to its target, and a new target keeps the velocity', (tester) async {
    final values = <double>[];
    await tester.pumpMono(spring(0, values));
    await tester.pumpMono(spring(1, values), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    final middle = values.last;
    expect(middle, inExclusiveRange(0, 1));
    await tester.pumpMono(spring(0, values), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(values.last, greaterThan(middle - 0.05), reason: 'No jump');
    await tester.pumpAndSettle();
    expect(values.last, 0);
  });

  testWidgets('with reduced motion, a spring value changes at once', (tester) async {
    final values = <double>[];
    const around = Around(reducedMotion: true);
    await tester.pumpMono(spring(0, values), around: around);
    values.clear();
    await tester.pumpMono(spring(1, values), around: around);
    expect(values.toSet(), {1});
  });

  testWidgets('a fade plays when the system turns animations off', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Widget fade(double opacity) => SmoothOpacity(opacity: opacity, child: const SizedBox.square(dimension: 10));
    double now() => tester.widget<Opacity>(find.byType(Opacity)).opacity;
    await tester.pumpMono(fade(0), around: const Around(reducedMotion: true));
    await tester.pumpMono(fade(1), around: const Around(reducedMotion: true), settle: false);
    await tester.pump(const Duration(milliseconds: 60));
    expect(now(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(now(), 1);
  });

  testWidgets('a press makes the control smaller, and not with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      Widget scale(bool pressed) => PressScale(
        pressed: pressed,
        child: const SizedBox.square(key: Key('box'), dimension: 100),
      );
      await tester.pumpMono(scale(false), around: Around(reducedMotion: reduced));
      await tester.pumpMono(scale(true), around: Around(reducedMotion: reduced));
      expect(tester.getRect(find.byKey(const Key('box'))).width, closeTo(reduced ? 100 : 97, 0.01));
    }
  });

  testWidgets('a cross-fade keeps one place, and the old content goes away', (tester) async {
    Widget fade(String text) => CrossFade(id: text, child: Text(text));
    await tester.pumpMono(fade('one'));
    await tester.pumpMono(fade('two'), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
  });

  testWidgets('a held size keeps the box as large as the largest content', (tester) async {
    const long = Text('A much longer label'), short = Text('Label');
    await tester.pumpMono(const HeldSize(others: [long], child: short));
    final first = tester.getSize(find.byType(HeldSize));
    await tester.pumpMono(const HeldSize(others: [short], child: long));
    expect(tester.getSize(find.byType(HeldSize)), first);
  });

  testWidgets('a part opens and closes, and it fades with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      Widget part({required bool open}) =>
          Reveal(key: ValueKey(reduced), open: open, child: const SizedBox(width: 100, height: 80));
      final around = Around(reducedMotion: reduced);
      await tester.pumpMono(part(open: false), around: around);
      expect(tester.getSize(find.byType(Reveal)).height, 0);
      await tester.pumpMono(part(open: true), around: around, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final height = tester.getSize(find.byType(Reveal)).height;
      expect(height, reduced ? 80 : inExclusiveRange(0, 80));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Reveal)).height, 80);
      await tester.pumpMono(part(open: false), around: around);
      expect(tester.getSize(find.byType(Reveal)).height, 0);
    }
  });
}
