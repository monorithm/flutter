import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/check_mark.dart';
import 'package:monorithm_ui/src/base/choice_row.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';
import '../common/letters.dart';

void main() {
  const mark = SizedBox.square(key: Key('mark'), dimension: 20);
  final markPlace = find.byKey(const Key('mark'));

  double opacityOf(WidgetTester tester, Finder finder) => tester
      .widgetList<Opacity>(find.ancestor(of: finder, matching: find.byType(Opacity)))
      .fold(1, (all, widget) => all * widget.opacity);

  group('the row of a choice', () {
    testWidgets('a mark at the start is on the first line, and a mark at the end is in the center of the row', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final markAtEnd in [false, true]) {
          await tester.pumpMono(
            ChoiceRow(mark: mark, markAtEnd: markAtEnd, label: 'Alerts', description: 'A message for each new comment'),
            around: Around(direction: direction, textSize: 2),
          );
          final row = tester.getRect(find.byType(ChoiceRow));
          final label = tester.getRect(find.text('Alerts'));
          final place = tester.getRect(markPlace);
          expect(place.center.dy, closeTo((markAtEnd ? row : label).center.dy, 0.6), reason: '$direction $markAtEnd');
          final isLeft = (direction == TextDirection.ltr) != markAtEnd;
          expect(isLeft ? place.left : place.right, isLeft ? row.left : row.right);
        }
      }
    });

    testWidgets('with no text below it, the label is in the center of the row', (tester) async {
      for (final density in MonoDensity.values) {
        for (final (enabled, reason) in [(true, null), (false, null), (true, 'Not shown while it is enabled')]) {
          await tester.pumpMono(
            ChoiceRow(mark: mark, label: 'Alerts', enabled: enabled, disabledReason: reason),
            around: Around(density: density),
          );
          final center = tester.getRect(find.byType(ChoiceRow)).center.dy;
          expect(tester.getRect(find.text('Alerts')).center.dy, closeTo(center, 0.01), reason: '$density $enabled');
          expect(tester.getRect(markPlace).center.dy, closeTo(center, 0.01), reason: '$density $enabled');
        }
      }
    });

    testWidgets('it is as high as the target, and it grows with the text', (tester) async {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          const ChoiceRow(mark: mark, label: 'Alerts'),
          around: Around(density: density),
        );
        expect(tester.getSize(find.byType(ChoiceRow)).height, MonoTokens(density: density).size.targetMin);
      }
      await tester.pumpMono(
        const ChoiceRow(
          mark: mark,
          label: 'A long label that goes to a second line on a narrow phone',
          description: 'Text',
        ),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      expect(tester.getSize(find.byType(ChoiceRow)).height, greaterThan(140));
    });

    testWidgets('a text at the end is on the baseline of the label, and an icon is on the center of its first line', (
      tester,
    ) async {
      const icon = SizedBox.square(key: ValueKey('icon'), dimension: 20);
      const small = Text('New', style: TextStyle(fontSize: 11, height: 1));
      Future<double> show(Widget? end, MonoDensity density) async {
        await tester.pumpMono(
          ChoiceRow(mark: mark, label: 'Alerts', description: 'A message', end: end),
          around: Around(density: density),
        );
        final line = lettersOf(tester, 'Alerts').single.center.dy;
        expect(tester.getCenter(markPlace).dy, closeTo(line, 1), reason: '$density $end');
        return line - tester.getRect(find.byType(ChoiceRow)).top;
      }

      for (final density in MonoDensity.values) {
        final line = await show(null, density);
        // The label does not move for an end part.
        expect(await show(icon, density), line);
        expect(tester.getCenter(find.byKey(const ValueKey('icon'))).dy, closeTo(tester.getCenter(markPlace).dy, 0.5));
        expect(await show(small, density), line);
        expect(baselineOf(tester, 'New'), closeTo(baselineOf(tester, 'Alerts'), 0.01));
      }
    });

    testWidgets('a disabled row has a dim label, and the cause stays readable', (tester) async {
      await tester.pumpMono(
        const ChoiceRow(
          mark: mark,
          label: 'Alerts',
          description: 'Help',
          error: 'Error',
          disabledReason: 'Your organization controls this option',
          enabled: false,
        ),
      );
      final dim = tester.monoAt(find.text('Alerts')).opacity.disabled;
      expect(opacityOf(tester, find.text('Alerts')), dim);
      expect(opacityOf(tester, find.text('Your organization controls this option')), 1);
      expect(find.text('Help'), findsNothing);
      expect(find.text('Error'), findsNothing);
    });

    testWidgets('a new error goes to the screen reader one time', (tester) async {
      Widget row({String? error, bool enabled = true}) => ExcludeSemantics(
        child: ChoiceRow(mark: mark, label: 'Alerts', error: error, enabled: enabled),
      );
      await tester.pumpMono(row(error: 'At the start'));
      expect(tester.spoken(), isEmpty, reason: 'The user did not cause it');
      await tester.pumpMono(row(), settle: false);
      await tester.pumpMono(row(error: 'It did not apply'), settle: false);
      await tester.pump();
      expect(tester.spoken(), ['It did not apply']);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.spoken(), isEmpty);
      await tester.pumpMono(row(error: 'A different one', enabled: false), settle: false);
      await tester.pump();
      expect(tester.spoken(), isEmpty, reason: 'A disabled control has no error');
    });
  });

  group('the box with a mark', () {
    BoxDecoration look(WidgetTester tester) =>
        tester
                .widget<DecoratedBox>(find.descendant(of: find.byType(CheckMark), matching: find.byType(DecoratedBox)))
                .decoration
            as BoxDecoration;
    final painted = find.descendant(of: find.byType(Transform), matching: find.byType(CustomPaint));

    testWidgets('it has the fill, the border, and the size of the contract', (tester) async {
      for (final density in MonoDensity.values) {
        for (final (value, invalid) in [(false, false), (true, false), (null, false), (false, true), (true, true)]) {
          await tester.pumpMono(
            CheckMark(value: value, invalid: invalid),
            around: Around(density: density),
          );
          final mono = tester.monoAt(find.byType(CheckMark));
          final geometry = CheckboxGeometry(mono);
          expect(tester.getSize(find.byType(CheckMark)), Size.square(geometry.boxSize));
          expect(look(tester).color, value == false ? mono.color.surface : mono.color.accent);
          expect(
            (look(tester).border! as Border).top.color,
            invalid
                ? mono.color.danger
                : value == false
                ? mono.color.fieldLine
                : mono.color.accent,
          );
        }
      }
    });

    testWidgets('the mark grows, goes out as the same mark, and does not move with reduced motion', (tester) async {
      Widget box(bool? value) => CheckMark(value: value);
      double size() => tester.getRect(painted).width;
      await tester.pumpMono(box(null));
      final full = size();
      expect(painted, paints..path(style: PaintingStyle.stroke, strokeWidth: 2));
      final dash = tester.widget<CustomPaint>(painted).painter;
      await tester.pumpMono(box(false), settle: false);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      expect(size(), inExclusiveRange(0, full));
      expect(tester.widget<CustomPaint>(painted).painter!.shouldRepaint(dash!), isFalse, reason: 'It stays a dash');
      await tester.pumpAndSettle();
      expect(size(), closeTo(0, 0.001));

      const around = Around(reducedMotion: true);
      await tester.pumpMono(box(false), around: around);
      await tester.pumpMono(box(true), around: around, settle: false);
      expect(size(), full, reason: 'At once');
      await tester.pump(const Duration(milliseconds: 40));
      final mono = tester.monoAt(find.byType(CheckMark));
      expect(look(tester).color, isNot(mono.color.accent), reason: 'The change of color stays');
    });

    testWidgets('the focus ring is around the box, and it is not dim', (tester) async {
      await tester.pumpMono(const CheckMark(value: true, enabled: false, ring: true));
      expect(tester.widget<FocusRing>(find.byType(FocusRing)).show, isTrue);
      expect(find.ancestor(of: find.byType(FocusRing), matching: find.byType(Opacity)), findsNothing);
      expect(opacityOf(tester, painted), tester.monoAt(painted).opacity.disabled);
    });
  });
}
