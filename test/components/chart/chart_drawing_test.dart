import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/chart/chart_layout.dart';
import 'package:monorithm_ui/src/components/chart/chart_look.dart';
import 'package:monorithm_ui/src/components/chart/chart_model.dart';
import 'package:monorithm_ui/src/components/chart/chart_painter.dart';
import 'package:monorithm_ui/src/components/chart/chart_plot.dart';

import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';
import 'chart_samples.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _goal = MonoChartGoal(label: 'Goal', value: 17800);
const _one = MonoChartSeries(
  label: 'Trips',
  values: [2100, 4300, 6100, 8900, 11200, 14100, 18400, 20100, 21600, 23200],
);
const _names = MonoChartCategories.names([
  'Photos',
  'Videos',
  'Documents and spreadsheets',
  'Music',
  'Archives',
  'Other files',
]);
const _near = [
  MonoChartSeries(label: 'North', values: [30, 32, 31, 35, 38, 37, 40, 42, 41, 44]),
  MonoChartSeries(label: 'South and south-west region', values: [28, 27, 30, 31, 34, 36, 38, 40, 42, 43]),
  MonoChartSeries(label: 'East', values: [35, 34, 36, 35, 37, 38, 39, 41, 42, 42]),
];

MonoChart _named({MonoChartCategories categories = _names}) => trips(
  variant: MonoChartVariant.bar,
  categories: categories,
  series: [
    MonoChartSeries(label: 'Storage', values: [for (var i = 0; i < categories.length; i++) 10.0 + i * 7 % 5]),
  ],
);

/// The charts with the most texts.
final Map<String, MonoChart> _full = {
  'line': trips(projectedFrom: 7),
  'area with a goal': trips(variant: MonoChartVariant.area, series: const [_one], projectedFrom: 7, goal: _goal),
  'area with a high goal': trips(
    variant: MonoChartVariant.area,
    series: const [_one],
    projectedFrom: 9,
    goal: const MonoChartGoal(label: 'The limit of the subscription', value: 24000),
  ),
  'line with a goal below': trips(
    series: const [_one],
    projectedFrom: 2,
    goal: const MonoChartGoal(label: 'Goal', value: 4400),
  ),
  'bars with a goal': trips(variant: MonoChartVariant.bar, count: 6, projectedFrom: 4, goal: _goal),
  'near lines': trips(series: _near),
  'stacked': stacks(projectedFrom: 4),
  'names': _named(),
  'below zero': stacks(series: refunds),
  'days': trips(
    variant: MonoChartVariant.bar,
    categories: MonoChartCategories.dates(days(60)),
    series: letters(3, length: 60),
  ),
};

/// Lines of 10 values with different shapes.
final List<List<double>> _shapes = [
  [for (var i = 0; i < 10; i++) 10.0 + i * 9],
  [for (var i = 0; i < 10; i++) 100.0 - i * 9],
  [for (var i = 0; i < 10; i++) 50.0 + (i.isEven ? 40 : -40)],
  List.filled(10, 60),
  [90, 5, 5, 5, 60, 95, 95, 5, 5, 5],
  [-40, -20, 0, 20, 40, 60, 40, 20, 0, -20],
];

/// The layout of a line with a projection, with the look and the texts of the chart that shows.
PlotLayout _layoutOf(WidgetTester tester, List<double> values, int from, double width, {MonoChartGoal? goal}) {
  final PlotLayout(:look, :model) = tester.plot;
  return PlotLayout(
    model: ChartModel(
      variant: MonoChartVariant.line,
      categories: MonoChartCategories.dates(months(10)),
      series: [MonoChartSeries(label: 'Bus', values: values)],
      texts: model.texts,
      formats: MonoFormats.of(tester.element(plotFinder)),
      projectedFrom: from,
      goal: goal,
      unit: 'trips',
    ),
    look: look,
    width: width,
    axisTitle: 'Trips',
  );
}

/// Each text of the plot with its box, from the start of the plot that shows.
Map<String, Rect> _textsOf(PlotLayout layout) {
  final names = layout.namesAt(layout.model.positions);
  Rect inPlot(Rect rect) => rect.shift(layout.plot.topLeft);
  return {
    if (layout.axisTitle case final title?) 'title of the axis': title.rect,
    if (layout.legend case final legend?)
      for (final item in legend.items) 'legend ${item.name.text.plainText}': item.name.rect,
    for (final tick in layout.ticks) 'tick ${tick.text.plainText}': tick.rect,
    for (final label in layout.categories)
      if (label.rect.left < layout.plot.width + 8)
        'category ${label.text.plainText} ${label.rect.left}': label.rect.shift(layout.plot.bottomLeft),
    if (layout.projected != null)
      if (layout.projectedAt(0) case final rect?) 'projected': rect.shift(Offset(layout.plot.left, 0)),
    if (layout.goalRect case final rect?) 'goal': inPlot(rect),
    if (layout.lastRect case final rect?) 'last value': inPlot(rect),
    for (final (s, name) in layout.names.indexed)
      if (names[s] case final place?)
        'name ${name.plainText}': Offset(layout.plot.right, layout.plot.top + place.y - name.height / 2) & name.size,
  };
}

/// The drawing of the axes, with its painter.
Finder get _axes => find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is AxisPainter);

