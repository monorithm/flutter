import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/held_size.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/spoken.dart';
import 'package:monorithm_ui/src/base/state_block.dart';
import 'package:monorithm_ui/src/base/state_mark.dart';
import 'package:monorithm_ui/src/base/touch_target.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  const part = Key('part');

  group('the target', () {
    testWidgets('keeps the size of the look, and takes the width of a stretched column', (tester) async {
      await tester.pumpMono(const TouchTarget(child: SizedBox(key: part, width: 100, height: 20)));
      expect(tester.getSize(find.byType(TouchTarget)), const Size(100, 44));
      expect(tester.getSize(find.byKey(part)), const Size(100, 20));
      await tester.pumpMono(
        const SizedBox(
          width: 300,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [TouchTarget(child: SizedBox(key: part, height: 20))],
          ),
        ),
      );
      expect(tester.getSize(find.byKey(part)), const Size(300, 20));
    });

    testWidgets('puts the look at the start side in the two directions', (tester) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          const TouchTarget(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox.square(key: part, dimension: 20),
          ),
          around: Around(direction: direction),
        );
        final target = tester.getRect(find.byType(TouchTarget));
        final look = tester.getRect(find.byKey(part));
        expect(direction == TextDirection.ltr ? look.left - target.left : target.right - look.right, 0);
      }
    });
  });

  group('the focus ring', () {
    Future<void> show(WidgetTester tester, {required FocusRingForm form, double radius = 8}) => tester.pumpMono(
      FocusRing(key: part, show: true, radius: radius, form: form, child: const SizedBox(width: 100, height: 40)),
    );

    testWidgets('is 2 px wide and 2 px from the control, and takes no space', (tester) async {
      await show(tester, form: FocusRingForm.outside);
      final ring = tester.monoAt(find.byKey(part)).color.ring;
      expect(tester.getSize(find.byKey(part)), const Size(100, 40));
      expect(
        find.byKey(part),
        paints..drrect(
          outer: RRect.fromLTRBR(-4, -4, 104, 44, const Radius.circular(12)),
          inner: RRect.fromLTRBR(-2, -2, 102, 42, const Radius.circular(10)),
          color: ring,
        ),
      );
    });

    testWidgets('of a round control is round, also with a radius that is larger than the control', (tester) async {
      await show(tester, form: FocusRingForm.outside, radius: 999);
      expect(
        find.byKey(part),
        paints..drrect(
          outer: RRect.fromLTRBR(-4, -4, 104, 44, const Radius.circular(24)),
          inner: RRect.fromLTRBR(-2, -2, 102, 42, const Radius.circular(22)),
        ),
      );
    });

    testWidgets('inside a row stays in the row', (tester) async {
      await show(tester, form: FocusRingForm.inside, radius: 0);
      expect(
        find.byKey(part),
        paints..drrect(
          outer: RRect.fromLTRBR(0, 0, 100, 40, Radius.zero),
          inner: RRect.fromLTRBR(2, 2, 98, 38, Radius.zero),
        ),
      );
    });

    testWidgets('on a photo is white with a dark gap in the two themes', (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpMono(
          const FocusRing(key: part, show: true, form: FocusRingForm.media, child: SizedBox.square(dimension: 40)),
          around: Around(brightness: brightness),
        );
        final color = tester.monoAt(find.byKey(part)).color;
        expect(
          find.byKey(part),
          paints
            ..drrect(color: color.mediaGround)
            ..drrect(color: color.mediaFg),
        );
      }
    });
  });

  testWidgets('the press scale is 0.97, and 1 with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        const PressScale(pressed: true, child: SizedBox.square(key: part, dimension: 100)),
        around: Around(reducedMotion: reduced),
      );
      expect(tester.getRect(find.byKey(part)).width, closeTo(reduced ? 100 : 97, 0.01));
    }
  });

  testWidgets('a held size has the largest size, and only the content is there for a screen reader', (tester) async {
    await tester.pumpMono(
      const HeldSize(
        key: part,
        others: [
          SizedBox(width: 200, height: 10, child: Text('Hidden')),
          Spinner(delayed: false),
        ],
        child: Text('Shown'),
      ),
    );
    expect(tester.getSize(find.byKey(part)).width, 200);
    expect(find.semantics.byLabel('Hidden'), findsNothing);
    expect(find.semantics.byLabel('Shown'), findsOne);
    expect(tester.hasRunningAnimations, isFalse, reason: 'A hidden spinner does not turn');
  });

  testWidgets('the words of a field tell necessary, not valid, and the cause', (tester) async {
    late BuildContext context;
    await tester.pumpMono(
      Builder(
        builder: (value) {
          context = value;
          return const SizedBox();
        },
      ),
    );
    final must = spokenField(context, label: 'Email', isRequired: true, error: 'Add an email', help: 'For the receipt');
    expect(must.label, startsWith('Email'));
    expect(must.label.length, greaterThan('Email'.length));
    expect(must.hint, endsWith('Add an email'));
    expect(must.hint!.length, greaterThan('Add an email'.length));
    expect(
      spokenField(context, label: 'Email', enabled: false, error: 'Add an email', disabledReason: 'Sign in first').hint,
      'Sign in first',
    );
    expect(spokenField(context, label: 'Email', help: 'For the receipt'), (label: 'Email', hint: 'For the receipt'));
    expect(joinSpoken(context, [null, '']), isNull);
    expect(spokenOpen(context, open: true), isNot(spokenOpen(context, open: false)));
  });

  group('the state block', () {
    const block = StateBlock(
      icon: MonoIcon(MonoIcons.search),
      title: 'No results',
      description: 'Try a different word, or remove a filter to see more products of the shop.',
      headingLevel: 2,
      actions: [
        SizedBox(key: Key('first'), width: 200, height: 44),
        SizedBox(key: Key('second'), width: 200, height: 44),
      ],
    );

    testWidgets('is in the center, and the actions go to a second line', (tester) async {
      await tester.pumpMono(const SizedBox(width: 320, child: block));
      final center = tester.getCenter(find.byType(StateBlock)).dx;
      for (final finder in [find.byType(MonoIcon), find.text('No results'), find.byKey(const Key('first'))]) {
        expect(tester.getCenter(finder).dx, closeTo(center, 0.5));
      }
      expect(
        tester.getRect(find.byKey(const Key('second'))).top - tester.getRect(find.byKey(const Key('first'))).bottom,
        8,
      );
    });

    testWidgets('has a heading with a level, and the icon has no name', (tester) async {
      await tester.pumpMono(block);
      expect(tester.semanticsOf(find.text('No results')).headingLevel, 2);
      await tester.pumpMono(const StateBlock(title: 'No results'));
      expect(tester.semanticsOf(find.text('No results')).headingLevel, 0);
    });

    sizeTests('the state block', {'full': (_) => block});
    contrastTests('the state block', {'full': (_) => block});
  });

  group('the state mark', () {
    testWidgets('has a check, a ring of 2 px, or a ring of 1 px', (tester) async {
      for (final brightness in Brightness.values) {
        final color = MonoTokens(brightness: brightness).color;
        for (final (state, border, width) in [
          (MarkState.done, color.accent, 1.0),
          (MarkState.current, color.accent, 2.0),
          (MarkState.upcoming, color.lineStrong, 1.0),
        ]) {
          await tester.pumpMono(
            StateMark(
              state: state,
              size: 24,
              child: const SizedBox.square(key: part, dimension: 8),
            ),
            around: Around(brightness: brightness),
          );
          final look =
              tester
                      .widget<DecoratedBox>(
                        find.descendant(of: find.byType(StateMark), matching: find.byType(DecoratedBox)),
                      )
                      .decoration
                  as BoxDecoration;
          expect((look.border! as Border).top.color, border);
          expect((look.border! as Border).top.width, width);
          expect(look.color!.a, state == MarkState.done ? 1 : 0);
          expect(find.byKey(StateMark.checkKey), state == MarkState.done ? findsOne : findsNothing);
          expect(find.byKey(part), state == MarkState.done ? findsNothing : findsOne);
          expect(tester.getSize(find.byType(StateMark)), const Size.square(24));
        }
      }
    });
  });
}
