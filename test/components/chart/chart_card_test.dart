import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/chart/chart_legend.dart';
import 'package:monorithm_ui/src/components/chart/chart_plot.dart';
import 'package:monorithm_ui/src/components/chart/chart_view_switch.dart';

import '../../common/common_tests.dart';
import 'chart_samples.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

final _info = MonoIconButton(label: 'About this chart', icon: const MonoIcon(MonoIcons.info), onPressed: () {});

MonoCard _card(Widget chart, {bool loading = false}) => MonoCard(loading: loading, children: [chart]);

extension on WidgetTester {
  /// The names in the legend of the header.
  List<String> get legend => [
    for (final item in renderObject<RenderHeaderLegend>(find.byType(HeaderLegend)).items) item.name.text.plainText,
  ];
}

/// On a phone, the text directly before a group has the name of the group.
const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});

void main() {
  group('card/chart:', () {
    testWidgets('the title, the info icon, and the legend are on one line, and the card is the only frame', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        await tester.pumpChart(
          _card(trips(variant: MonoChartVariant.bar, headingLevel: 3, info: _info)),
          width: 500,
          around: _desktop.copyWith(direction: direction),
        );
        final card = tester.getRect(find.byType(MonoCard));
        final title = tester.getRect(find.text('Trips by month', findRichText: true));
        final info = tester.getRect(find.byType(MonoIconButton));
        final legend = tester.getRect(find.byType(HeaderLegend));
        expect(tester.legend, ['Bus', 'Train']);
        expect(info.center.dy, moreOrLessEquals(title.center.dy, epsilon: 0.51));
        expect(legend.center.dy, moreOrLessEquals(title.center.dy, epsilon: 0.51));
        final isLtr = direction == TextDirection.ltr;
        expect(isLtr ? title.left - card.left : card.right - title.right, moreOrLessEquals(16, epsilon: 0.01));
        expect(isLtr ? card.right - legend.right : legend.left - card.left, moreOrLessEquals(16, epsilon: 0.01));
        // The plot has no legend, and the chart has no fill and no line of its own.
        expect(tester.plot.legend, isNull);
        expect(tester.getSize(find.byType(ChartPlot)).width, card.width - 32);
        final frames = find.descendant(
          of: find.byType(MonoChart),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).color == tester.monoAt(plotFinder).color.surface,
          ),
        );
        expect(tester.widgetList(frames).where((frame) => tester.getSize(find.byWidget(frame)).height > 100), isEmpty);
      }
    });

    testWidgets(
      'a screen reader gets the title, the icon, the legend, the summary, and the chart with its name',
      variant: _computer,
      (tester) async {
        await tester.pumpChart(
          _card(trips(variant: MonoChartVariant.bar, headingLevel: 3, info: _info, summary: 'Bus is the highest.')),
          width: 700,
          around: _desktop,
        );
        expect(tester.heard.take(5), [
          'Trips by month',
          'About this chart',
          'Series, Bus, Train',
          'Bus is the highest.',
          'View',
        ]);
        expect(tester.heard, contains('Trips by month | Bus is the highest.'));
        expect(tester.heard.where((text) => text.startsWith('Series')).length, 1);
        final title = find.semantics.byLabel('Trips by month').evaluate().first.getSemanticsData();
        expect(title.headingLevel, 3);
      },
    );

    testWidgets('the header has the legend only when the names have no space at the ends of the lines', (tester) async {
      for (final view in [MonoChartView.chart, MonoChartView.both]) {
        final seen = <bool>{};
        for (var width = 280.0; width <= 1200; width += 20) {
          await tester.pumpChart(
            _card(trips(initialView: view, key: ValueKey(view))),
            width: width,
            around: _desktop,
            settle: false,
          );
          final names = [for (final name in tester.plot.names) name.plainText];
          expect([...names, ...tester.legend], ['Bus', 'Train'], reason: '$view, $width px');
          expect(tester.plot.legend, isNull);
          expect(tester.getSize(find.byType(HeaderLegend)).isEmpty, names.isNotEmpty);
          seen.add(names.isEmpty);
        }
        expect(seen, {true, false}, reason: '$view');
      }
    });

    testWidgets('one series of bars has no legend, and a legend that is too wide goes below the title', (tester) async {
      await tester.pumpChart(_card(trips(variant: MonoChartVariant.bar, series: const [bus])));
      expect(tester.legend, isEmpty);
      await tester.pumpChart(_card(stacks()));
      expect(tester.legend, ['Photos', 'Videos', 'Music']);
      final title = tester.getRect(find.text('Trips by month', findRichText: true));
      expect(tester.getRect(find.byType(HeaderLegend)).top, title.bottom + 8);
      expect(tester.getRect(find.byType(HeaderLegend)).left, title.left);
    });

    testWidgets('with no card, the info icon is also after the title', (tester) async {
      await tester.pumpChart(
        trips(info: _info, summary: 'Bus is the highest.'),
        around: _desktop,
      );
      expect(tester.heard.take(3), ['Trips by month', 'About this chart', 'Bus is the highest.']);
      final title = tester.getRect(find.text('Trips by month', findRichText: true));
      final info = tester.getRect(find.byType(MonoIconButton));
      expect(info.center.dy, moreOrLessEquals(title.center.dy, epsilon: 0.51));
      expect(info.left, title.right + 8);
    });
  });

  testWidgets('card/sections: the gap between the header, the summary, and the plot is 24 px', (tester) async {
    await tester.pumpChart(_card(trips(variant: MonoChartVariant.bar)), width: 700, around: _desktop);
    final header = tester.getRect(find.byType(MonoCardHeader));
    final summary = tester.getRect(find.textContaining('increased', findRichText: true));
    final plot = tester.getRect(find.byType(ChartPlot));
    expect(tester.getRect(find.byType(MonoCard)).top, header.top - 16);
    expect(summary.top, header.bottom + 24);
    expect(tester.getRect(find.byType(ChartViewSwitch)).top, summary.top);
    expect(plot.top, summary.bottom + 24);
    expect(tester.getRect(find.byType(MonoCard)).bottom, plot.bottom + 16);
    // With no summary and no view switch, the text of an error is the next section.
    await tester.pumpChart(_card(trips(state: MonoChartState.error)), width: 700, around: _desktop);
    final message = tester.getRect(find.byType(MonoCardChart));
    expect(message.top, tester.getRect(find.byType(MonoCardHeader)).bottom + 24);
  });

  testWidgets('card/loading: the card keeps its size, and a shape covers each part', (tester) async {
    for (final view in [MonoChartView.chart, MonoChartView.table, MonoChartView.both]) {
      final sizes = <Size>{};
      for (final loading in [false, true]) {
        await tester.pumpChart(
          _card(
            trips(variant: MonoChartVariant.bar, info: _info, initialView: view, key: ValueKey(view)),
            loading: loading,
          ),
          settle: false,
        );
        await tester.pump(const Duration(seconds: 1));
        sizes.add(tester.getSize(find.byType(MonoCard)));
      }
      expect(sizes.length, 1, reason: '$view');
      expect(tester.heard, isEmpty);
    }
  });

  testWidgets('card/loading: a chart that loads keeps its height and its view switch', (tester) async {
    for (final width in [358.0, 700.0]) {
      Future<(Size, Rect)> show(MonoChartState state) async {
        await tester.pumpChart(
          _card(trips(variant: MonoChartVariant.bar, summary: 'One line.', state: state, key: ValueKey(width))),
          width: width,
          around: _desktop,
        );
        return (tester.getSize(find.byType(MonoCard)), tester.getRect(find.byType(ChartViewSwitch)));
      }

      final before = await show(MonoChartState.ready);
      expect(await show(MonoChartState.loading), before, reason: '$width px');
      expect(tester.legend, isEmpty);
      expect(await show(MonoChartState.ready), before);
      expect(tester.legend, ['Bus', 'Train']);
    }
  });

  testWidgets('chart/table: in a card, the view switch stays at its place, and the table has no legend', (
    tester,
  ) async {
    await tester.pumpChart(_card(stacks()));
    expect(tester.legend, ['Photos', 'Videos', 'Music']);
    final place = tester.getRect(find.byType(ChartViewSwitch));
    await tester.tap(viewButton('Table'));
    await tester.pumpAndSettle();
    expect(find.byType(Table), findsOneWidget);
    expect(tester.getRect(find.byType(ChartViewSwitch)), place);
    expect(tester.legend, isEmpty);
    expect(tester.heard, isNot(contains(startsWith('Series'))));
  });

  testWidgets('chart/height: two cards in one row have the same height, and each one has its header', (tester) async {
    await tester.pumpChart(
      MonoCardGrid(
        children: [
          _card(trips(info: _info, title: 'Trips')),
          _card(trips(variant: MonoChartVariant.bar, series: const [bus], title: 'Bus trips', summary: 'One line.')),
        ],
      ),
      around: _desktop,
    );
    final cards = find.byType(MonoCard);
    expect(tester.getSize(cards.first).height, tester.getSize(cards.last).height);
    expect(find.byType(MonoCardHeader), findsNWidgets(2));
  });

  sizeTests('card/chart', {
    for (final variant in MonoChartVariant.values)
      variant.name: (_) => _card(
        trips(
          title: 'Trips with each type of transport by month in the full region',
          info: _info,
          variant: variant,
          series: const [
            bus,
            MonoChartSeries(label: 'South and south-west region', values: [21, 20, 24, 23, 27, 26, 31, 30, 34, 33]),
          ],
        ),
      ),
    'both': (_) => _card(trips(info: _info, initialView: MonoChartView.both)),
    'table': (_) => _card(trips(info: _info, initialView: MonoChartView.table)),
    'loading': (_) => _card(trips(info: _info, state: MonoChartState.loading)),
    'error': (_) => _card(trips(info: _info, state: MonoChartState.error, onRetry: () {})),
  });
}