/// The lines of the grid as they are on the screen, from the top left corner of the drawing.
List<Rect> _gridOf(WidgetTester tester) {
  final color = tester.monoAt(plotFinder).color;
  final lines = <Rect>[];
  expect(
    _axes,
    paints..everything((method, arguments) {
      if (method != #drawRect) return true;
      final own = (arguments.last as Paint).color.toARGB32();
      if (own == color.lineSubtle.toARGB32() || own == color.lineStrong.toARGB32()) lines.add(arguments.first as Rect);
      return true;
    }),
  );
  return lines;
}

/// The width that a text needs. From right to left, the first line of a text with two lines goes out of the box of the text,
/// and the number of pixels is different on each system. Thus the letters count, and not only the box.
double _widthOf(TextPainter text, Rect place) {
  final boxes = text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.plainText.length));
  return boxes.map((box) => box.right).fold(place.width, math.max) - boxes.map((box) => box.left).fold(0.0, math.min);
}

/// The letters of the texts in the plot as they are on the screen, from the top left corner of the drawing.
Map<String, Rect> _lettersOf(WidgetTester tester) {
  final layout = tester.plot;
  Rect lettersOf(TextPainter text, Rect place) {
    final left = layout.look.isRtl ? layout.width - place.right : place.left;
    // A space at the end of a line has a box, but no letter.
    return RegExp(r'\S+')
        .allMatches(text.plainText)
        .expand((word) => text.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end)))
        .map((box) => box.toRect())
        .reduce((a, b) => a.expandToInclude(b))
        .shift(Offset(left, place.top));
  }

  return {
    if (layout.lastText case final text?) 'last value': lettersOf(text, layout.lastRect!.shift(layout.plot.topLeft)),
    if (layout.goalText case final text?) 'goal': lettersOf(text, layout.goalRect!.shift(layout.plot.topLeft)),
    if (layout.projected case final text?)
      if (layout.projectedAt(0) case final place?)
        'projected': lettersOf(text, place.shift(Offset(layout.plot.left, 0))),
  };
}

