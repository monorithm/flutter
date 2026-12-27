import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/chart/chart_painter.dart';
import 'package:monorithm_ui/src/components/chart/chart_plot.dart';

import '../../common/lost_signs.dart';
import '../../common/mono_tester.dart';
import 'chart_samples.dart';

// n/a chart/forced-colors: Flutter has no forced colors mode of the system.
// n/a chart/print: Flutter has no print style.
// n/a chart/car: the car shows templates of the system, not Flutter widgets.

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
final _select = moment(MonoMoment.select, 'chart');

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  testWidgets('chart/minus: in the summary, the sign is on the line of its amount', (tester) async {
    for (var width = 240.0; width < 390; width += 5) {
      await tester.pumpMono(
        SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: const MonoChart(
              title: 'Profit',
              categoryLabel: 'Month',
              categories: MonoChartCategories.names(['January', 'February', 'March']),
              series: [
                MonoChartSeries(label: 'Profit', values: [-300, 200, -20]),
              ],
              format: MonoChartFormat.money('USD'),
            ),
          ),
        ),
        settle: false,
      );
      expect(find.textContaining('lowest'), findsWidgets);
      expect(lostSigns(tester), isEmpty, reason: '$width px');
    }
  });

  group('for a screen reader', () {
    testWidgets('chart/role: the chart is a group with its title and its summary', variant: _computer, (tester) async {
      await tester.pumpChart(
        trips(
          goal: const MonoChartGoal(label: 'Goal', value: 50000),
          summary: 'The bus has the most trips.',
        ),
      );
      final heard = tester.heard;
      final group = heard.indexOf('Trips by month | The bus has the most trips.');
      expect(group, isNonNegative);
      // The legend or the names, the goal, and the points: not the axes and the grid.
      expect(heard.sublist(group + 1).take(3), [
        'Goal 50,000 trips',
        'Bus, January 2026, 32,000 trips',
        'Train, January 2026, 21,000 trips',
      ]);
      expect(heard, isNot(contains('60,000')));
      expect(heard, isNot(contains('Jan')));
      expect(heard.where((text) => text.endsWith('trips')).length, 21);
    });

    testWidgets('chart/role: on a phone, a screen reader reads the title and the summary one time', (tester) async {
      await tester.pumpChart(trips(summary: 'The bus has the most trips.'));
      final heard = tester.heard;
      expect(heard.where((text) => text.contains('Trips by month')), ['Trips by month']);
      expect(heard.where((text) => text.contains('The bus has the most trips.')), hasLength(1));
      expect(heard, contains('Bus, January 2026, 32,000 trips'));
    });

    testWidgets('chart/point-name: the series, the category, the value, the unit, and projected', (tester) async {
      await tester.pumpChart(trips(projectedFrom: 9));
      expect(tester.heard, contains('Bus, September 2026, 48,000 trips'));
      expect(tester.heard, contains('Bus, October 2026, 56,000 trips, Projected'));
      final nodes = find.semantics.byLabel(RegExp('Bus.{0,2}, .{0,2}September')).evaluate();
      expect(nodes.single.getSemanticsData().flagsCollection.isButton, isTrue);
    });

    testWidgets('chart/focus: a point that a screen reader reads scrolls into view', (tester) async {
      await tester.pumpChart(_regions, around: const Around(size: Windows.narrow, textSize: 2));
      expect(tester.plot.scrolls, isTrue);
      final scroll = tester.texts.scroll;
      final plot = tester.getRect(find.byType(ChartPlot));
      SemanticsNode node(String region) => tester.pointNode('Trips, $region, ');
      expect(node('Alder valley').getSemanticsData().flagsCollection.isHidden, isFalse);
      expect(node('Willow coast').getSemanticsData().flagsCollection.isHidden, isTrue);
      await tester.act(node('Willow coast'), SemanticsAction.showOnScreen);
      expect(tester.pointAt(0, 11).dx, inInclusiveRange(plot.left, plot.right));
      expect(node('Willow coast').getSemanticsData().flagsCollection.isHidden, isFalse);
      expect(node('Alder valley').getSemanticsData().flagsCollection.isHidden, isTrue);
      // A press on a point that is out of view also shows it.
      await tester.act(node('Alder valley'), SemanticsAction.tap);
      expect(scroll.offset, 0);
      expect(tester.marks.state.selected, (series: 0, index: 0));
    });

    testWidgets('chart/focus: a point below the edge of the window scrolls the page', (tester) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: page,
          child: Column(children: [const SizedBox(height: 700), trips(), const SizedBox(height: 700)]),
        ),
        alignment: null,
      );
      final node = tester.pointNode('Train, January 2026, ');
      expect(node.getSemanticsData().flagsCollection.isHidden, isTrue);
      await tester.act(node, SemanticsAction.showOnScreen);
      expect(page.offset, greaterThan(0));
      expect(tester.getRect(plotFinder).bottom, greaterThan(tester.pointAt(1, 0).dy));
      expect(tester.pointAt(1, 0).dy, lessThan(Windows.phone.height));
    });

    testWidgets('chart/role: with more than 60 points, each series is one adjustable element', (tester) async {
      final selected = <MonoChartPoint?>[];
      await tester.pumpChart(trips(categories: MonoChartCategories.dates(days(30)), series: letters(2, length: 30)));
      expect(tester.heard.where((text) => text.startsWith(RegExp('[AB], '))).length, 60);
      final moments = await tester.pumpChart(
        trips(
          variant: MonoChartVariant.bar,
          categories: MonoChartCategories.dates(days(90)),
          series: letters(3, length: 90),
          projectedFrom: 88,
          onSelectedChanged: selected.add,
        ),
      );
      SemanticsData series(String name) =>
          find.semantics.byLabel(RegExp('^$name\$')).evaluate().single.getSemanticsData();
      expect(find.semantics.byLabel(RegExp('^[ABC],')).evaluate(), isEmpty);
      // chart/point-name: the name is the series, and the value tells the point.
      expect(plain(series('A').value), 'September 1, 2026, 10 trips');
      expect(plain(series('C').value), 'September 1, 2026, 30 trips');
      expect(plain(series('A').increasedValue), 'September 2, 2026, 11 trips');
      expect(series('A').hasAction(SemanticsAction.decrease), isFalse);
      Future<void> act(String name, SemanticsAction action) =>
          tester.act(find.semantics.byLabel(RegExp('^$name\$')).evaluate().single, action);
      await act('A', SemanticsAction.increase);
      expect(tester.activePoint, '0:1');
      expect(tester.valueLabel.first, 'A \u00b7 September 2, 2026');
      expect(moments, [_select]);
      // The other series is at the same category.
      expect(plain(series('B').value), 'September 2, 2026, 21 trips');
      await act('B', SemanticsAction.decrease);
      expect(tester.activePoint, '1:0');
      await act('B', SemanticsAction.tap);
      expect(selected, [const MonoChartPoint(series: 'B', index: 0)]);
      expect(series('B').flagsCollection.isSelected, Tristate.isTrue);
      // The plot scrolls to the point.
      for (var i = 0; i < 89; i++) {
        await act('B', SemanticsAction.increase);
      }
      expect(plain(series('B').value), 'November 29, 2026, 109 trips, Projected');
      expect(series('B').hasAction(SemanticsAction.increase), isFalse);
      expect(tester.texts.scroll.offset, greaterThan(0));
      expect(tester.valueLabel, isNotEmpty);
    });

    testWidgets('two charts in one row: a screen reader reads one chart after the other', variant: _computer, (
      tester,
    ) async {
      Widget chart(String name) => Expanded(
        child: trips(title: 'Chart $name', summary: 'Summary $name', count: 1, series: const [bus]),
      );
      await tester.pumpChart(Row(spacing: 16, children: [chart('A'), chart('B')]), around: _desktop);
      List<String> read(String name) => [
        'Chart $name',
        'Summary $name',
        'View',
        'Chart',
        'Table',
        'Chart $name | Summary $name',
        'Bus, January 1, 2026, 32,000 trips',
      ];
      expect(tester.heard, [...read('A'), ...read('B')]);
    });

    testWidgets('chart/both: the plot and the table have one title', (tester) async {
      await tester.pumpChart(trips(initialView: MonoChartView.both), around: _desktop);
      expect(find.text('Table'), findsNothing);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('Trips by month', findRichText: true), findsOneWidget);
    });

    testWidgets('chart/both: the table is next to the plot, and below it in a small width or with a larger text', (
      tester,
    ) async {
      for (final (width, textSize, isNext) in [(1000.0, 1.0, true), (560.0, 1.0, false), (1000.0, 2.0, false)]) {
        await tester.pumpMono(const SizedBox());
        await tester.pumpChart(
          trips(initialView: MonoChartView.both),
          around: _desktop.copyWith(textSize: textSize),
          width: width,
        );
        final plot = tester.getRect(plotFinder).deflate(tester.plot.margin);
        final table = tester.getRect(find.byType(Table));
        expect(table.left >= plot.right, isNext, reason: 'next to the plot: $width px, $textSize');
        expect(table.top >= plot.bottom, !isNext, reason: 'below the plot: $width px, $textSize');
      }
    });
  });

  group('chart/summary:', () {
    Future<String> summaryOf(WidgetTester tester, MonoChart chart) async {
      await tester.pumpChart(chart);
      final text = tester.heard.firstWhere((text) => text.startsWith('Trips by month | '));
      return text.split(' | ').last;
    }

    testWidgets('dates tell the trend, the highest value, and the lowest value', variant: _computer, (tester) async {
      expect(
        await summaryOf(tester, trips()),
        'Bus increased from 32,000 trips (January 2026) to 56,000 trips (October 2026). '
        'The highest value is 56,000 trips: Bus, October 2026. '
        'The lowest value is 20,000 trips: Train, February 2026.',
      );
    });

    testWidgets('names have no trend, and the goal has a sentence', variant: _computer, (tester) async {
      expect(
        await summaryOf(
          tester,
          trips(
            variant: MonoChartVariant.bar,
            categories: const MonoChartCategories.names(['North', 'South', 'East']),
            series: const [
              MonoChartSeries(label: 'Trips', values: [3, 9, 5]),
            ],
            goal: const MonoChartGoal(label: 'Goal', value: 8),
          ),
        ),
        'The highest value is 9 trips: South. The lowest value is 3 trips: North. Goal: 8 trips.',
      );
    });

    testWidgets('a name from right to left does not move the texts next to it', (tester) async {
      const name = '\u05d9\u05e2\u05d3';
      await tester.pumpChart(
        trips(
          series: const [
            MonoChartSeries(label: name, values: [10000, 14000, 13000, 19000, 21000, 26000, 30000]),
            MonoChartSeries(label: 'Train', values: [9000, 8000, 7000, 6000, 5000, 4000, 3000]),
          ],
          count: 7,
          goal: const MonoChartGoal(label: name, value: 24000),
        ),
        around: _desktop,
      );
      final parts = tester.partsOf('highest value', ['highest', '30,000 trips', name, 'July', name, '24,000 trips']);
      for (var i = 1; i < parts.length; i++) {
        final isNext = parts[i].left >= parts[i - 1].right || parts[i].top >= parts[i - 1].bottom;
        expect(isNext, isTrue, reason: '$i: ${parts[i - 1]} ${parts[i]}');
      }
      // A screen reader gets the text without the marks for the direction.
      final marks = RegExp('[\u2066-\u2069]');
      expect(tester.spoken().where((text) => text.contains('highest value') && text.contains(marks)), isEmpty);
    });

    testWidgets('chart/stacked-total: stacked bars tell the totals', variant: _computer, (tester) async {
      expect(
        await summaryOf(tester, stacks()),
        'The total increased from 36 GB (January 2026) to 82 GB (June 2026). '
        'The highest total is 82 GB: June 2026. The lowest total is 36 GB: January 2026.',
      );
      expect(tester.heard.last, 'Music, June 2026, 10 GB');
    });
  });

  group('the keyboard', () {
    testWidgets('chart/keyboard: one Tab stop, and the arrow keys move the focus', (tester) async {
      final moments = await tester.pumpChart(trips(), around: _desktop);
      await tester.tab(times: 3);
      expect(tester.focusedPoint, '0:0');
      expect(moments, isEmpty);
      Future<void> go(LogicalKeyboardKey key, String to) async {
        await tester.type(key);
        expect(tester.focusedPoint, to, reason: key.keyLabel);
      }

      await go(LogicalKeyboardKey.arrowRight, '0:1');
      await go(LogicalKeyboardKey.arrowDown, '1:1');
      await go(LogicalKeyboardKey.end, '1:9');
      expect(moments, [_select, _select, _select]);
      // At an end, the focus stays, and there is no moment.
      await go(LogicalKeyboardKey.arrowRight, '1:9');
      await go(LogicalKeyboardKey.arrowDown, '1:9');
      expect(moments.length, 3);
      await go(LogicalKeyboardKey.arrowUp, '0:9');
      await go(LogicalKeyboardKey.home, '0:0');
      await go(LogicalKeyboardKey.arrowLeft, '0:0');
      // One more Tab leaves the chart, and the way back gives the last point.
      await go(LogicalKeyboardKey.arrowRight, '0:1');
      await tester.tab();
      expect(tester.focusedPoint, isNull);
      await tester.tab(back: true);
      expect(tester.focusedPoint, '0:1');
    });

    testWidgets('chart/keyboard: Enter and Space select', (tester) async {
      final selected = <MonoChartPoint?>[];
      final moments = await tester.pumpChart(trips(onSelectedChanged: selected.add), around: _desktop);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.enter);
      expect(tester.marks.state.selected, (series: 0, index: 0));
      await tester.type(LogicalKeyboardKey.arrowRight);
      await tester.type(LogicalKeyboardKey.space);
      await tester.type(LogicalKeyboardKey.space);
      expect(selected, [
        const MonoChartPoint(series: 'Bus', index: 0),
        const MonoChartPoint(series: 'Bus', index: 1),
        null,
      ]);
      expect(moments, List.filled(4, _select));
    });

    testWidgets('chart/keyboard: a directional pad and a game controller also select', (tester) async {
      final selected = <MonoChartPoint?>[];
      await tester.pumpChart(trips(onSelectedChanged: selected.add), around: _desktop);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.select);
      await tester.type(LogicalKeyboardKey.arrowRight);
      await tester.type(LogicalKeyboardKey.gameButtonA);
      expect(selected, [const MonoChartPoint(series: 'Bus', index: 0), const MonoChartPoint(series: 'Bus', index: 1)]);
    });

    testWidgets('chart/keyboard: a gap has no point', (tester) async {
      await tester.pumpChart(
        trips(
          count: 4,
          series: const [
            MonoChartSeries(label: 'Bus', values: [null, 2, null, 4]),
          ],
        ),
        around: _desktop,
      );
      await tester.tab(times: 3);
      expect(tester.focusedPoint, '0:1');
      await tester.type(LogicalKeyboardKey.arrowRight);
      expect(tester.focusedPoint, '0:3');
      await tester.type(LogicalKeyboardKey.home);
      expect(tester.focusedPoint, '0:1');
    });

    testWidgets('chart/keyboard: in stacked bars, up is the part above', (tester) async {
      await tester.pumpChart(stacks(series: refunds), around: _desktop);
      await tester.tab(times: 3);
      expect(tester.focusedPoint, '0:0');
      await tester.type(LogicalKeyboardKey.arrowUp);
      expect(tester.focusedPoint, '1:0');
      await tester.type(LogicalKeyboardKey.arrowDown);
      await tester.type(LogicalKeyboardKey.arrowDown);
      // The refunds are below the baseline.
      expect(tester.focusedPoint, '2:0');
    });

    testWidgets('chart/direction: in a right-to-left layout, the time goes from right to left', (tester) async {
      await tester.pumpChart(trips(), around: _desktop.copyWith(direction: TextDirection.rtl));
      expect(tester.pointAt(0, 0).dx, greaterThan(tester.pointAt(0, 9).dx));
      expect(tester.plot.look.isRtl, isTrue);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.arrowLeft);
      expect(tester.focusedPoint, '0:1');
      await tester.type(LogicalKeyboardKey.arrowRight);
      expect(tester.focusedPoint, '0:0');
      // The value axis is at the right side, thus the first point is near to it.
      final right = tester.getRect(find.byType(ChartPlot)).right;
      expect(right - tester.pointAt(0, 0).dx, lessThan(90));
    });

    testWidgets('chart/focus: the ring and the larger marker', (tester) async {
      await tester.pumpChart(trips(), around: _desktop);
      await tester.tab(times: 3);
      await tester.pumpAndSettle();
      const at = (series: 0, index: 0);
      expect(tester.marks.state.ring, at);
      expect(tester.marks.markerSizeOf(at), 14);
      expect(tester.marks.markerSizeOf((series: 1, index: 0)), 10);
      await tester.type(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.marks.markerSizeOf((series: 0, index: 1)), inExclusiveRange(10, 14.5));
      await tester.pumpAndSettle();
      expect(tester.marks.markerSizeOf(at), 10);
      final mono = tester.monoAt(plotFinder);
      expect(plotFinder, paints..rrect(color: mono.color.ring, strokeWidth: 2, style: PaintingStyle.stroke));
    });

    testWidgets('chart/focus: the point with the focus stays in view after a change of the width', (tester) async {
      Widget chart(double width) => Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: _bars(60)),
      );
      await tester.pumpMono(chart(1200), around: _desktop, alignment: null);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.end);
      await tester.pumpMono(chart(300), around: _desktop, alignment: null);
      expect(tester.plot.scrolls, isTrue);
      final plot = tester.getRect(find.byType(ChartPlot));
      expect(tester.pointAt(2, 59).dx, inInclusiveRange(plot.left, plot.right));
      expect(tester.focusedPoint, '0:59');
    });

    testWidgets('chart/focus: in a low window, the page scrolls to the point with the focus', (tester) async {
      await tester.pumpChart(
        Column(children: [const SizedBox(height: 300), trips(), const SizedBox(height: 600)]),
        around: const Around(size: Size(844, 260), density: MonoDensity.pointer),
      );
      await tester.tab(times: 3);
      for (final key in [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.end, LogicalKeyboardKey.arrowUp]) {
        await tester.type(key);
        final at = tester.marks.state.focused!;
        expect(tester.pointAt(at.series, at.index).dy, inInclusiveRange(5, 255), reason: '$at');
      }
    });
  });

  group('chart/focus-stays:', () {
    testWidgets('a load, an error, and the data', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      final moments = <MonoMomentEvent>[];
      Future<void> show(MonoChartState state, {VoidCallback? onRetry}) => tester.pumpChart(
        trips(state: state, onRetry: onRetry, focusNode: node),
        around: _desktop,
        moments: moments,
      );
      await show(MonoChartState.ready);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.arrowRight);
      moments.clear();
      await show(MonoChartState.loading);
      expect(node.hasPrimaryFocus, isTrue);
      await show(MonoChartState.error, onRetry: () {});
      expect(node.hasPrimaryFocus, isTrue);
      expect(moments, [moment(MonoMoment.error, 'chart')]);
      // The button of the message goes away with the focus.
      await tester.tab();
      expect(node.hasPrimaryFocus, isFalse);
      await show(MonoChartState.loading);
      expect(node.hasPrimaryFocus, isTrue);
      await show(MonoChartState.ready);
      expect(node.hasPrimaryFocus, isTrue);
      expect(tester.focusedPoint, '0:1');
      expect(moments.length, 1);
      await tester.type(LogicalKeyboardKey.arrowRight);
      expect(tester.focusedPoint, '0:2');
    });

    testWidgets('a point that loses its value gives the focus to the nearest point', (tester) async {
      Widget chart(List<double?> values) => trips(
        count: 4,
        series: [MonoChartSeries(label: 'Bus', values: values)],
      );
      final moments = await tester.pumpChart(chart([1, 2, 3, 4]), around: _desktop);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.end);
      moments.clear();
      await tester.pumpChart(chart([1, 2, 3, null]), around: _desktop, moments: moments);
      expect(tester.focusedPoint, '0:2');
      expect(tester.activePoint, '0:2');
      expect(moments, isEmpty);
    });
  });

  testWidgets('chart/focus-stays: a new focus node of the app gets the focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    for (final view in [MonoChartView.chart, MonoChartView.table]) {
      // The table is wide, thus it is a Tab stop.
      Widget chart([FocusNode? node]) =>
          trips(key: ValueKey(view), series: letters(8, length: 10), initialView: view, focusNode: node);
      await tester.pumpChart(chart());
      await tester.tab(times: 3);
      final first = FocusManager.instance.primaryFocus!;
      expect(first.debugLabel, 'chart');
      await tester.pumpChart(chart(node));
      expect(node.hasPrimaryFocus, isTrue, reason: '$view');
      if (view == MonoChartView.chart) {
        await tester.type(LogicalKeyboardKey.arrowRight);
        expect(tester.focusedPoint, '0:1');
        expect(tester.activePoint, '0:1');
        expect(tester.marks.state.ring, (series: 0, index: 1));
      }
      // The app takes its node away.
      await tester.pumpChart(chart());
      expect(FocusManager.instance.primaryFocus, first, reason: '$view');
    }
  });

  testWidgets('chart: a change in a list of the app shows in the next build', (tester) async {
    final names = ['January', 'February', 'March'];
    final dates = months(3);
    final values = <double?>[1, 2, 3];
    final series = [MonoChartSeries(label: 'Sales', values: values)];
    late StateSetter change;
    MonoChartCategories categories = MonoChartCategories.names(names);
    await tester.pumpChart(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return MonoChart(
            title: 'Sales',
            categoryLabel: 'Month',
            categories: categories,
            series: series,
            initialView: MonoChartView.table,
          );
        },
      ),
    );
    Future<void> expectAfter(VoidCallback work, String text) async {
      expect(find.textContaining(text, findRichText: true), findsNothing);
      change(work);
      await tester.pumpAndSettle();
      expect(find.textContaining(text, findRichText: true), findsWidgets);
    }

    await expectAfter(() => values[1] = 500, '500');
    await expectAfter(() => series[0] = const MonoChartSeries(label: 'Sales', values: [700, 2, 3]), '700');
    await expectAfter(() => series.add(const MonoChartSeries(label: 'Costs', values: [4, 5, 6])), 'Costs');
    await expectAfter(() => names[2] = 'May', 'May');
    change(() => categories = MonoChartCategories.dates(dates));
    await tester.pumpAndSettle();
    await expectAfter(() => dates[2] = DateTime(2026, 8), 'Aug');
  });

  testWidgets('chart: a build with the same data does not calculate the chart again and draws nothing', (tester) async {
    late StateSetter build;
    await tester.pumpChart(
      StatefulBuilder(
        builder: (context, setState) {
          build = setState;
          // The lists are new in each build, as in most apps.
          return MonoChart(
            title: 'Sales',
            categoryLabel: 'Month',
            categories: MonoChartCategories.dates(months(4)),
            series: [
              MonoChartSeries(label: 'Sales', values: List.of([1, null, double.nan, 3])),
            ],
          );
        },
      ),
    );
    final model = tester.widget<ChartPlot>(find.byType(ChartPlot)).model;
    final painted = await tester.paintsAfter(() => build(() {}));
    expect(tester.widget<ChartPlot>(find.byType(ChartPlot)).model, same(model));
    expect([
      for (final box in painted)
        if (box case RenderCustomPaint(painter: AxisPainter() || MarksPainter() || TextsPainter())) box,
    ], isEmpty);
  });

  testWidgets('chart: a scroll of the page does not draw the plot again, and a hover draws only its own plot', (
    tester,
  ) async {
    await tester.pumpChart(Column(children: [trips(), trips()]), around: _desktop);
    List<RenderCustomPaint> marksIn(List<RenderObject> painted) => [
      for (final box in painted)
        if (box case RenderCustomPaint(painter: AxisPainter() || MarksPainter() || TextsPainter())) box,
    ];
    final page = tester.state<ScrollableState>(
      find.ancestor(of: find.byType(MonoChart).first, matching: find.byType(Scrollable)).first,
    );
    expect(marksIn(await tester.paintsAfter(() => page.position.jumpTo(10))), isEmpty);

    final mouse = await tester.hover(plotFinder.first);
    await mouse.moveTo(tester.getCenter(plotFinder.first));
    final painted = marksIn(await tester.paintsAfter(() {}));
    expect(painted, hasLength(3));
    final first = tester.getRect(find.byType(MonoChart).first);
    for (final box in painted) {
      expect(first.contains(box.localToGlobal(box.size.center(Offset.zero))), isTrue);
    }
  });

  group('the pointer', () {
    testWidgets('chart/value-label: hover shows the series, the category, the value, and the change', (tester) async {
      final moments = await tester.pumpChart(trips(), around: _desktop);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.pointAt(0, 1));
      await tester.pump();
      expect(tester.valueLabel, ['Bus \u00b7 February 2026', '34,000 trips \u00b7 +2,000 from January 2026']);
      await mouse.moveTo(tester.pointAt(1, 1));
      await tester.pump();
      expect(tester.valueLabel, ['Train \u00b7 February 2026', '20,000 trips \u00b7 \u22121,000 from January 2026']);
      // The first point has no previous value.
      await mouse.moveTo(tester.pointAt(0, 0));
      await tester.pump();
      expect(tester.valueLabel.last, '32,000 trips');
      expect(moments, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(labelFinder, findsNothing);
      await mouse.moveTo(tester.pointAt(0, 3));
      await tester.pump();
      expect(labelFinder, findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(labelFinder, findsNothing);
    });

    testWidgets('chart/value-label: a tap shows it and selects, a press outside hides it', (tester) async {
      final selected = <MonoChartPoint?>[];
      final moments = await tester.pumpChart(trips(onSelectedChanged: selected.add));
      await tester.tapAt(tester.pointAt(0, 4));
      await tester.pumpAndSettle();
      expect(tester.valueLabel.first, 'Bus \u00b7 May 2026');
      expect(selected, [const MonoChartPoint(series: 'Bus', index: 4)]);
      expect(moments, [_select]);
      expect(tester.focusedPoint, isNull);
      await tester.tapAt(const Offset(4, 4));
      await tester.pump();
      expect(labelFinder, findsNothing);
      expect(tester.marks.state.selected, (series: 0, index: 4));
    });

    testWidgets('chart/value-label: Escape closes the dialog that a press on a point opened', (tester) async {
      // The chart can be in a navigator in the page. The dialog is above the full app.
      for (final isNested in [false, true]) {
        final page = Builder(
          builder: (context) => trips(
            onSelectedChanged: (_) => showMonoDialog(
              context: context,
              title: 'Details',
              description: 'April',
              confirmLabel: 'Open',
              cancelLabel: 'Close',
            ),
          ),
        );
        await tester.pumpChart(
          isNested
              ? SizedBox(
                  height: 600,
                  child: Navigator(onGenerateRoute: (_) => MonoPageRoute<void>(builder: (_) => page)),
                )
              : page,
        );
        await tester.tapAt(tester.pointAt(0, 4));
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsNothing, reason: 'nested: $isNested');
        expect(labelFinder, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(labelFinder, findsNothing);
      }
    });

    testWidgets('chart/value-label: a scrub ends when the plot starts to scroll', (tester) async {
      final selected = <MonoChartPoint?>[];
      await tester.pumpChart(_bars(10));
      final finger = await tester.startGesture(tester.pointAt(0, 2));
      await finger.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(tester.activePoint, isNotNull);
      await tester.pumpChart(_bars(90));
      expect(tester.plot.scrolls, isTrue);
      final shown = tester.activePoint;
      expect(shown, isNotNull);
      await finger.moveBy(const Offset(30, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.activePoint, shown);
      expect(selected, isEmpty);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(tester.activePoint, isNull);
    });

    testWidgets('chart/moment: each new point of a scrub emits select, and the label stays', (tester) async {
      final moments = await tester.pumpChart(trips());
      final finger = await tester.startGesture(tester.pointAt(1, 2));
      await finger.moveBy(const Offset(12, 0));
      await tester.pump();
      final start = moments.length;
      expect(start, 1);
      for (final index in [3, 4, 5]) {
        await finger.moveTo(tester.pointAt(1, index));
        await tester.pump();
        await finger.moveBy(const Offset(1, 0));
        await tester.pump();
        expect(tester.activePoint, '1:$index');
      }
      expect(moments, List.filled(moments.length, _select));
      expect(moments.length, inInclusiveRange(3, 4));
      await finger.up();
      await tester.pump();
      expect(tester.activePoint, '1:5');
      expect(tester.marks.state.selected, isNull);
    });

    testWidgets('chart/target: a vertical drag scrolls the page', (tester) async {
      final moments = await tester.pumpChart(Column(children: [trips(), const SizedBox(height: 900)]));
      final top = tester.getTopLeft(find.byType(ChartPlot)).dy;
      await tester.dragFrom(tester.pointAt(0, 4), const Offset(3, -120));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(ChartPlot)).dy, lessThan(top - 60));
      expect(moments, isEmpty);
    });

    testWidgets('chart/target: the nearest point, and the sizes of the targets', (tester) async {
      for (final (density, side) in [(MonoDensity.touch, 44.0), (MonoDensity.pointer, 24.0)]) {
        await tester.pumpChart(trips(), around: _desktop.copyWith(density: density));
        final target = tester.plot.targetOf((series: 0, index: 3));
        expect(target.width, greaterThanOrEqualTo(side));
        expect(target.height, greaterThanOrEqualTo(side));
      }
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(tester.pointAt(0, 3) + const Offset(10, -30));
      await tester.pump();
      expect(tester.activePoint, '0:3');
      await mouse.moveTo(tester.pointAt(1, 3) + const Offset(-10, 40));
      await tester.pump();
      expect(tester.activePoint, '1:3');
    });

    testWidgets('chart/target: the target of a bar has the height of the plot', (tester) async {
      await tester.pumpChart(trips(variant: MonoChartVariant.bar), around: _desktop);
      expect(tester.plot.targetOf((series: 0, index: 3)).height, tester.plot.plot.height);
      final mouse = await tester.hover(plotFinder);
      await mouse.moveTo(Offset(tester.pointAt(1, 3).dx, tester.placeOf(const Offset(0, 4)).dy));
      await tester.pump();
      expect(tester.activePoint, '1:3');
    });

    testWidgets('chart/target: in stacked bars, the target is the part', (tester) async {
      await tester.pumpChart(stacks(), around: _desktop);
      final mouse = await tester.hover(plotFinder);
      for (final series in [0, 1, 2]) {
        await mouse.moveTo(tester.pointAt(series, 5));
        await tester.pump();
        expect(tester.activePoint, '$series:5');
      }
      await mouse.moveTo(Offset(tester.pointAt(0, 0).dx, tester.placeOf(const Offset(0, 4)).dy));
      await tester.pump();
      expect(tester.activePoint, '2:0');
    });

    testWidgets('chart/target: 90 groups of bars scroll, and each bar has 2 px or more', (tester) async {
      await tester.pumpChart(_bars(90));
      final plot = tester.plot;
      expect(plot.scrolls, isTrue);
      expect(plot.barWidth, greaterThanOrEqualTo(2));
      expect(plot.plot.width, lessThan(plot.contentWidth));
      final axis = tester.texts;
      await tester.dragFrom(tester.getCenter(find.byType(ChartPlot)), const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(axis.scroll.offset, greaterThan(50));
      expect(labelFinder, findsNothing);
    });

    testWidgets('chart/value-label: it hides while its bar is out of view', (tester) async {
      await tester.pumpChart(_bars(90));
      await tester.tapAt(tester.pointAt(1, 2));
      await tester.pump();
      expect(tester.valueLabel, isNotEmpty);
      tester.texts.scroll.jumpTo(200);
      await tester.pump();
      expect(tester.valueLabel, isEmpty);
      tester.texts.scroll.jumpTo(0);
      await tester.pump();
      expect(tester.valueLabel, isNotEmpty);
    });

    testWidgets('chart/value-label: it stays in the frame at each point', (tester) async {
      for (final (name, chart) in [
        ('line', trips()),
        ('bars', trips(variant: MonoChartVariant.bar)),
        ('stacked', stacks()),
        ('refunds', stacks(series: refunds)),
        ('scrolls', _bars(60)),
      ]) {
        for (final around in [
          const Around(size: Windows.narrow),
          const Around(size: Windows.narrow, textSize: 2),
          const Around(size: Windows.narrow, direction: TextDirection.rtl),
          _desktop,
        ]) {
          await tester.pumpMono(const SizedBox());
          await tester.pumpChart(chart, around: around);
          await tester.tab(times: 3);
          final model = tester.plot.model;
          for (var i = 0; i < model.count; i += model.count > 12 ? 7 : 1) {
            final frame = tester.getRect(find.byType(ChartPlot)).inflate(17);
            for (final key in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowUp]) {
              final box = tester.valueLabelRect;
              final reason = '$name, $around: ${tester.activePoint} $box in $frame';
              expect(frame.left <= box.left + 0.01 && frame.right >= box.right - 0.01, isTrue, reason: reason);
              expect(frame.top <= box.top + 0.01, isTrue, reason: reason);
              expect(frame.bottom >= box.bottom - 0.01, isTrue, reason: reason);
              await tester.type(key);
            }
          }
        }
      }
    });
  });

  group('chart/selected:', () {
    testWidgets('the ring in the strong text color, and the row of the table', (tester) async {
      await tester.pumpChart(
        trips(
          initialView: MonoChartView.both,
          initialSelected: const MonoChartPoint(series: 'Train', index: 4),
        ),
        around: _desktop,
      );
      final mono = tester.monoAt(plotFinder);
      expect(tester.marks.markerSizeOf((series: 1, index: 4)), 14);
      expect(plotFinder, paints..rrect(color: mono.color.fgStrong, strokeWidth: 2, style: PaintingStyle.stroke));
      Color? rowColor(int index) =>
          (tester.widget<Table>(find.byType(Table)).children[index + 1].decoration! as BoxDecoration).color;
      expect(rowColor(4), mono.color.accentSoft);
      expect(rowColor(3), isNull);
    });

    testWidgets('the app sets the point, or no point', (tester) async {
      final asked = <MonoChartPoint?>[];
      Widget chart(MonoChartPoint? point) => trips(selected: point, onSelectedChanged: asked.add);
      await tester.pumpChart(chart(MonoChartPoint.none));
      await tester.tapAt(tester.pointAt(0, 4));
      await tester.pump();
      expect(asked, [const MonoChartPoint(series: 'Bus', index: 4)]);
      expect(tester.marks.state.selected, isNull);
      await tester.pumpChart(chart(asked.single));
      expect(tester.marks.state.selected, (series: 0, index: 4));
      await tester.pumpChart(chart(const MonoChartPoint(series: 'Bus', index: 40)));
      expect(tester.marks.state.selected, isNull);
    });
  });

  group('in a list, a chart that scrolls out of view and back', () {
    Future<ScrollController> show(WidgetTester tester, List<Widget> charts, {bool settle = true}) async {
      final list = ScrollController();
      addTearDown(list.dispose);
      await tester.pumpMono(
        ListView(controller: list, children: [...charts, for (var i = 0; i < 20; i++) const SizedBox(height: 400)]),
        alignment: null,
        settle: settle,
      );
      return list;
    }

    testWidgets('chart/motion: has its entrance one time', (tester) async {
      final list = await show(tester, [trips(), trips()], settle: false);
      // Two charts with the same title each have their entrance.
      for (final paint in tester.widgetList<CustomPaint>(plotFinder)) {
        expect((paint.painter! as MarksPainter).motion.clock.isAnimating, isTrue);
      }
      await tester.pumpAndSettle();
      list.jumpTo(5000);
      await tester.pumpAndSettle();
      expect(plotFinder, findsNothing);
      list.jumpTo(0);
      await tester.pump();
      expect(tester.widgetList<CustomPaint>(plotFinder).length, 2);
      for (final paint in tester.widgetList<CustomPaint>(plotFinder)) {
        expect((paint.painter! as MarksPainter).motion.clock.isAnimating, isFalse);
      }
    });

    testWidgets('chart/table: keeps the view that the user selected', (tester) async {
      final list = await show(tester, [trips()]);
      await tester.tap(viewButton('Table'));
      await tester.pumpAndSettle();
      list.jumpTo(5000);
      await tester.pumpAndSettle();
      list.jumpTo(0);
      await tester.pump();
      expect(find.byType(Table), findsOneWidget);
      expect(plotFinder, findsNothing);
    });

    testWidgets('chart/selected: keeps the selected point', (tester) async {
      final list = await show(tester, [trips()]);
      await tester.tapAt(tester.pointAt(1, 4));
      await tester.pumpAndSettle();
      list.jumpTo(5000);
      await tester.pumpAndSettle();
      list.jumpTo(0);
      await tester.pump();
      expect(tester.marks.state.selected, (series: 1, index: 4));
    });

    testWidgets('chart/focus-stays: keeps the focus', (tester) async {
      final list = await show(tester, [trips()]);
      await tester.tab(times: 3);
      await tester.type(LogicalKeyboardKey.arrowRight);
      list.jumpTo(5000);
      await tester.pumpAndSettle();
      list.jumpTo(0);
      await tester.pump();
      expect(tester.focusedPoint, '0:1');
      await tester.type(LogicalKeyboardKey.arrowRight);
      expect(tester.focusedPoint, '0:2');
    });
  });

  group('the feedback', () {
    testWidgets('chart/moment: a change of the view emits select', (tester) async {
      final views = <MonoChartView>[];
      final moments = await tester.pumpChart(trips(onViewChanged: views.add));
      await tester.tap(viewButton('Table'));
      await tester.pump();
      await tester.tap(viewButton('Table'));
      await tester.pump();
      expect(moments, [_select]);
      expect(views, [MonoChartView.table]);
    });

    testWidgets('chart/no-direct-feedback: the chart starts no haptic and no sound', (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call.method);
          return null;
        });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpChart(trips());
      await tester.tapAt(tester.pointAt(0, 4));
      await tester.pump();
      expect(calls.where((name) => name.contains('Haptic') || name.contains('Sound')), isEmpty);
    });

    testWidgets('chart/no-announcement: a change of the data is silent', (tester) async {
      await tester.pumpChart(trips());
      await tester.pumpChart(trips(series: letters(2, length: 10)), settle: false);
      await tester.pump();
      expect(tester.announced, isEmpty);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.announced, isEmpty);
    });
  });

  group('data that is not correct stops with a clear text:', () {
    Future<String> errorOf(WidgetTester tester, Widget chart) async {
      await tester.pumpChart(chart);
      return (tester.takeException() as AssertionError).message.toString();
    }

    testWidgets('two series with the same name', (tester) async {
      MonoChart chart(String? first, String? second) => trips(
        count: 3,
        series: [
          MonoChartSeries(label: 'Bus', id: first, values: const [10, 20, 30]),
          MonoChartSeries(label: 'Bus', id: second, values: const [60, 70, 80]),
        ],
      );
      expect(await errorOf(tester, chart(null, null)), contains('"Trips by month" have the name or the id "Bus"'));
      expect(await errorOf(tester, chart('a', 'a')), contains('have the name or the id "a"'));
      await tester.pumpChart(chart('a', 'b'));
      await tester.tapAt(tester.pointAt(1, 1));
      await tester.pumpAndSettle();
      expect(tester.marks.state.selected, (series: 1, index: 1));
    });

    testWidgets('more values than categories', (tester) async {
      final chart = MonoChart(
        title: 'Trips by month',
        categories: MonoChartCategories.dates(months(5)),
        categoryLabel: 'Month',
        series: const [bus],
      );
      expect(await errorOf(tester, chart), contains('"Bus" of the chart "Trips by month" has 10 values for 5'));
    });
  });

  group('chart/states:', () {
    testWidgets('a load keeps the size of the frame', variant: _computer, (tester) async {
      await tester.pumpChart(stacks());
      final height = tester.getSize(find.byType(MonoChart)).height;
      await tester.pumpChart(
        trips(variant: MonoChartVariant.stackedBar, series: storage, count: 6, state: MonoChartState.loading),
        settle: false,
      );
      await tester.pump();
      expect(plotFinder, findsNothing);
      expect(tester.heard, contains('Trips by month | Loading the chart'));
      expect(tester.announced, 'Loading the chart');
      // The place of the summary has one line.
      expect(tester.getSize(find.byType(MonoChart)).height, closeTo(height, 90));
    });

    testWidgets('the first load has the size of the chart that comes', (tester) async {
      for (final density in MonoDensity.values) {
        for (final textSize in [1.0, 2.0]) {
          final heights = <double>[];
          for (final state in [MonoChartState.loading, MonoChartState.ready]) {
            await tester.pumpMono(const SizedBox());
            await tester.pumpChart(
              trips(summary: 'Short', state: state),
              around: Around(size: Windows.desktop, density: density, textSize: textSize),
              settle: false,
            );
            await tester.pump();
            heights.add(tester.getSize(find.byType(MonoChart)).height);
          }
          expect(heights.first, closeTo(heights.last, 0.5), reason: '$density, $textSize');
        }
      }
    });

    testWidgets('chart/states: a chart with no title of the axis keeps its size during a load', (tester) async {
      for (final density in MonoDensity.values) {
        for (final textSize in [1.0, 2.0, 3.0]) {
          final heights = <double>[];
          await tester.pumpMono(const SizedBox());
          for (final state in [MonoChartState.loading, MonoChartState.ready, MonoChartState.loading]) {
            await tester.pumpChart(
              MonoChart(
                title: 'Trips by month',
                summary: 'Short',
                categories: MonoChartCategories.dates(months(10)),
                categoryLabel: 'Month',
                series: const [bus],
                state: state,
              ),
              around: Around(size: Windows.desktop, density: density, textSize: textSize),
              settle: false,
            );
            await tester.pump();
            heights.add(tester.getSize(find.byType(MonoChart)).height);
          }
          expect(heights[0], closeTo(heights[1], 0.5), reason: '$density, $textSize');
          expect(heights[2], closeTo(heights[1], 0.5), reason: '$density, $textSize');
        }
      }
    });

    testWidgets('no data, and an error', (tester) async {
      await tester.pumpChart(trips(series: const []));
      expect(tester.heard, contains('No data at this time'));
      expect(find.text('Table'), findsNothing);
      var retries = 0;
      final moments = await tester.pumpChart(
        trips(state: MonoChartState.error, onRetry: () => retries += 1),
        settle: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));
      final fade = tester.widget<Opacity>(find.byType(Opacity).first).opacity;
      expect(fade, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(plotFinder, findsNothing);
      expect(find.byType(Table), findsNothing);
      await tester.tap(find.byType(MonoButton));
      expect(retries, 1);
      expect(moments.where((event) => event == moment(MonoMoment.error, 'chart')).length, 1);
      await tester.pumpChart(
        trips(state: MonoChartState.error, title: 'A new title'),
        moments: moments,
      );
      expect(moments.where((event) => event == moment(MonoMoment.error, 'chart')).length, 1);
    });

    testWidgets('the app gives the action of the message', (tester) async {
      await tester.pumpChart(trips(series: const [], action: const Text('Add a trip')));
      expect(find.text('Add a trip'), findsOneWidget);
      expect(find.byType(MonoButton), findsNothing);
    });
  });
}

/// Three bars for each day.
MonoChart _bars(int count) => trips(
  variant: MonoChartVariant.bar,
  categories: MonoChartCategories.dates(days(count)),
  series: letters(3, length: count),
);

/// More names than a phone has the space for.
final MonoChart _regions = trips(
  variant: MonoChartVariant.bar,
  categories: const MonoChartCategories.names([
    'Alder valley',
    'Birch hills',
    'Cedar plains',
    'Elm shore',
    'Fir island',
    'Hazel lakes',
    'Juniper bay',
    'Larch fields',
    'Maple ridge',
    'Oak meadows',
    'Pine forest',
    'Willow coast',
  ]),
  series: [
    MonoChartSeries(label: 'Trips', values: [for (var i = 0; i < 12; i++) 20.0 + 7 * i % 5]),
  ],
);
