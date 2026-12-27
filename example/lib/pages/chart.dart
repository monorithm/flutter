import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

List<DateTime> _months(int count) => [for (var i = 1; i <= count; i++) DateTime(2026, i)];
List<DateTime> _days(int count) => [for (var i = 1; i <= count; i++) DateTime(2026, 9, i)];

/// Values that are the same in each build.
List<double> _wave(int count, double base, double height, double turn) => [
  for (var i = 0; i < count; i++) (base + height * math.sin((i + turn) / 3) + i * height / count).roundToDouble(),
];

const _bus = MonoChartSeries(
  label: 'Bus',
  values: [32000, 34000, 33000, 38000, 41000, 44000, 43000, 47000, 48000, 56000],
);
const _train = MonoChartSeries(
  label: 'Train',
  values: [21000, 20000, 24000, 23000, 27000, 26000, 31000, 30000, 34000, 33000],
);
const _total = MonoChartSeries(
  label: 'Trips',
  values: [2100, 4300, 6100, 8900, 11200, 14100, 18400, 20100, 21600, 23200],
);
final _types = [
  for (final (i, label) in ['Bus', 'Train', 'Tram', 'Bicycle', 'Walk', 'Ferry', 'Scooter', 'Taxi'].indexed)
    MonoChartSeries(label: label, values: _wave(10, 46000 - i * 6000, 4000, i * 2)),
];
const _storage = [
  MonoChartSeries(label: 'Photos', values: [18, 21, 24, 26, 31, 34]),
  MonoChartSeries(label: 'Videos', values: [10, 13, 19, 28, 30, 38]),
  MonoChartSeries(label: 'Music', values: [8, 8, 9, 9, 10, 10]),
];

/// The trips by month. A chart of fewer months shows the first values of each series.
MonoChart _trips(
  String title, {
  int headingLevel = 2,
  Widget? info,
  MonoChartVariant variant = MonoChartVariant.line,
  List<MonoChartSeries> series = const [_bus, _train],
  int months = 10,
  int? projectedFrom,
  MonoChartGoal? goal,
  MonoChartPoint? selected,
  MonoChartView view = MonoChartView.chart,
  MonoChartState state = MonoChartState.ready,
  VoidCallback? onRetry,
}) => MonoChart(
  title: title,
  headingLevel: headingLevel,
  info: info,
  variant: variant,
  categories: MonoChartCategories.dates(_months(months)),
  categoryLabel: 'Month',
  valueLabel: 'Trips',
  unit: 'trips',
  series: [for (final s in series) MonoChartSeries(label: s.label, values: s.values.take(months).toList())],
  projectedFrom: projectedFrom,
  goal: goal,
  initialSelected: selected,
  initialView: view,
  state: state,
  onRetry: onRetry,
);

MonoChart _stacks(
  String title, {
  List<MonoChartSeries> series = _storage,
  int? projectedFrom,
  MonoChartPoint? selected,
  MonoChartView view = MonoChartView.chart,
}) => MonoChart(
  title: title,
  variant: MonoChartVariant.stackedBar,
  categories: MonoChartCategories.dates(_months(6)),
  categoryLabel: 'Month',
  valueLabel: 'Storage (GB)',
  unit: 'GB',
  series: series,
  projectedFrom: projectedFrom,
  initialSelected: selected,
  initialView: view,
);

/// The icon after the title of a chart.
Widget _about(String text) => MonoPopover(
  title: 'About this chart',
  contentBuilder: (context, close) => MonoText(text),
  builder: (context, controller) => MonoIconButton(
    size: MonoButtonSize.sm,
    label: 'About this chart',
    icon: const MonoIcon(MonoIcons.info),
    onPressed: controller.toggle,
  ),
);

