import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'order.dart';
import 'shop.dart';

/// The numbers of a period.
enum _Period {
  week('7d', 'compared to the 7 days before', 421000, 21, 20000, [0.06, 0.17, -0.02]),
  month('30d', 'compared to the 30 days before', 1842000, 86, 21400, [0.12, 0.1, -0.03]),
  quarter('QTD', 'compared to the last quarter', 3176000, 149, 21300, [0.18, 0.16, 0.01]);

  const _Period(this.label, this.note, this.sales, this.orders, this.average, this.changes);

  final String label;
  final String note;
  final int sales;
  final int orders;
  final int average;
  final List<double> changes;
}

/// The dashboard of a seller in a wide window: the numbers, two charts, and the orders to send. In a narrow window, all
/// parts are in one column.
class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  _Period _period = _Period.month;

  /// The commands of the search: the orders, and the periods of the numbers.
  List<MonoCommandGroup> get _commands => [
    MonoCommandGroup(
      label: 'Orders',
      commands: [
        for (final order in orders)
          MonoCommand(
            id: order.number,
            label: order.customer,
            icon: const MonoIcon(MonoIcons.receipt),
            detail: order.number,
            keywords: [order.state.label],
            onSelected: () => _openOrder(context, order),
          ),
      ],
    ),
    MonoCommandGroup(
      label: 'Actions',
      commands: [
        for (final period in _Period.values)
          MonoCommand(
            id: period.name,
            label: 'Show the numbers of ${period.label}',
            icon: const MonoIcon(MonoIcons.calendar),
            onSelected: () => setState(() => _period = period),
          ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final margin = MonoWindow.of(context).pageMargin;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.header(
          brand: const Text(shopName),
          end: [
            MonoCommandMenu(
              groups: _commands,
              builder: (context, controller) => MonoIconButton(
                variant: MonoIconButtonVariant.round,
                label: 'Search',
                icon: const MonoIcon(MonoIcons.search),
                onPressed: controller.open,
              ),
            ),
            MonoAvatarButton(name: 'Sam Rivera', onPressed: () => Navigator.maybePop(context)),
          ],
          child: const Text('Overview'),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(constraints.maxWidth - 2 * margin, 1200.0);
              final isWide = width >= 800;
              return SingleChildScrollView(
                primary: true,
                padding: EdgeInsets.fromLTRB(margin, mono.space.x6, margin, mono.space.x8 + bottom),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: mono.space.x4,
                      children: [
                        _Head(period: _period, onChanged: (value) => setState(() => _period = value)),
                        _Stats(_period, columns: isWide ? 4 : 2),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: mono.space.x4,
                            children: const [
                              Expanded(flex: 2, child: _Sales()),
                              Expanded(child: _Categories()),
                            ],
                          )
                        else ...const [_Sales(), _Categories()],
                        const _OrdersCard(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

void _openOrder(BuildContext context, Order order) =>
    Navigator.push(context, MonoPageRoute<void>(builder: (_) => OrderScreen(order, backTo: 'Overview')));

class _Head extends StatelessWidget {
  const _Head({required this.period, required this.onChanged});

  final _Period period;
  final ValueChanged<_Period> onChanged;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: mono.space.x4,
      runSpacing: mono.space.x4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: mono.space.x1,
          children: const [
            MonoHeading('Overview', level: 1),
            MonoText(
              'The sales in this period, the orders to send, and the next payout.',
              color: MonoTextColor.secondary,
            ),
          ],
        ),
        Wrap(
          spacing: mono.space.x3,
          runSpacing: mono.space.x3,
          children: [
            MonoSegmentedControl<_Period>(
              label: 'Period',
              value: period,
              onChanged: onChanged,
              segments: [for (final period in _Period.values) MonoSegment(value: period, label: period.label)],
            ),
            MonoButton(
              variant: MonoButtonVariant.outline,
              startIcon: const MonoIcon(MonoIcons.export),
              onPressed: () {},
              child: const Text('Export'),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats(this.period, {required this.columns});

  final _Period period;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    String change(int index) => formats.percent(period.changes[index], plusSign: true);
    return MonoCardGrid(
      columns: columns,
      children: [
        for (final (index, (label, value)) in [
          ('Total sales', price(context, period.sales)),
          ('Orders', formats.number(period.orders)),
          ('Average order', price(context, period.average)),
        ].indexed)
          MonoCard(
            children: [MonoCardStat(label: label, level: 2, value: value, change: change(index), period: period.note)],
          ),
        MonoCard(
          children: [MonoCardStat(label: 'Next payout', level: 2, value: price(context, 324000))],
        ),
      ],
    );
  }
}

/// A chart has its own title and its own frame, thus it is not in a card.
class _Sales extends StatelessWidget {
  const _Sales();

  @override
  Widget build(BuildContext context) => MonoChart(
    title: 'Cumulative sales, December',
    categories: MonoChartCategories.dates([for (var day = 1; day <= 31; day += 3) DateTime(2026, 12, day)]),
    categoryLabel: 'Day',
    valueLabel: 'Sales (EUR)',
    format: const MonoChartFormat.money(currency, decimals: 0),
    projectedFrom: 9,
    series: const [
      MonoChartSeries(label: 'Sales', values: [320, 1450, 3100, 4900, 6800, 8900, 11200, 14100, 16900, 18420, 20600]),
    ],
  );
}

class _Categories extends StatelessWidget {
  const _Categories();

  @override
  Widget build(BuildContext context) => MonoCard(
    children: [
      const MonoCardHeader(title: 'Sales by category', level: 2),
      MonoCardStat(label: 'In 8 categories', level: 3, value: price(context, 1842000)),
      const MonoChartShare(
        label: 'Sales by category',
        format: MonoChartFormat.money(currency, decimals: 0),
        parts: [
          MonoChartPart(label: 'Fashion', value: 7740),
          MonoChartPart(label: 'Beauty', value: 4790),
          MonoChartPart(label: 'Home', value: 3130),
          MonoChartPart(label: 'Other (5)', value: 2760),
        ],
        messages: MonoChartMessages(other: 'Other (5)'),
      ),
    ],
  );
}

/// The orders to send. The data table takes the place of the list in a wide window when it is there.
class _OrdersCard extends StatelessWidget {
  const _OrdersCard();

  @override
  Widget build(BuildContext context) => MonoCard(
    children: [
      MonoCardHeader(
        title: 'Orders to send',
        level: 2,
        info: const MonoBadgeCount(12, max: 99, variant: MonoBadgeCountVariant.quiet, semanticLabel: '12 orders'),
        actions: [
          MonoButton(
            variant: MonoButtonVariant.ghost,
            size: MonoButtonSize.sm,
            onPressed: () {},
            child: const Text('View all'),
          ),
        ],
      ),
      MonoList(
        label: 'Orders to send',
        children: [
          for (final order in orders.take(4))
            MonoListRow.link(
              start: MonoAvatar(name: order.customer, decorative: true),
              title: order.customer,
              text: '${order.number} \u00b7 ${order.items}',
              code: true,
              value: price(context, order.total),
              badge: MonoBadge(order.state.label, tone: order.state.tone),
              onPressed: () => _openOrder(context, order),
            ),
        ],
      ),
    ],
  );
}
