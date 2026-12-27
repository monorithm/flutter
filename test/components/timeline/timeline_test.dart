import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/state_mark.dart';
import 'package:monorithm_ui/src/l10n/direction.dart';
import 'package:monorithm_ui/src/components/timeline/timeline.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';

void main() {
  testWidgets('timeline: the minus sign stays on the line of its number', (tester) async {
    const text = 'The refund of the order is \u2212\$300.00 today';
    for (var width = 200.0; width < 390; width += 5) {
      await tester.pumpMono(
        SizedBox(
          width: width,
          child: const MonoTimeline(
            label: 'Order',
            current: 0,
            steps: [MonoTimelineStep(label: text, date: 'March 4', note: text)],
          ),
        ),
        settle: false,
      );
      expect(find.textContaining(text), findsWidgets);
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
  });

  const steps = [
    MonoTimelineStep(label: 'Paid', date: '26 Oct, 09:14'),
    MonoTimelineStep(label: 'Shipped', date: '27 Oct, 08:30', note: 'with the courier'),
    MonoTimelineStep(label: 'Delivered', date: 'Expected 28 Oct'),
  ];
  const status = 'Status of the order';
  MonoTimeline order(int current, {List<MonoTimelineStep> steps = steps}) =>
      MonoTimeline(label: status, steps: steps, current: current);
  Finder timeline() => find.byType(MonoTimeline);
  Finder marks() => find.byType(StateMark);
  Finder lines() => find.descendant(of: find.byType(PositionedDirectional), matching: find.byType(SmoothBox));
  BoxDecoration look(WidgetTester tester, Finder part) =>
      tester.widget<DecoratedBox>(find.descendant(of: part, matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  RenderParagraph paragraph(WidgetTester tester, String text) => tester.renderObject<RenderParagraph>(find.text(text));
  TextStyle style(WidgetTester tester, String text) => paragraph(tester, text).text.style!;
  List<SemanticsNode> items(WidgetTester tester) {
    final nodes = <SemanticsNode>[];
    tester.getSemantics(timeline()).visitChildren((node) {
      nodes.add(node);
      return true;
    });
    return nodes;
  }

  testWidgets('timeline/role: a list with its name, and an item for each step in the sequence of time', (tester) async {
    await tester.pumpMono(order(1));
    final list = tester.semanticsOf(timeline());
    expect(list.role, SemanticsRole.list);
    expect(list.label, status);
    expect(items(tester).map((node) => node.role), List.filled(3, SemanticsRole.listItem));
    expect(items(tester).map((node) => node.label.split('\n').first), ['Paid', 'Shipped', 'Delivered']);
  });

  testWidgets('timeline/state-text: assistive technology reads the state of each step', (tester) async {
    await tester.pumpMono(order(1));
    expect(items(tester).map((node) => node.value), ['Completed', 'Current step', 'Not completed']);
    expect(items(tester)[1].label, 'Shipped\n27 Oct, 08:30 \u00b7 with the courier');
  });

  testWidgets('timeline/state-sign: a check, a dot in a ring of 2 px, and an empty ring of 1 px', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpMono(order(1), around: Around(brightness: brightness));
      final color = tester.monoAt(timeline()).color;
      Border ring(int index) => look(tester, marks().at(index)).border! as Border;
      final check = find.byKey(StateMark.checkKey);
      expect(check, findsOne);
      expect(tester.getSize(check), const Size.square(12));
      expect(find.descendant(of: marks().first, matching: check), findsOne);
      expect(look(tester, marks().first).color, color.accent);

      final dot = find.descendant(of: marks().at(1), matching: find.byType(DecoratedBox)).last;
      expect(tester.getSize(dot), const Size.square(6));
      expect(tester.getCenter(dot), tester.getCenter(marks().at(1)));
      expect(tester.widget<DecoratedBox>(dot).decoration, BoxDecoration(color: color.accent, shape: BoxShape.circle));
      expect((ring(1).top.width, ring(1).top.color), (2, color.accent));

      expect((ring(2).top.width, ring(2).top.color), (1, color.lineStrong));
      expect(look(tester, marks().last).color, color.surface);
      expect(find.descendant(of: marks().last, matching: find.byType(DecoratedBox)), findsOne);
    }
  });

  testWidgets('timeline/one-current: the index of the current step gives the state of each step', (tester) async {
    for (final (current, states) in [
      (0, [MarkState.current, MarkState.upcoming, MarkState.upcoming]),
      (2, [MarkState.done, MarkState.done, MarkState.current]),
      (3, List.filled(3, MarkState.done)),
      (10000, List.filled(3, MarkState.done)),
      (-1, List.filled(3, MarkState.upcoming)),
    ]) {
      await tester.pumpMono(order(current));
      expect(tester.widgetList<StateMark>(marks()).map((mark) => mark.state), states, reason: '$current');
    }
    await tester.pumpMono(order(0, steps: const []));
    expect(marks(), findsNothing);
  });

  testWidgets('timeline/date: each step shows its date, and a note that is not empty comes after it', (tester) async {
    await tester.pumpMono(
      order(
        1,
        steps: const [
          MonoTimelineStep(label: 'Paid', date: '26 Oct', note: 'with a card'),
          MonoTimelineStep(label: 'Shipped', date: '27 Oct', note: ' '),
          MonoTimelineStep(label: 'Delivered', date: 'The date is not known'),
        ],
      ),
    );
    expect(find.text('${isolate('26 Oct')} \u00b7 ${isolate('with a card')}'), findsOne);
    expect(find.text('27 Oct'), findsOne);
    expect(find.text('The date is not known'), findsOne);
  });

  testWidgets('timeline/line: 1 px from mark to mark, with the accent color after a completed step', (tester) async {
    for (final scale in [1.0, 1.6, 2.0]) {
      await tester.pumpMono(order(1), around: Around(textSize: scale));
      final color = tester.monoAt(timeline()).color;
      expect(lines(), findsNWidgets(2));
      expect(look(tester, lines().first).color, color.accent);
      expect(look(tester, lines().last).color, color.line);
      for (var i = 0; i < 2; i++) {
        final line = tester.getRect(lines().at(i));
        final mark = tester.getRect(marks().at(i));
        expect(line.width, 1);
        expect(line.center.dx, mark.center.dx);
        expect(line.top, closeTo(mark.bottom, 0.01));
        expect(line.bottom, closeTo(tester.getRect(marks().at(i + 1)).top, 0.01));
      }
    }
  });

  testWidgets('timeline/layout: the mark is at the center of the first line, also with a larger text', (tester) async {
    const long = 'The courier has the parcel and brings it to the address of the customer in the next days';
    final longSteps = [steps.first, const MonoTimelineStep(label: long, date: '27 Oct'), steps.last];
    for (final density in MonoDensity.values) {
      for (final scale in [1.0, 1.6, 2.0]) {
        await tester.pumpMono(
          SizedBox(width: 240, child: order(1, steps: longSteps)),
          around: Around(textSize: scale, density: density),
        );
        final text = paragraph(tester, long);
        final top = tester.getTopLeft(find.text(long));
        final first = text.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 1),
          boxHeightStyle: BoxHeightStyle.max,
        );
        final mark = tester.getRect(marks().at(1));
        expect(mark.size, const Size.square(20));
        expect(top.dx - mark.right, 12);
        expect(top.dy + first.first.toRect().center.dy, closeTo(mark.center.dy, 0.75), reason: '$density $scale');
        expect(text.didExceedMaxLines, isFalse);
        expect(text.size.height, greaterThan(first.first.toRect().height * 2.5), reason: 'Three lines or more');
        expect(tester.getTopLeft(find.text('27 Oct')).dy, greaterThan(top.dy + text.size.height));
        expect(tester.getSize(timeline()).width, lessThanOrEqualTo(240));
        // The line becomes longer with the text.
        expect(tester.getSize(lines().at(1)).height, greaterThan(text.size.height));
      }
    }
  });

  testWidgets('timeline/style: the sizes, the weights, and the colors', (tester) async {
    await tester.pumpMono(order(1));
    final mono = tester.monoAt(timeline());
    for (final (label, color, weight) in [
      ('Paid', mono.color.fg, mono.fontWeight.regular),
      ('Shipped', mono.color.fgStrong, mono.fontWeight.strong),
      ('Delivered', mono.color.fg2, mono.fontWeight.regular),
    ]) {
      expect(style(tester, label).fontSize, mono.fontSize.small);
      expect(style(tester, label).color, color);
      expect(style(tester, label).fontWeight, weight);
    }
    for (final date in ['26 Oct, 09:14', 'Expected 28 Oct']) {
      expect(style(tester, date).fontSize, mono.fontSize.caption);
      expect(style(tester, date).color, mono.color.fgMuted);
    }
  });

  testWidgets('timeline/direction: the marks mirror, and a date keeps the direction of its script', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(order(1), around: Around(direction: direction));
      final isLtr = direction == TextDirection.ltr;
      final mark = tester.getRect(marks().first);
      final text = tester.getRect(find.text('Paid'));
      expect(isLtr ? text.left - mark.right : mark.left - text.right, 12);
      expect(tester.getCenter(lines().first).dx, mark.center.dx);
      expect(paragraph(tester, '26 Oct, 09:14').textDirection, TextDirection.ltr);
      final date = tester.getRect(find.text('26 Oct, 09:14'));
      expect(isLtr ? date.left : date.right, isLtr ? text.left : text.right);
    }
    // The check has no mirror.
    expect(find.ancestor(of: find.byKey(StateMark.checkKey), matching: find.byType(Transform)), findsNothing);
  });

  testWidgets('timeline/direction: a date and its note keep their directions and their sequence', (tester) async {
    Future<double Function(String part)> show(String date, String note, TextDirection direction) async {
      await tester.pumpMono(
        MonoTimeline(
          label: 'Status',
          current: 0,
          steps: [MonoTimelineStep(label: 'Shipped', date: date, note: note)],
        ),
        around: Around(direction: direction),
      );
      expect(tester.nodeOf(find.textContaining(note)).label, contains('$date \u00b7 $note'));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains(note)),
      );
      return (part) {
        final at = paragraph.text.toPlainText().indexOf(part);
        return paragraph.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1)).single.left;
      };
    }

    var left = await show('\u0627\u0644\u064a\u0648\u0645', '5 parcels', TextDirection.rtl);
    expect(left('5'), lessThan(left('parcels')));
    expect(left('parcels'), lessThan(left('\u0627')));
    left = await show('28/10', '\u0645\u0639', TextDirection.ltr);
    expect(left('28/10'), lessThan(left('\u0645')));
  });

  testWidgets('timeline/motion: only the colors change, in 150 ms, also with reduced motion', (tester) async {
    for (final reducedMotion in [false, true]) {
      final around = Around(reducedMotion: reducedMotion);
      await tester.pumpMono(order(1), around: around);
      final color = tester.monoAt(timeline()).color;
      final places = [for (var i = 0; i < 3; i++) tester.getRect(marks().at(i))];
      await tester.pumpMono(order(2), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      expect(look(tester, lines().last).color, isNot(anyOf(color.accent, color.line)));
      expect(look(tester, marks().at(1)).color, isNot(anyOf(color.accent, color.surface)));
      expect(style(tester, 'Delivered').color, isNot(anyOf(color.fg2, color.fgStrong)));
      expect([for (var i = 0; i < 3; i++) tester.getRect(marks().at(i))], places);
      await tester.pump(const Duration(milliseconds: 80));
      expect(look(tester, lines().last).color, color.accent);
      expect(look(tester, marks().at(1)).color, color.accent);
      expect(style(tester, 'Delivered').color, color.fgStrong);
    }
  });

  fingerAndMouse('timeline/confirmed: a press or a new date does not change the current step', (tester, press) async {
    await tester.pumpMono(order(1));
    await press(find.text('Delivered'));
    await tester.pump(const Duration(days: 2));
    await tester.pumpMono(
      order(
        1,
        steps: [
          steps[0],
          steps[1],
          const MonoTimelineStep(label: 'Delivered', date: '1 Jan'),
        ],
      ),
    );
    expect(tester.widgetList<StateMark>(marks()).map((mark) => mark.state), [
      MarkState.done,
      MarkState.current,
      MarkState.upcoming,
    ]);
  });

  fingerAndMouse('timeline/control: a step gets no focus and emits no moment', (tester, press) async {
    final moments = await tester.pumpMono(order(1));
    await press(find.text('Shipped'));
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(moments, isEmpty);
    expect(find.descendant(of: timeline(), matching: find.byType(Focus)), findsNothing);
    for (final node in items(tester)) {
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      expect(node.getSemanticsData().flagsCollection.isButton, isFalse);
    }
  });

  // n/a timeline/forced-colors: Flutter has no forced colors.

  final samples = <String, WidgetBuilder>{'steps': (_) => order(1), 'completed': (_) => order(3)};
  sizeTests('timeline', samples);
  contrastTests('timeline', samples);
}