final page = GalleryPage(
  title: 'Chart',
  group: GalleryGroup.display,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Line',
        children: [
          _trips('Trips by month, 2026'),
          _trips('A selected point', selected: const MonoChartPoint(series: 'Train', index: 4)),
        ],
      ),
      GallerySection(
        title: 'In a card: the card is the frame',
        children: [
          LayoutBuilder(
            builder: (context, constraints) => MonoCardGrid(
              columns: constraints.maxWidth < 700 ? 1 : 2,
              children: [
                MonoCard(
                  children: [
                    _trips(
                      'Trips by type',
                      headingLevel: 3,
                      info: _about('A trip counts in the month of its start.'),
                      variant: MonoChartVariant.bar,
                      months: 6,
                    ),
                  ],
                ),
                MonoCard(
                  children: [_trips('Trips by month', headingLevel: 3, info: _about('The trips in all regions.'))],
                ),
              ],
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'Projected values',
        children: [
          _trips('Trips, with a projection from August', projectedFrom: 7),
          _trips(
            'Bus trips, with a projection from August',
            variant: MonoChartVariant.area,
            series: const [_bus],
            projectedFrom: 7,
          ),
          _trips('Trips in six months', variant: MonoChartVariant.bar, months: 6, projectedFrom: 4),
        ],
      ),
      GallerySection(
        title: 'A goal, and two charts in one row',
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final charts = [
                _trips(
                  'Total trips, with a goal',
                  variant: MonoChartVariant.area,
                  series: const [_total],
                  projectedFrom: 7,
                  goal: const MonoChartGoal(label: 'Goal', value: 24000),
                ),
                _trips('Bus trips in three months', variant: MonoChartVariant.bar, months: 3, series: const [_bus]),
              ];
              if (constraints.maxWidth < 700) return Column(spacing: 16, children: charts);
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Expanded(flex: 2, child: charts.first),
                    Expanded(child: charts.last),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      GallerySection(
        title: 'A goal a little below the last value',
        children: [
          _trips(
            'Trips, with a near goal',
            variant: MonoChartVariant.area,
            series: const [_total],
            projectedFrom: 7,
            goal: const MonoChartGoal(label: 'Goal', value: 17800),
          ),
        ],
      ),
      GallerySection(
        title: 'Stacked bars: the parts of a total for each category',
        children: [
          _stacks('Storage by file type and month'),
          _stacks(
            'A selected part, and a projection from May',
            projectedFrom: 4,
            selected: const MonoChartPoint(series: 'Videos', index: 3),
          ),
          _trips('Eight types: five colors and Other', variant: MonoChartVariant.stackedBar, series: _types),
          MonoChart(
            title: 'Sales and refunds by month',
            variant: MonoChartVariant.stackedBar,
            categories: MonoChartCategories.dates(_months(6)),
            categoryLabel: 'Month',
            valueLabel: 'Amount (EUR)',
            format: const MonoChartFormat.money('EUR', decimals: 0),
            series: const [
              MonoChartSeries(label: 'Shop', values: [1200, 1500, 900, 1700, null, 1900]),
              MonoChartSeries(label: 'Services', values: [400, 0, 600, 500, null, 700]),
              MonoChartSeries(label: 'Refunds', values: [-200, -450, -100, -300, null, -250]),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'The chart and its table together',
        children: [
          _trips(
            'Trips by month, with the values',
            view: MonoChartView.both,
            selected: const MonoChartPoint(series: 'Bus', index: 3),
          ),
          SizedBox(width: 360, child: _stacks('The same form in a small width', view: MonoChartView.both)),
        ],
      ),
      const GallerySection(
        title: 'Sparklines',
        children: [
          MonoChartSparkline(
            label: 'Trips increased from 6,100 to 8,200',
            values: [6100, 6400, 6000, 7000, 6900, 7600, 8200],
          ),
          MonoChartSparkline(
            label: 'Trips decreased from 5,200 to 3,900',
            values: [5200, 5300, 4800, null, 4500, 4100, 3900],
          ),
          MonoChartSparkline(label: 'Trips stayed at 4,000', values: [4000, 4000, 4000, 4000]),
          SizedBox(
            width: double.infinity,
            height: 64,
            child: MonoChartSparkline(
              label: 'Visits increased from 610 to 820',
              values: [610, 640, 600, 700, 690, 820],
            ),
          ),
        ],
      ),
      const GallerySection(
        title: 'The parts of one total',
        children: [
          MonoChartShare(
            label: 'Storage by file type',
            unit: 'GB',
            parts: [
              MonoChartPart(label: 'Videos', value: 96.5),
              MonoChartPart(label: 'Photos', value: 48.2),
              MonoChartPart(label: 'Music', value: 22.8),
              MonoChartPart(label: 'Other (3)', value: 22.5),
            ],
            messages: MonoChartMessages(other: 'Other (3)'),
          ),
        ],
      ),
      GallerySection(
        title: 'Eight series: five colors and Other',
        children: [
          _trips('Trips by type and month, 2026', series: _types),
          _trips('Trips by type, three months', variant: MonoChartVariant.bar, series: _types, months: 3),
          _trips('The same data as a table', series: _types, view: MonoChartView.table),
        ],
      ),
      const GallerySection(
        title: 'Categories with names',
        children: [
          MonoChart(
            title: 'Storage by file type',
            variant: MonoChartVariant.bar,
            categories: MonoChartCategories.names([
              'Photos',
              'Videos',
              'Documents and spreadsheets',
              'Music',
              'Archives',
              'Other files',
            ]),
            categoryLabel: 'File type',
            valueLabel: 'Storage (GB)',
            unit: 'GB',
            series: [
              MonoChartSeries(label: 'Storage', values: [48.2, 96.5, 12.1, 22.8, 7.4, 3]),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Missing, negative, equal, and single values',
        children: [
          _trips(
            'Three gaps, and a line that ends in June',
            series: const [
              MonoChartSeries(
                label: 'Bus',
                values: [32000, 34000, null, 38000, 41000, null, 43000, null, 48000, 56000],
              ),
              MonoChartSeries(
                label: 'Train',
                values: [21000, 20000, 24000, 23000, 27000, 26000, null, null, null, null],
              ),
            ],
          ),
          MonoChart(
            title: 'Change of the balance by month',
            variant: MonoChartVariant.bar,
            categories: MonoChartCategories.dates(_months(8)),
            categoryLabel: 'Month',
            valueLabel: 'Change (EUR)',
            format: const MonoChartFormat.money('EUR', decimals: 0),
            series: const [
              MonoChartSeries(label: 'Change', values: [1200, -300, 450, -900, 0, 700, -150, 1600]),
            ],
          ),
          _trips(
            'Equal values',
            series: [MonoChartSeries(label: 'Bus', values: List.filled(10, 400))],
          ),
          _trips('One month', months: 1),
        ],
      ),
      GallerySection(
        title: 'Names that would overlap, and long names',
        children: [
          _trips(
            'Three lines with near ends',
            series: const [
              MonoChartSeries(label: 'North', values: [30, 32, 31, 35, 38, 37, 40, 42, 41, 44]),
              MonoChartSeries(label: 'South and south-west region', values: [28, 27, 30, 31, 34, 36, 38, 40, 42, 43]),
              MonoChartSeries(label: 'East', values: [35, 34, 36, 35, 37, 38, 39, 41, 42, 42]),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Many days',
        children: [
          MonoChart(
            title: 'Downloads by day, September to November 2026',
            variant: MonoChartVariant.area,
            categories: MonoChartCategories.dates(_days(90)),
            categoryLabel: 'Day',
            valueLabel: 'Downloads',
            unit: 'downloads',
            series: [MonoChartSeries(label: 'Downloads', values: _wave(90, 5200, 1400, 0))],
          ),
          MonoChart(
            title: 'Temperature by day',
            categories: MonoChartCategories.dates(_days(30)),
            axisStart: MonoChartAxisStart.data,
            categoryLabel: 'Day',
            valueLabel: 'Temperature (degrees Celsius)',
            unit: 'degrees',
            series: [MonoChartSeries(label: 'Outdoor', values: _wave(30, 24, 4, 1))],
          ),
        ],
      ),
      GallerySection(
        title: 'Thin bars, and small values',
        children: [
          for (final (title, days) in [
            ('Trips by day and type, September 2026', 30),
            ('More bars than the frame has space for', 90),
          ])
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: MonoChart(
                title: title,
                variant: MonoChartVariant.bar,
                categories: MonoChartCategories.dates(_days(days)),
                categoryLabel: 'Day',
                valueLabel: 'Trips',
                unit: 'trips',
                series: [
                  for (final (i, label) in ['Bus', 'Train', 'Tram'].indexed)
                    MonoChartSeries(label: label, values: _wave(days, 900 - i * 200, 240, i * 4)),
                ],
              ),
            ),
          MonoChart(
            title: 'Requests with an error, by month',
            categories: MonoChartCategories.dates(_months(4)),
            categoryLabel: 'Month',
            valueLabel: 'Requests with an error',
            format: const MonoChartFormat.percent(),
            initialView: MonoChartView.table,
            series: const [
              MonoChartSeries(label: 'Service', values: [0.004, 0.012, 0.0145, 0.031]),
            ],
          ),
        ],
      ),
      const GallerySection(title: 'Data that changes', children: [_LiveChart()]),
      GallerySection(
        title: 'States of the load',
        children: [
          _trips('Trips by month', state: MonoChartState.loading),
          _trips('Trips by month', series: const []),
          _trips('Trips by month', state: MonoChartState.error, onRetry: () {}),
          const _LoadChart(),
        ],
      ),
    ],
  ),
);

class _LiveChart extends StatefulWidget {
  const _LiveChart();

  @override
  State<_LiveChart> createState() => _LiveChartState();
}

class _LiveChartState extends State<_LiveChart> {
  double _step = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      _trips(
        'Data that changes',
        series: [
          MonoChartSeries(label: 'Bus', values: _wave(10, 40000, 9000, _step * 2)),
          MonoChartSeries(label: 'Train', values: _wave(10, 26000, 7000, _step * 3 + 4)),
        ],
      ),
      MonoButton(onPressed: () => setState(() => _step += 1), child: const Text('Change the data')),
    ],
  );
}

/// An error, then a load of one second, then the data. The focus stays in the chart.
class _LoadChart extends StatefulWidget {
  const _LoadChart();

  @override
  State<_LoadChart> createState() => _LoadChartState();
}

class _LoadChartState extends State<_LoadChart> {
  MonoChartState _state = MonoChartState.error;
  Timer? _timer;

  void _load() {
    setState(() => _state = MonoChartState.loading);
    _timer = Timer(const Duration(seconds: 1), () => setState(() => _state = MonoChartState.ready));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _trips('An error, and the data after a second load', state: _state, onRetry: _load);
}
