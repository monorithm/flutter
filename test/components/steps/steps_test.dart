import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/steps/steps.dart';
import 'package:monorithm_ui/src/components/steps/steps_row.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a steps/forced-colors: Flutter has no forced colors.

const _wide = Around(size: Size(1000, 800));

void main() {
  const three = ['Delivery', 'Payment', 'Confirm'];
  const five = ['Account', 'Address', 'Delivery', 'Payment', 'Confirm'];

  Widget steps(List<String> names, {int current = 1, double? width}) => SizedBox(
    width: width,
    child: MonoSteps(label: 'Checkout steps', steps: names, current: current),
  );

  Finder body(int index) => find.byType(StepBody).at(index);
  Finder mark(int index) => find.descendant(of: body(index), matching: find.byType(DecoratedBox)).first;
  Finder line(int index) => find
      .descendant(of: find.byType(StepsRow), matching: find.byType(DecoratedBox))
      .at(find.byType(StepBody).evaluate().length + index);
  BoxDecoration look(WidgetTester tester, Finder box) => tester.widget<DecoratedBox>(box).decoration as BoxDecoration;

  /// The box of the label that shows, or null. The finder skips a label that only holds the space.
  RenderParagraph? label(WidgetTester tester, String name) {
    final labels = tester.renderObjectList<RenderParagraph>(find.text(name)).toList();
    expect(labels.length, lessThan(2), reason: name);
    return labels.firstOrNull;
  }

  testWidgets('steps/role steps/state-text steps/control: a list with the number, the label, and the state', (
    tester,
  ) async {
    for (final width in [300.0, 900.0]) {
      final moments = await tester.pumpMono(steps(three, width: width), around: _wide);
      final list = tester.getSemantics(find.bySemanticsLabel('Checkout steps'));
      expect(list.role, SemanticsRole.list);
      final roles = <SemanticsRole>[];
      list.visitChildren((child) {
        roles.add(child.role);
        return true;
      });
      expect(roles, List.filled(3, SemanticsRole.listItem));
      expect(tester.spoken(), [
        'Checkout steps',
        '1, Delivery, Completed',
        '2, Payment, Current step',
        '3, Confirm, Not completed',
      ]);
      await tester.tab();
      expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>(), reason: 'No Tab stop');
      expect(find.byType(Pressable), findsNothing);
      await tester.tap(find.byType(MonoSteps));
      expect(moments, isEmpty);
    }
  });

  testWidgets('steps/state-sign steps/one-current: the marks', (tester) async {
    await tester.pumpMono(steps(three), around: _wide);
    final mono = tester.monoAt(find.byType(MonoSteps));
    expect(look(tester, mark(0)).color, mono.color.accent);
    expect(find.descendant(of: mark(0), matching: find.byType(Text)), findsNothing);
    expect(look(tester, mark(1)).border, Border.all(color: mono.color.accent, width: 2));
    expect(look(tester, mark(1)).color!.a, 0);
    expect(look(tester, mark(2)).border, Border.all(color: mono.color.lineStrong));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    // All the steps are completed.
    await tester.pumpMono(steps(three, current: 3), around: _wide);
    for (var index = 0; index < 3; index++) {
      expect(look(tester, mark(index)).color, mono.color.accent);
    }
    expect(tester.spoken().where((text) => text.endsWith('Completed')), hasLength(3));
    await tester.pumpMono(steps(three, current: 4), around: _wide);
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('steps/line: the length and the color', (tester) async {
    for (final (width, least) in [(1000.0, 24.0), (608.0, 24.0), (300.0, 8.0)]) {
      await tester.pumpMono(steps(five, current: 2, width: width), around: _wide);
      final mono = tester.monoAt(find.byType(MonoSteps));
      final area = tester.getRect(find.byType(MonoSteps));
      for (var index = 0; index < 4; index++) {
        final rect = tester.getRect(line(index));
        expect(rect.height, 1);
        expect(rect.width, greaterThanOrEqualTo(least), reason: '$width');
        expect(rect.left - tester.getRect(body(index)).right, closeTo(10, 0.01));
        expect(tester.getRect(body(index + 1)).left - rect.right, closeTo(10, 0.01));
        expect(look(tester, line(index)).color, index < 2 ? mono.color.accent : mono.color.line);
        expect(rect.width, closeTo(tester.getSize(line(0)).width, 0.01), reason: 'All the lines have the same length');
      }
      expect(tester.getRect(body(0)).left, area.left);
      expect(tester.getRect(body(4)).right, closeTo(area.right, 0.01));
    }
  });

  testWidgets('steps/style: the sizes, the colors, and the weight', (tester) async {
    for (final (size, number) in [(1.0, 13.0), (1.2, 15.6), (2.0, 16.0), (3.0, 16.0)]) {
      await tester.pumpMono(
        steps(three),
        around: Around(size: const Size(1600, 800), textSize: size),
      );
      final mono = tester.monoAt(find.byType(MonoSteps));
      for (var index = 0; index < 3; index++) {
        expect(tester.getSize(mark(index)), const Size(22, 22));
      }
      final digit = tester.renderObject<RenderParagraph>(find.text('2'));
      expect(digit.text.style!.fontSize! * digit.textScaler.scale(1), closeTo(number, 0.01));
      final inside = tester.getRect(find.text('2'));
      expect(tester.getRect(mark(1)).expandToInclude(inside), tester.getRect(mark(1)), reason: 'The number at $size');
      final looks = [for (final name in three) label(tester, name)!.text.style!];
      expect([for (final look in looks) look.fontSize], everyElement(mono.fontSize.small));
      expect([for (final look in looks) look.color], [mono.color.fg2, mono.color.fgStrong, mono.color.fgMuted]);
      expect(looks[1].fontWeight, mono.fontWeight.strong);
      expect(looks[2].fontWeight, mono.fontWeight.regular);
      expect(digit.text.style!.color, mono.color.accentText);
    }
  });

  group('steps/narrow:', () {
    testWidgets('only the current step shows its label, and five steps need more width than three', (tester) async {
      for (final (names, width, all) in [
        (three, 447.0, false),
        (three, 448.0, true),
        (five, 607.0, false),
        (five, 608.0, true),
      ]) {
        await tester.pumpMono(steps(names, current: 2, width: width), around: _wide);
        for (final (index, name) in names.indexed) {
          expect(label(tester, name) != null, all || index == 2, reason: '$name in $width');
        }
      }
    });

    testWidgets('all the labels show in full, or only the current one', (tester) async {
      for (final density in MonoDensity.values) {
        for (var width = 560.0; width <= 640; width += 8) {
          await tester.pumpMono(
            steps(['Konto', 'Anschrift', 'Lieferung', 'Bezahlung', 'Fertig'], current: 1, width: width),
            around: Around(size: _wide.size, density: density),
          );
          for (final name in ['Konto', 'Anschrift', 'Lieferung', 'Bezahlung', 'Fertig']) {
            final text = label(tester, name);
            if (text != null) expect(text.didExceedMaxLines, isFalse, reason: '$name in $width');
          }
        }
      }
    });

    testWidgets('a long label wraps between two words, and a word that is too long ends with an ellipsis', (
      tester,
    ) async {
      await tester.pumpMono(steps(['A', 'Payment of the full order', 'C'], width: 260));
      final wrapped = label(tester, 'Payment of the full order')!;
      expect(wrapped.didExceedMaxLines, isFalse);
      expect(wrapped.size.height, greaterThan(30));
      const word = 'Bestellungs\u00fcbersicht';
      await tester.pumpMono(steps(['A', word, 'C'], width: 200));
      final cut = label(tester, word)!;
      expect(cut.didExceedMaxLines, isTrue);
      expect(tester.spoken(), contains('2, $word, Current step'));
    });

    testWidgets('with a large text, a word that is too long becomes smaller, and it is cut only at 100 %', (
      tester,
    ) async {
      const names = ['Account', 'Address', 'Delivery', 'Payment', 'Confirm'];
      for (final direction in TextDirection.values) {
        for (final textSize in [2.0, 3.0]) {
          final around = Around(size: _wide.size, textSize: textSize, direction: direction);
          await tester.pumpMono(steps(names, current: 2, width: 288), around: around);
          final text = label(tester, 'Delivery')!;
          expect(text.didExceedMaxLines, isFalse, reason: '$textSize');
          final full = tester.getRect(find.text('Delivery'));
          // Its text is smaller than the size of the user, and not smaller than the size at 100 %.
          expect(full.height, inInclusiveRange(17, text.size.height - 1));
          for (final index in [2, 3]) {
            expect(full.overlaps(tester.getRect(mark(index))), isFalse, reason: '$textSize, mark $index');
          }
          await tester.pumpMono(steps(['A', 'Bestellungs\u00fcbersicht', 'C'], width: 200), around: around);
          expect(label(tester, 'Bestellungs\u00fcbersicht')!.didExceedMaxLines, isTrue);
          final cut = tester.getRect(find.text('Bestellungs\u00fcbersicht'));
          expect(cut.height, closeTo(19, 3), reason: 'The size at 100 %');
          expect(cut.overlaps(tester.getRect(mark(2))), isFalse);
        }
      }
    });

    testWidgets('no step goes out of the container', (tester) async {
      for (final width in [200.0, 288.0, 400.0, 608.0, 900.0]) {
        for (final size in [1.0, 2.0]) {
          for (final direction in TextDirection.values) {
            await tester.pumpMono(
              steps(['Bestellungen', 'Anschrift', 'Lieferungsart', 'Bezahlung', 'Fertig'], current: 2, width: width),
              around: Around(size: _wide.size, textSize: size, direction: direction),
            );
            expect(tester.takeException(), isNull);
            final area = tester.getRect(find.byType(MonoSteps)).inflate(0.01);
            for (var index = 0; index < 5; index++) {
              expect(area.expandToInclude(tester.getRect(body(index))), area, reason: '$width $size $index');
            }
          }
        }
      }
    });
  });

  testWidgets('steps/direction: the first step is at the right, and a label keeps its direction', (tester) async {
    const long = 'Bestellungsnummern';
    await tester.pumpMono(
      steps([long, 'Payment'], current: 0, width: 150),
      around: Around(size: _wide.size, direction: TextDirection.rtl),
    );
    expect(tester.getRect(mark(0)).left, greaterThan(tester.getRect(mark(1)).right));
    final text = label(tester, long)!;
    expect(text.didExceedMaxLines, isTrue);
    expect(text.textDirection, TextDirection.ltr);
    expect(MonoIcons.check.mirror || MonoIcons.check.rtlOps != null, isFalse);
  });

  testWidgets('steps/motion: the colors change in 150 ms, and nothing moves', (tester) async {
    for (final reduced in [false, true]) {
      final around = Around(size: _wide.size, reducedMotion: reduced);
      await tester.pumpMono(steps(three, current: 0), around: around);
      final mono = tester.monoAt(find.byType(MonoSteps));
      List<Rect> places() => [for (var index = 0; index < 3; index++) tester.getRect(body(index))];
      final before = places();
      await tester.pumpMono(steps(three), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      final middle = look(tester, line(0)).color;
      expect(middle, isNot(mono.color.line));
      expect(middle, isNot(mono.color.accent));
      expect(label(tester, 'Payment')!.text.style!.color, isNot(mono.color.fgStrong));
      expect(places(), before);
      await tester.pump(const Duration(milliseconds: 80));
      expect(look(tester, line(0)).color, mono.color.accent);
      expect(label(tester, 'Payment')!.text.style!.color, mono.color.fgStrong);
      expect(places(), before);
    }
  });

  testWidgets('the number of the steps can change, and the row has an intrinsic size', (tester) async {
    await tester.pumpMono(
      const IntrinsicWidth(
        child: IntrinsicHeight(
          child: MonoSteps(label: 'Steps', steps: three, current: 1),
        ),
      ),
      around: _wide,
    );
    expect(tester.takeException(), isNull);
    expect(label(tester, 'Confirm')!.didExceedMaxLines, isFalse);
    await tester.pumpMono(steps(five), around: _wide);
    await tester.pumpMono(steps(three.take(1).toList(), current: 0), around: _wide);
    expect(tester.getRect(body(0)).left, tester.getRect(find.byType(MonoSteps)).left);
    await tester.pumpMono(steps(const [], current: 0), around: _wide);
    expect(tester.takeException(), isNull);
  });

  Widget long(BuildContext context) =>
      steps(['Lieferungsart', 'Zahlungsmethode und Rechnung', 'Anschrift', 'Bestellungsnummer', 'Fertig']);
  sizeTests('steps', {'long': long});
  contrastTests('steps', {
    'three': (context) => steps(three),
    'completed': (context) => steps(three, current: 3),
    'five': (context) => steps(five, current: 4),
  });

  testWidgets(
    'steps/style: the digits are in the middle of the mark, and the check is smaller than the mark, also with the '
    'text options of the user',
    (tester) async {
      for (final hasOptions in [false, true]) {
        if (hasOptions) tester.useTextOptions();
        await tester.pumpMono(
          steps(three, current: 1, width: 300),
          around: Around(size: Windows.narrow, textSize: hasOptions ? 2 : 1),
        );
        for (final (index, number) in ['2', '3'].indexed) {
          final text = tester.renderObject<RenderParagraph>(find.text(number));
          expect(text.size.height, greaterThanOrEqualTo(text.textSize.height), reason: number);
          // The box of the text can be larger than the digits, thus the digits count.
          final digits = text.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1)).single.toRect();
          final gap = text.localToGlobal(digits.center) - tester.getCenter(mark(index + 1));
          // The letter space of the user is after the digit.
          expect(gap.distance, lessThan(hasOptions ? 1.1 : 0.6), reason: '$number, options: $hasOptions');
        }
        final check = find.descendant(
          of: mark(0),
          matching: find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter != null),
        );
        expect(tester.getSize(check), Size.square(const StepsGeometry(MonoTokens()).checkSize));
        expect((tester.getCenter(check) - tester.getCenter(mark(0))).distance, lessThan(0.6));
      }
    },
  );

  testWidgets('steps/narrow: a scaler that is not linear, as on Android, cuts no label', (tester) async {
    for (var width = 560.0; width <= 1300; width += 40) {
      await tester.pumpMono(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const _AndroidScaler()),
            child: SizedBox(width: width, child: steps(five, current: 1)),
          ),
        ),
        around: const Around(size: Size(1400, 400)),
      );
      final shown = [
        for (final name in five)
          for (final element in find.text(name).evaluate())
            if ((element.renderObject! as RenderBox).size.width > 0) element.renderObject! as RenderParagraph,
      ];
      expect(shown.where((text) => text.didExceedMaxLines), isEmpty, reason: '$width');
      expect(shown, isNotEmpty);
    }
  });
}

/// A text size of 200 % on Android: a small text becomes two times as large, and a large text does not change.
class _AndroidScaler extends TextScaler {
  const _AndroidScaler();

  @override
  double scale(double fontSize) => fontSize * (fontSize < 20 ? 2 : math.max(1, 2 - (fontSize - 20) / 80));

  @override
  double get textScaleFactor => 2;
}