void main() {
  for (final options in [false, true]) {
    testWidgets(
      'chart/text-space: no text is on a different text${options ? ', with the text options of the user' : ''}',
      (tester) async {
        if (options) tester.useTextOptions();
        for (final MapEntry(key: name, value: chart) in _full.entries) {
          for (final width in [320.0, 390.0, 834.0]) {
            for (final textSize in options ? [1.0, 2.0] : [1.0, 1.3, 2.0, 3.0]) {
              await tester.pumpMono(const SizedBox());
              await tester.pumpChart(
                chart,
                around: Around(size: Size(width, 844), textSize: textSize),
              );
              expect(tester.takeException(), isNull);
              final layout = tester.plot;
              final texts = _textsOf(layout).entries.toList();
              final box = (Offset.zero & Size(layout.width, layout.height)).inflate(17);
              for (var i = 0; i < texts.length; i++) {
                final (a, first) = (texts[i].key, texts[i].value);
                final reason = '$name, $width px, $textSize: $a $first';
                // The names of a plot that scrolls go out of its box.
                final isCut = layout.scrolls && a.startsWith('category');
                expect(first.left >= box.left && first.top >= box.top, isTrue, reason: reason);
                expect(isCut || first.right <= box.right, isTrue, reason: reason);
                for (var j = i + 1; j < texts.length; j++) {
                  final both = first.intersect(texts[j].value);
                  expect(both.width > 1 && both.height > 1.5, isFalse, reason: '$reason, ${texts[j]}');
                }
              }
              if (!options) continue;
              for (final TextPainter(text: span) in [
                for (final tick in layout.ticks) tick.text,
                ...layout.names,
                ?layout.lastText,
                ?layout.goalText,
              ]) {
                final TextStyle(:height, :letterSpacing, :wordSpacing, :fontWeight) = span!.style!;
                expect(
                  (height, letterSpacing, wordSpacing, fontWeight),
                  (2, 2, 4, FontWeight.bold),
                  reason: '$name, $span',
                );
              }
            }
          }
        }
      },
    );
  }

  testWidgets('chart/text-space: there is a space between the title of the value axis and its highest label', (
    tester,
  ) async {
    for (final options in [false, true]) {
      if (options) tester.useTextOptions();
      for (final MapEntry(key: name, value: chart) in _full.entries) {
        for (final density in MonoDensity.values) {
          for (final width in [320.0, 390.0, 1280.0]) {
            for (final textSize in [1.0, 2.0, 3.0]) {
              await tester.pumpMono(const SizedBox());
              await tester.pumpChart(
                chart,
                around: Around(size: Size(width, 844), density: density, textSize: textSize),
              );
              final layout = tester.plot;
              Rect lettersOf(PlacedText it) => it.text
                  .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: it.text.plainText.length))
                  .map((box) => box.toRect())
                  .reduce((a, b) => a.expandToInclude(b))
                  .shift(it.rect.topLeft);
              final title = layout.axisTitle!;
              final highest = layout.ticks.reduce((a, b) => a.rect.top < b.rect.top ? a : b);
              final reason = '$name, $density, $width px, $textSize, options $options';
              final lines = highest.rect.top - title.rect.bottom;
              expect(lettersOf(highest).top - lettersOf(title).bottom, greaterThanOrEqualTo(4), reason: reason);
              // The label of the projected values has its own line between the two.
              expect(lines, greaterThanOrEqualTo(4 - 0.01), reason: reason);
              if (layout.projected == null) expect(lines, lessThanOrEqualTo(8 + 0.01), reason: reason);
              expect(layout.plot.height, moreOrLessEquals(300, epsilon: 0.01), reason: reason);
            }
          }
        }
      }
    }
  });

  testWidgets('chart/text-space: the goal and the last value have different places for many shapes', (tester) async {
    for (final textSize in [1.0, 2.0]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpChart(
        trips(series: const [_one], projectedFrom: 7, goal: _goal),
        around: Around(textSize: textSize),
      );
      for (final values in _shapes) {
        for (final from in [1, 2, 5, 9]) {
          for (final distance in [-60.0, -8.0, -2.0, 0.0, 2.0, 8.0, 60.0]) {
            for (final width in [270.0, 560.0]) {
              final goal = MonoChartGoal(label: 'Goal', value: values[from - 1] + distance);
              final layout = _layoutOf(tester, values, from, width, goal: goal);
              final (first, last) = (layout.goalRect!, layout.lastRect!);
              final reason = '$values from $from, goal $distance, $width px, $textSize: $first $last';
              expect(first.overlaps(last), isFalse, reason: reason);
              for (final box in [first, last]) {
                expect(box.left >= -0.01 && box.right <= layout.plot.width + 0.01, isTrue, reason: reason);
                expect(box.top >= -0.01 && box.bottom <= layout.plot.height + 0.01, isTrue, reason: reason);
              }
              layout.dispose();
            }
          }
        }
      }
    }
  });

  testWidgets('chart/text-space: no line goes through the last value and the goal', (tester) async {
    for (final direction in TextDirection.values) {
      for (final textSize in [1.0, 2.0]) {
        for (final (series, goal) in [(bus, null), (_one, _goal)]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpChart(
            trips(variant: MonoChartVariant.area, series: [series], projectedFrom: 7, goal: goal),
            around: Around(
              direction: direction,
              textSize: textSize,
              locale: Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
            ),
          );
          final layout = tester.plot;
          for (final box in [layout.lastRect!, ?layout.goalRect]) {
            expect(isCrossed(layout, box), isFalse, reason: '${series.label}, ${direction.name}, $textSize: $box');
          }
        }
      }
    }
  });

  testWidgets('chart/text-space: no line of the grid goes through the letters of a text of the plot', (tester) async {
    var gaps = 0;
    for (final options in [false, true]) {
      if (options) tester.useTextOptions();
      for (final direction in TextDirection.values) {
        for (final textSize in [1.0, 2.0]) {
          for (final MapEntry(key: name, value: chart) in _full.entries) {
            for (final width in [320.0, 390.0, 834.0]) {
              await tester.pumpMono(const SizedBox());
              await tester.pumpChart(
                chart,
                around: Around(size: Size(width, 844), textSize: textSize, direction: direction),
              );
              final layout = tester.plot;
              final lines = _gridOf(tester);
              final reason = '$name, $width px, $textSize, ${direction.name}, options $options';
              for (final MapEntry(key: part, value: letters) in _lettersOf(tester).entries) {
                for (final line in lines) {
                  expect(line.overlaps(letters), isFalse, reason: '$reason: $part $letters, $line');
                }
              }
              // Each value of the axis keeps its line, and a gap is only at a text.
              for (final tick in layout.model.scale.ticks) {
                final y = layout.plot.top + layout.model.scale.positionOf(tick) / 100 * layout.plot.height;
                final own = [
                  for (final line in lines)
                    if ((line.top - y).abs() < 0.01) line,
                ];
                expect(own, isNotEmpty, reason: '$reason: $tick');
                if (own.length == 1 && (own.single.width - layout.plot.width).abs() < 0.01) continue;
                gaps += 1;
                final lost = layout.plot.width - own.fold(0.0, (sum, line) => sum + line.width);
                // A space of 4 px at the two sides of each text.
                final texts = [
                  for (final (text, place) in [(layout.goalText, layout.goalRect), (layout.lastText, layout.lastRect)])
                    if (text != null && place != null) _widthOf(text, place) + 8,
                ].fold(0.0, (sum, width) => sum + width);
                expect(lost, lessThanOrEqualTo(texts + 0.01), reason: '$reason: $tick');
              }
            }
          }
        }
      }
    }
    expect(gaps, greaterThan(0));
  });

  testWidgets('chart/text-space: the line of the grid is complete while the last value does not show', (tester) async {
    await tester.pumpChart(
      trips(variant: MonoChartVariant.area, series: [bus], projectedFrom: 7),
      around: const Around(density: MonoDensity.pointer),
    );
    bool isFull() => _gridOf(tester).every((line) => (line.width - tester.plot.plot.width).abs() < 0.01);
    expect(isFull(), isFalse);
    final mouse = await tester.hover(plotFinder);
    await mouse.moveTo(tester.pointAt(0, 2));
    await tester.pumpAndSettle();
    expect(tester.texts.showsLast, isFalse);
    expect(isFull(), isTrue);
  });

  testWidgets('chart/text-space: a line goes through the last value only when no place is free', (tester) async {
    for (final textSize in [1.0, 2.0]) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpChart(
        trips(series: const [_one], projectedFrom: 7),
        around: Around(textSize: textSize),
      );
      for (final values in _shapes) {
        for (final from in [1, 2, 5, 9]) {
          for (final width in [270.0, 560.0]) {
            final layout = _layoutOf(tester, values, from, width);
            final last = layout.lastRect!;
            final point = layout.targetOf((series: 0, index: from - 1)).center;
            bool isFree(double left, double top) {
              final box = Offset(left.clamp(0, math.max(layout.plot.width - last.width, 0)), top) & last.size;
              return top >= 0 && box.bottom <= layout.plot.height && !isCrossed(layout, box.inflate(4));
            }

            final hasPlace = [
              for (final left in [point.dx, point.dx - last.width / 2, point.dx - last.width])
                for (var push = 0.0; push < 300; push += 4) ...[
                  isFree(left, point.dy - 11 - push - last.height),
                  isFree(left, point.dy + 11 + push),
                ],
            ].contains(true);
            expect(
              hasPlace && isCrossed(layout, last),
              isFalse,
              reason: '$values from $from, $width px, $textSize: $last',
            );
            layout.dispose();
          }
        }
      }
    }
  });

  testWidgets('chart/labels: the names are at the ends of the lines, or in a legend', (tester) async {
    await tester.pumpChart(trips(), around: _desktop);
    expect(tester.plot.names.map((name) => name.plainText), ['Bus', 'Train']);
    expect(tester.plot.legend, isNull);
    await tester.pumpChart(trips(series: _near), around: _desktop);
    final places = tester.plot.namesAt(tester.plot.model.positions);
    expect(places.any((place) => place!.moved), isTrue);
    await tester.pumpChart(
      trips(series: _near),
      around: const Around(size: Windows.narrow),
    );
    expect(tester.plot.names, isEmpty);
    expect(tester.plot.legend!.items.length, 3);
    expect(tester.heard, contains('Series, North, South and south-west region, East'));
    // Two series of bars have a legend. One series has no legend.
    await tester.pumpChart(trips(variant: MonoChartVariant.bar), around: _desktop);
    expect(tester.plot.legend!.items.length, 2);
    await tester.pumpChart(
      trips(variant: MonoChartVariant.bar, series: const [bus]),
      around: _desktop,
    );
    expect(tester.plot.legend, isNull);
  });

  testWidgets('chart/axis-labels: 4 to 6 labels, or 3 to 5 in the layout of a phone', (tester) async {
    for (final (size, least, most) in [(Windows.desktop, 4, 6), (Windows.phone, 3, 5)]) {
      for (final count in [6, 10, 12, 30, 90]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpChart(
          trips(
            variant: MonoChartVariant.area,
            categories: MonoChartCategories.dates(count > 12 ? days(count) : months(count)),
            series: letters(1, length: count),
          ),
          around: Around(size: size),
        );
        expect(tester.plot.ticks.length, inInclusiveRange(least, most));
        expect(tester.plot.categories.length, inInclusiveRange(least, most), reason: '$count at $size');
      }
      // The visible part of a plot that scrolls has this number of labels.
      await tester.pumpChart(
        trips(
          variant: MonoChartVariant.bar,
          categories: MonoChartCategories.dates(days(364)),
          series: letters(3, length: 364),
        ),
        around: Around(size: size),
      );
      final layout = tester.plot;
      final visible = layout.categories.where((label) => label.rect.center.dx < layout.plot.width).length;
      expect(visible, inInclusiveRange(least, most), reason: '$size, ${layout.contentWidth}');
    }
  });

  testWidgets('chart/names: each bar has its name, and a larger text has no ellipsis', (tester) async {
    await tester.pumpChart(_named(), around: _desktop);
    expect(tester.plot.categories.length, 6);
    expect(tester.plot.categories.any((label) => label.text.didExceedMaxLines), isFalse);
    // At the usual text size, a phone shows all the bars at one time.
    await tester.pumpChart(_named());
    expect(tester.plot.scrolls, isFalse);
    expect(tester.plot.categories.length, 6);
    // A word does not go on in the second line: it ends with an ellipsis.
    for (final label in tester.plot.categories) {
      final text = label.text.plainText;
      final next = label.text.getLineBoundary(const TextPosition(offset: 0)).end;
      expect(next == text.length || text[next - 1] == ' ' || text[next] == ' ' || label.text.maxLines == 1, isTrue);
    }
    for (final textSize in [2.0, 3.0]) {
      await tester.pumpChart(
        _named(),
        around: Around(size: Windows.narrow, textSize: textSize),
      );
      expect(tester.plot.scrolls, isTrue);
      expect(tester.plot.categories.length, 6);
      expect(tester.plot.categories.any((label) => label.text.didExceedMaxLines), isFalse);
    }
    // Names with a number are a sequence.
    await tester.pumpChart(_named(categories: MonoChartCategories.names([for (var i = 1; i <= 40; i++) 'Week $i'])));
    expect(tester.plot.scrolls, isFalse);
    expect(tester.plot.categories.length, lessThan(20));
  });

  testWidgets('chart/density: the sizes of the labels', (tester) async {
    for (final (density, axis, name) in [(MonoDensity.pointer, 11.0, 12.0), (MonoDensity.touch, 12.0, 13.0)]) {
      await tester.pumpChart(
        trips(),
        around: Around(size: Windows.desktop, density: density),
      );
      final look = tester.plot.look;
      expect(look.axis.fontSize, axis);
      expect(look.axis.color, look.mono.color.fgMuted);
      expect(look.name.fontSize, name);
    }
  });

  group('chart/height:', () {
    testWidgets('the plot has 300 px or more, and it uses the height of a higher chart', (tester) async {
      await tester.pumpChart(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: trips()),
              Expanded(
                child: trips(series: const [_one], summary: List.filled(40, 'A long summary.').join(' ')),
              ),
            ],
          ),
        ),
        around: _desktop,
      );
      final charts = tester
          .widgetList<CustomPaint>(plotFinder)
          .map((w) => (w.painter! as MarksPainter).layout)
          .toList();
      expect(charts.first.plot.height, greaterThan(400));
      expect(charts.last.plot.height, greaterThanOrEqualTo(300));
      final boxes = find.byType(MonoChart);
      expect(tester.getSize(boxes.first).height, tester.getSize(boxes.last).height);
      final plots = find.byType(ChartPlot);
      expect(tester.getBottomLeft(plots.first).dy, tester.getBottomLeft(plots.last).dy);
    });

    testWidgets('a box that is too low tells it to the developer', (tester) async {
      await tester.pumpMono(SizedBox(width: 358, height: 250, child: trips()));
      expect(tester.takeException().toString(), contains('overflowed by'));
      await tester.pumpMono(SizedBox(width: 358, height: 700, child: trips()));
      expect(tester.takeException(), isNull);
      expect(tester.plot.plot.height, greaterThan(400));
    });

    testWidgets('with no limit of its width, the chart has its usual width', (tester) async {
      final summary = List.filled(40, 'A long summary.').join(' ');
      for (final view in MonoChartView.values) {
        final chart = trips(summary: summary, initialView: view, key: ValueKey(view));
        for (final box in [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(child: chart),
          ),
          SingleChildScrollView(child: Row(children: [chart, const SizedBox(width: 20)])),
          SingleChildScrollView(
            child: Center(child: IntrinsicWidth(child: chart)),
          ),
        ]) {
          await tester.pumpMono(box, alignment: null, around: _desktop);
          expect(tester.takeException(), isNull, reason: '$view ${box.runtimeType}');
          expect(tester.getSize(find.byType(MonoChart)).width, 514, reason: '$view ${box.runtimeType}');
        }
      }
    });

    testWidgets('next to its table, the plot has the height of 12 rows or less', (tester) async {
      await tester.pumpChart(trips(initialView: MonoChartView.both), around: _desktop);
      expect(tester.getSize(find.byType(ChartPlot)).height, closeTo(tester.getSize(find.byType(Table)).height, 24));
      expect(tester.plot.plot.height, greaterThan(400));
      await tester.pumpChart(
        trips(
          initialView: MonoChartView.both,
          categories: MonoChartCategories.dates(days(30)),
          series: letters(1, length: 30),
          key: const ValueKey('long'),
        ),
        around: _desktop,
      );
      expect(tester.plot.plot.height, 300);
      // Below the plot, the table keeps its height.
      await tester.pumpChart(trips(initialView: MonoChartView.both, key: const ValueKey('phone')));
      expect(tester.plot.plot.height, 300);
      expect(tester.getTopLeft(find.byType(Table)).dy, greaterThan(tester.getBottomLeft(plotFinder).dy - 8));
    });
  });

  testWidgets('chart/area-fill: only the first line has a fill, and it ends at the last actual value', (tester) async {
    await tester.pumpChart(trips(variant: MonoChartVariant.area, projectedFrom: 7), around: _desktop);
    final color = tester.monoAt(plotFinder).color.accentSoft.toARGB32();
    final fills = <Rect>[];
    expect(
      plotFinder,
      paints..everything((method, arguments) {
        if (method == #drawPath && (arguments.last as Paint).color.toARGB32() == color) {
          fills.add((arguments.first as Path).getBounds());
        }
        return true;
      }),
    );
    expect(fills, hasLength(1));
    final layout = tester.plot;
    expect(fills.single.left, closeTo(layout.xOf(0), 0.5));
    expect(fills.single.right, closeTo(layout.xOf(6), 0.5));
    // The highest actual value of the first line. The second line is below it.
    expect(fills.single.top, closeTo(layout.targetOf((series: 0, index: 5)).center.dy, 0.5));
  });

  group('chart/projected:', () {
    testWidgets('a dashed line after the last actual value, with a label', (tester) async {
      await tester.pumpChart(
        trips(variant: MonoChartVariant.area, series: const [_one], projectedFrom: 7),
        around: _desktop,
      );
      final layout = tester.plot;
      expect(layout.projected!.plainText, 'Projected');
      expect(layout.model.lastActual, 6);
      expect(plain(layout.lastText!.plainText), '18,400 trips \u00b7 Jul');
      expect(tester.texts.showsLast, isTrue);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.pointAt(0, 2));
      await tester.pump();
      expect(tester.texts.showsLast, isFalse);
    });

    testWidgets('the label stays in view when the plot scrolls', (tester) async {
      await tester.pumpChart(
        trips(
          variant: MonoChartVariant.bar,
          categories: MonoChartCategories.dates(days(60)),
          series: letters(3, length: 60),
          projectedFrom: 40,
          goal: const MonoChartGoal(label: 'Goal', value: 50),
        ),
      );
      final layout = tester.plot;
      expect(layout.projectedAt(0), isNull);
      final end = layout.projectedAt(layout.contentWidth - layout.plot.width)!;
      expect(end.left, greaterThanOrEqualTo(0));
      expect(end.right, lessThanOrEqualTo(layout.plot.width + 0.01));
      // chart/goal: its text is a part of the plot that does not scroll.
      expect(layout.goalRect!.right, lessThanOrEqualTo(layout.plot.width));
    });
  });

  testWidgets('chart/goal: the axis includes the goal, and the bars do not hide its text', (tester) async {
    await tester.pumpChart(
      trips(
        variant: MonoChartVariant.bar,
        goal: const MonoChartGoal(label: 'Goal', value: 90000),
      ),
      around: _desktop,
    );
    expect(tester.plot.model.scale.max, greaterThanOrEqualTo(90000));
    expect(plain(tester.plot.goalText!.plainText), 'Goal 90,000 trips');
    expect(tester.heard, contains('Goal 90,000 trips'));
    final texts = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is TextsPainter);
    expect(texts, paints..rect(color: tester.monoAt(plotFinder).color.surface));
  });

  testWidgets('chart/goal: a long name goes to a new line, and the value shows', (tester) async {
    await tester.pumpChart(
      trips(goal: const MonoChartGoal(label: 'The limit of the subscription for this year', value: 52000)),
      around: const Around(size: Windows.narrow),
    );
    final text = tester.plot.goalText!;
    expect(text.didExceedMaxLines, isFalse);
    expect(text.computeLineMetrics().length, greaterThan(1));
    expect(plain(text.plainText), endsWith('52,000 trips'));
  });

  group('chart/not-color:', () {
    testWidgets('a line has markers with different shapes', (tester) async {
      await tester.pumpChart(trips(series: letters(5), count: 3), around: _desktop);
      final color = tester.monoAt(plotFinder).color;
      // A circle, a square, a triangle, a diamond, and a cross.
      final marks = <Color, String>{};
      expect(
        plotFinder,
        paints..everything((method, arguments) {
          final paint = arguments.lastOrNull;
          if (method != #drawPath || paint is! Paint || paint.style != PaintingStyle.fill) return true;
          final path = arguments.first as Path;
          final center = path.getBounds().center;
          marks.putIfAbsent(
            Color(paint.color.toARGB32()),
            () => [
              for (var x = -5.25; x <= 5.25; x += 0.75)
                for (var y = -5.25; y <= 5.25; y += 0.75) path.contains(center + Offset(x, y)) ? '1' : '0',
            ].join(),
          );
          return true;
        }),
      );
      expect(marks.keys, containsAll([color.chartC1, color.chartC2, color.chartC3, color.chartC4, color.chartC5]));
      expect(marks.values.toSet().length, 5);
    });

    testWidgets('with more than eight categories, only some points have a marker', (tester) async {
      await tester.pumpChart(
        trips(
          count: 10,
          projectedFrom: 7,
          series: const [
            MonoChartSeries(label: 'Bus', values: [1, null, 3, null, 5, 6, 7, 8, 9, 10]),
          ],
          initialSelected: const MonoChartPoint(series: 'Bus', index: 5),
        ),
        around: _desktop,
      );
      List<int> shown() => [
        for (var i = 0; i < 10; i++)
          if (tester.plot.model.valueAt((series: 0, index: i)) != null &&
              tester.marks.showsMarker((series: 0, index: i)))
            i,
      ];
      expect(shown(), [0, 2, 5, 6, 9]);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.pointAt(0, 7));
      await tester.pump();
      expect(shown(), [0, 2, 5, 6, 7, 9]);
    });
  });

  testWidgets('chart/series-limit: five colors, then Other', (tester) async {
    await tester.pumpChart(
      trips(
        count: 3,
        series: [
          ...letters(6),
          const MonoChartSeries(label: 'Other', values: [1, 1, 1]),
        ],
      ),
      around: _desktop,
    );
    final model = tester.plot.model;
    expect(model.series.map((s) => s.label), ['A', 'B', 'C', 'D', 'E', 'Other']);
    expect(model.series.map((s) => s.slot), [0, 1, 2, 3, 4, 5]);
    expect(model.series.last.values, [61, 62, 63]);
    await tester.tapAt(tester.pointAt(5, 1));
    await tester.pump();
    expect(tester.marks.state.selected, (series: 5, index: 1));
    await tester.pumpChart(
      trips(
        count: 3,
        series: letters(7),
        otherValue: (values) => values.fold(0.0, (a, b) => a + b) / values.length,
        initialView: MonoChartView.table,
        key: const ValueKey('table'),
      ),
      around: _desktop,
    );
    // The table also shows each series of Other.
    expect(tester.heard.join(' '), allOf(contains('F (Other)'), contains('G (Other)')));
    expect(tester.heard, contains('Other, January 2026, 65'));
  });

  group('chart/stacked:', () {
    testWidgets('the parts, the space of 2 px, and the corners', (tester) async {
      await tester.pumpChart(
        stacks(
          count: 1,
          series: const [
            MonoChartSeries(label: 'Photos', values: [50]),
            MonoChartSeries(label: 'Videos', values: [0.001]),
            MonoChartSeries(label: 'Music', values: [50]),
          ],
        ),
        around: _desktop,
      );
      final layout = tester.plot;
      final color = layout.look.mono.color;
      final boxes = <RRect>[];
      expect(
        plotFinder,
        paints..something((method, arguments) {
          if (method == #drawRRect && _hasColor(arguments.last, color.chartC1)) boxes.add(arguments.first as RRect);
          return boxes.isNotEmpty;
        }),
      );
      final base = layout.model.positions.base / 100 * layout.plot.height;
      expect(boxes.single.bottom, closeTo(base, 0.01));
      expect(boxes.single.tlRadius, Radius.zero);
      expect(layout.targetOf((series: 1, index: 0)).height, lessThan(1));
      expect(layout.barWidth, 36);
      expect(tester.heard.any((text) => text.startsWith('Videos, ')), isTrue);
    });

    testWidgets('2 px between two parts, 1 px for a very small part, and round corners only at the end', (
      tester,
    ) async {
      /// The boxes of the parts, from the baseline.
      Future<List<RRect>> partsOf(List<double> values) async {
        await tester.pumpChart(
          stacks(
            count: 1,
            series: [
              for (final (index, value) in values.indexed) MonoChartSeries(label: 'Part $index', values: [value]),
            ],
          ),
          around: _desktop,
        );
        final color = tester.plot.look.mono.color;
        final boxes = <Color, RRect>{};
        expect(
          plotFinder,
          paints..everything((method, arguments) {
            for (final part in [color.chartC1, color.chartC2, color.chartC3]) {
              if (method != #drawRRect || !_hasColor(arguments.last, part)) continue;
              final paint = arguments.last as Paint;
              // The outline of a part with a pattern has its line in the center.
              final outline = paint.style == PaintingStyle.stroke ? paint.strokeWidth / 2 : 0.0;
              boxes[part] = (arguments.first as RRect).inflate(outline);
            }
            return true;
          }),
        );
        return boxes.values.toList();
      }

      final [first, second, last] = await partsOf([50, 30, 50]);
      expect(first.top - second.bottom, closeTo(2, 0.01));
      expect(second.top - last.bottom, closeTo(2, 0.01));
      expect([first.tlRadiusX, second.tlRadiusX, second.trRadiusX], everyElement(lessThan(1)));
      expect([last.tlRadiusX, last.trRadiusX], everyElement(greaterThan(1)));
      expect([first.blRadiusX, second.blRadiusX, last.blRadiusX], everyElement(lessThan(1)));
      final [_, small, _] = await partsOf([50, 0.001, 50]);
      expect(small.height, closeTo(1, 0.01));
    });

    testWidgets('chart/stacked-total: the value label tells the total', (tester) async {
      await tester.pumpChart(stacks(series: refunds), around: _desktop);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.pointAt(2, 1));
      await tester.pump();
      expect(tester.valueLabel, [
        'Refunds \u00b7 February 2026',
        '\u2212450 GB \u00b7 \u2212250 from January 2026',
        'Total 1,050 GB',
      ]);
      // chart/stacked-negative: a part below zero is below the baseline.
      final layout = tester.plot;
      final base = layout.model.positions.base / 100 * layout.plot.height;
      expect(layout.targetOf((series: 2, index: 1)).top, closeTo(base, 0.01));
      expect(layout.targetOf((series: 0, index: 1)).bottom, closeTo(base, 0.01));
      expect(layout.model.totals![4], isNull);
      expect(tester.heard.where((text) => text.contains('May')), isEmpty);
    });
  });

  group('chart/missing:', () {
    testWidgets('a gap in the line, and no point', (tester) async {
      await tester.pumpChart(
        trips(
          count: 4,
          series: const [
            MonoChartSeries(label: 'Bus', values: [1, double.nan, null, 4]),
          ],
        ),
        around: _desktop,
      );
      expect(tester.heard.where((text) => text.startsWith('Bus, ')), [
        'Bus, January 2026, 1 trips',
        'Bus, April 2026, 4 trips',
      ]);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.placeOf(Offset(tester.plot.xOf(1), 100)));
      await tester.pump();
      expect(tester.activePoint, '0:0');
    });
  });

  group('chart/minus:', () {
    testWidgets('in the value label, the sign is on the line of its amount', (tester) async {
      for (var width = 120.0; width < 330; width += 6) {
        await tester.pumpMono(
          SingleChildScrollView(
            child: SizedBox(
              width: width,
              child: const MonoChart(
                title: 'Refunds',
                categoryLabel: 'Month',
                categories: MonoChartCategories.names(['January', 'February', 'March']),
                series: [
                  MonoChartSeries(label: 'Refunds', values: [-1000, -200000, -300000]),
                ],
                format: MonoChartFormat.money('USD'),
                summary: 'The refunds of each month.',
              ),
            ),
          ),
          around: const Around(textSize: 1.3),
        );
        await tester.tapAt(tester.getCenter(plotFinder));
        await tester.pumpAndSettle();
        expect(tester.valueLabel.join(), contains('\u2212'), reason: '$width px');
        expect(lostSigns(tester), isEmpty, reason: '$width px');
      }
    });

    testWidgets('the axis and the value label have the true minus sign', (tester) async {
      await tester.pumpChart(stacks(series: refunds), around: _desktop);
      final ticks = tester.plot.ticks.map((tick) => tick.text.plainText);
      expect(ticks, contains(startsWith('\u2212')));
      expect(ticks.where((text) => text.contains('-')), isEmpty);
      expect(tester.heard, contains('Refunds, January 2026, \u2212200 GB'));
      expect(tester.heard.where((text) => text.contains('-')), isEmpty);
    });
  });

  testWidgets('chart/value-axis: a value of zero has no bar', (tester) async {
    await tester.pumpChart(
      trips(
        variant: MonoChartVariant.bar,
        count: 1,
        series: const [
          MonoChartSeries(label: 'Bus', values: [0]),
        ],
      ),
      around: _desktop,
    );
    expect(plotFinder, isNot(paints..rrect()));
    await tester.tab(times: 3);
    expect(tester.focusedPoint, '0:0');
    expect(plotFinder, paints..rrect(color: tester.monoAt(plotFinder).color.ring));
    // A line can start at a different value.
    await tester.pumpChart(
      trips(count: 3, series: letters(1), axisStart: MonoChartAxisStart.data, key: const ValueKey('line')),
      around: _desktop,
    );
    expect(tester.plot.model.scale.min, 10);
    expect(tester.plot.ticks.first.text.plainText, '10');
  });

  testWidgets('chart/locale: the locale gives the digits and the dates', (tester) async {
    await tester.pumpChart(trips(), around: _desktop.copyWith(locale: const Locale('de')));
    expect(tester.plot.ticks.last.text.plainText, '60.000');
    expect(tester.heard, contains(startsWith('Bus, Januar 2026, 32.000')));
    await tester.pumpChart(
      const MonoChart(
        title: 'Trips',
        locale: Locale('fr'),
        categories: MonoChartCategories.names(['Nord']),
        categoryLabel: 'Region',
        series: [
          MonoChartSeries(label: 'Bus', values: [32000.5]),
        ],
      ),
      around: _desktop,
    );
    expect(tester.heard.join(' '), contains(RegExp('32[\u202f\u00a0]000,5')));
  });

  testWidgets('chart/direction: each part of the plot has its mirror place', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(const SizedBox());
      await tester.pumpChart(
        trips(goal: const MonoChartGoal(label: 'Goal', value: 50000)),
        around: _desktop.copyWith(direction: direction),
      );
      final plot = tester.getRect(find.byType(ChartPlot));
      final goal = tester.getRect(
        find.byWidgetPredicate((w) => w is Semantics && plain(w.properties.label ?? '') == 'Goal 50,000 trips'),
      );
      final isRtl = direction == TextDirection.rtl;
      expect(isRtl ? plot.right - goal.right : goal.left - plot.left, closeTo(tester.plot.plot.left, 0.5));
      final point = tester.getCenter(find.bySemanticsLabel(RegExp('^.{0,2}Bus.{0,2}, .{0,2}January')));
      expect(point, offsetMoreOrLessEquals(tester.pointAt(0, 0), epsilon: 0.5));
      expect(point.dx, isRtl ? greaterThan(1000) : lessThan(200));
    }
  });

  sizeTests('chart', {
    for (final MapEntry(key: name, value: chart) in _full.entries) name: (_) => SingleChildScrollView(child: chart),
    'both': (_) => SingleChildScrollView(child: trips(initialView: MonoChartView.both)),
    'table': (_) => SingleChildScrollView(child: trips(initialView: MonoChartView.table)),
    'loading': (_) => SingleChildScrollView(child: trips(state: MonoChartState.loading)),
    'error': (_) => SingleChildScrollView(
      child: trips(state: MonoChartState.error, onRetry: () {}),
    ),
  });
  targetTests('chart', {
    'line': (_) => SingleChildScrollView(child: trips(count: 4)),
    'error': (_) => SingleChildScrollView(
      child: trips(state: MonoChartState.error, onRetry: () {}),
    ),
  });
  contrastTests('chart', {
    'table': (_) => SingleChildScrollView(child: trips(initialView: MonoChartView.table)),
    'error': (_) => SingleChildScrollView(
      child: trips(state: MonoChartState.error, onRetry: () {}),
    ),
    'empty': (_) => SingleChildScrollView(child: trips(series: const [])),
  });

  testWidgets('chart/value-label: Escape is for the label, and not for the page', (tester) async {
    var escapes = 0;
    await tester.pumpChart(
      Focus(
        canRequestFocus: false,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) escapes += 1;
          return KeyEventResult.ignored;
        },
        child: trips(),
      ),
      around: _desktop,
    );
    await tester.tab(times: 3);
    expect(labelFinder, findsOneWidget);
    await tester.type(LogicalKeyboardKey.escape);
    expect(labelFinder, findsNothing);
    expect(escapes, 0);
    await tester.type(LogicalKeyboardKey.escape);
    expect(escapes, 1);
  });
}

bool _hasColor(Object? paint, Color color) => paint is Paint && paint.color.toARGB32() == color.toARGB32();
