import 'package:flutter/services.dart';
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
  int _index = 0;
  _Period _period = _Period.month;

  // The open search stays when a different window gives a different header.
  final GlobalKey _search = GlobalKey();

  /// The search for the orders and for the periods of the numbers. [context] is a place in the shell.
  Widget _searchButton(BuildContext context) => MonoCommandMenu(
    key: _search,
    groups: [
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
              onSelected: () => setState(() {
                _index = 0;
                _period = period;
              }),
            ),
        ],
      ),
    ],
    builder: (context, controller) => MonoIconButton(
      variant: MonoWindow.of(context).layout == MonoLayout.phone
          ? MonoIconButtonVariant.ghost
          : MonoIconButtonVariant.round,
      label: 'Search',
      icon: const MonoIcon(MonoIcons.search),
      onPressed: controller.open,
    ),
  );

  /// The actions of the account, next to the control in a wide window and in a sheet on a phone.
  Widget _account(Widget Function(VoidCallback open) builder) => MonoMenu(
    label: 'Sam Rivera',
    items: [
      MonoMenuItem(label: 'Profile', icon: const MonoIcon(MonoIcons.user), onSelected: () {}),
      MonoMenuItem(
        label: 'Leave the demo',
        icon: const MonoIcon(MonoIcons.back),
        onSelected: () => Navigator.of(context, rootNavigator: true).popUntil((route) => route.isFirst),
      ),
    ],
    builder: (context, controller) => builder(controller.toggle),
  );

  @override
  Widget build(BuildContext context) => MonoAppShell(
    label: 'Seller',
    groups: const [
      MonoDestinationGroup(
        label: 'Sell',
        destinations: [
          MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
          MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.bag)),
          MonoDestination(label: 'Payouts', icon: MonoIcon(MonoIcons.wallet)),
        ],
      ),
      MonoDestinationGroup(
        label: 'Shop',
        destinations: [
          MonoDestination(label: 'Posts', icon: MonoIcon(MonoIcons.comment), inTabBar: false),
          MonoDestination(label: 'Settings', icon: MonoIcon(MonoIcons.settings)),
        ],
      ),
    ],
    currentIndex: _index,
    onSelected: (index) => setState(() => _index = index),
    header: MonoAppBar.header(
      start: const MonoAppShellToggle(),
      end: [
        Builder(builder: _searchButton),
        _account((open) => MonoAvatarButton(name: 'Sam Rivera', onPressed: open)),
      ],
      child: const Text(shopName),
    ),
    phoneHeaderBuilder: (context, index) => MonoAppBar.account(
      switcher: _account((open) => MonoAppBarSwitcher(name: shopName, onPressed: open)),
      end: [_searchButton(context)],
    ),
    builder: (context, index) => index == 0
        ? _Overview(
            period: _period,
            onPeriod: (value) => setState(() => _period = value),
            onAllOrders: () => setState(() => _index = 1),
          )
        : index == 1
        ? const _OrdersPage()
        : const MonoPageBody(
            child: MonoEmptyState(
              icon: MonoIcon(MonoIcons.bag),
              title: 'Not in this demo',
              text: 'Only the overview and the orders have content.',
            ),
          ),
  );
}

/// Opens an order.
void _openOrder(BuildContext context, Order order, {String backTo = 'Overview'}) =>
    MonoAppShell.openDetail<void>(context, (_) => OrderScreen(order, backTo: backTo));

class _Overview extends StatefulWidget {
  const _Overview({required this.period, required this.onPeriod, required this.onAllOrders});

  final _Period period;
  final ValueChanged<_Period> onPeriod;
  final VoidCallback onAllOrders;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  // The charts keep their state when a turn of a tablet puts them next to each other.
  final GlobalKey _sales = GlobalKey();
  final GlobalKey _categories = GlobalKey();

  /// The width of the content from which the two charts are next to each other.
  static const double _wideContent = 640;

  @override
  Widget build(BuildContext context) => MonoPageBody(
    // An open side sheet makes the content narrower, thus the width of the window is not sufficient to select the columns.
    child: LayoutBuilder(builder: (context, constraints) => _parts(context, constraints.maxWidth >= _wideContent)),
  );

  Widget _parts(BuildContext context, bool isWide) {
    final gap = context.mono.space.x4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        MonoPageHead(
          title: 'Overview',
          text: 'The sales in this period, the orders to send, and the next payout.',
          actions: [
            MonoSegmentedControl<_Period>(
              label: 'Period',
              value: widget.period,
              onChanged: widget.onPeriod,
              segments: [for (final period in _Period.values) MonoSegment(value: period, label: period.label)],
            ),
            MonoButton(
              variant: MonoButtonVariant.outline,
              startIcon: const MonoIcon(MonoIcons.export),
              onPressed: () =>
                  MonoToasts.of(context)
                      .show(tone: MonoToastTone.success, title: 'Export is ready', text: 'orders.csv'),
              child: const Text('Export'),
            ),
          ],
        ),
        _Stats(widget.period, columns: isWide ? 4 : 2),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              Expanded(flex: 2, child: _Sales(key: _sales)),
              Expanded(child: _Categories(key: _categories)),
            ],
          )
        else ...[
          _Sales(key: _sales),
          _Categories(key: _categories),
        ],
        MonoDataTable<Order>(
          label: 'Orders to send',
          title: 'Orders to send',
          rows: orders.take(4).toList(),
          rowId: _numberOf,
          columns: _orderColumns(),
          searchable: false,
          filterable: false,
          empty: _noOrders,
          onRowOpen: (order) => _openOrder(context, order),
          toolbar: [
            MonoButton(
              variant: MonoButtonVariant.ghost,
              size: MonoButtonSize.sm,
              onPressed: widget.onAllOrders,
              child: const Text('View all'),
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
            children: [
              MonoCrossFade(
                id: period,
                child: MonoCardStat(
                  label: label,
                  headingLevel: 2,
                  value: value,
                  change: change(index),
                  period: period.note,
                ),
              ),
            ],
          ),
        MonoCard(
          children: [MonoCardStat(label: 'Next payout', headingLevel: 2, value: price(context, 324000))],
        ),
      ],
    );
  }
}

/// In a card, the title and the controls of the chart are in the header of the card.
class _Sales extends StatelessWidget {
  const _Sales({super.key});

  @override
  Widget build(BuildContext context) => MonoCard(
    children: [
      MonoChart(
        title: 'Cumulative sales, December',
        headingLevel: 2,
        categories: MonoChartCategories.dates([for (var day = 1; day <= 31; day += 3) DateTime(2026, 12, day)]),
        categoryLabel: 'Day',
        valueLabel: 'Sales (EUR)',
        format: const MonoChartFormat.money(currency, decimals: 0),
        projectedFrom: 9,
        series: const [
          MonoChartSeries(
            label: 'Sales',
            values: [320, 1450, 3100, 4900, 6800, 8900, 11200, 14100, 16900, 18420, 20600],
          ),
        ],
      ),
    ],
  );
}

class _Categories extends StatelessWidget {
  const _Categories({super.key});

  @override
  Widget build(BuildContext context) => MonoCard(
    children: [
      const MonoCardHeader(title: 'Sales by category', headingLevel: 2),
      MonoCardStat(label: 'In 8 categories', headingLevel: 3, value: price(context, 1842000)),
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

String _numberOf(Order order) => order.number;

const _noOrders = MonoDataTableMessage(title: 'No orders', text: 'A new order shows here.');

/// The columns of the two tables. In the full table, the user can sort the rows.
List<MonoDataTableColumn<Order>> _orderColumns({bool isSortable = false, OrderState Function(Order order)? state}) => [
  const MonoDataTableColumn.text(id: 'number', header: 'Order', value: _numberOf, code: true),
  MonoDataTableColumn.text(id: 'customer', header: 'Client', value: (order) => order.customer, sortable: isSortable),
  MonoDataTableColumn.date(id: 'date', header: 'Date', value: (order) => order.date, sortable: isSortable),
  MonoDataTableColumn.number(
    id: 'items',
    header: 'Items',
    value: (order) => order.count,
    optional: isSortable,
    place: MonoDataTablePlace.none,
  ),
  MonoDataTableColumn.status(
    id: 'state',
    header: 'State',
    value: (order) => (state?.call(order) ?? order.state).name,
    statuses: [
      for (final state in OrderState.values)
        MonoDataTableStatus(value: state.name, label: state.label, tone: state.tone),
    ],
  ),
  MonoDataTableColumn.amount(
    id: 'total',
    header: 'Total',
    value: (order) => MonoDataTableAmount(order.total, currency),
    sortable: isSortable,
  ),
];

/// All the orders, with the search, the filter, the sort, the pages, and the actions on the selected rows.
class _OrdersPage extends StatefulWidget {
  const _OrdersPage();

  @override
  State<_OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<_OrdersPage> {
  final Set<String> _ready = {};
  Set<String> _selected = {};

  void _makeReady(Set<String> numbers) {
    setState(() {
      _ready.addAll(numbers);
      _selected = {};
    });
    MonoToasts.of(context).show(
      tone: MonoToastTone.success,
      title: numbers.length == 1 ? '${numbers.single} is ready for pickup' : '${numbers.length} orders are ready',
    );
  }

  @override
  Widget build(BuildContext context) => MonoPageBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x4,
      children: [
        const MonoPageHead(title: 'Orders', text: 'All the orders of December.'),
        MonoDataTable<Order>(
          label: 'Orders',
          rows: allOrders,
          rowId: _numberOf,
          columns: _orderColumns(
            isSortable: true,
            state: (order) => _ready.contains(order.number) ? OrderState.ready : order.state,
          ),
          searchLabel: 'Search the orders',
          searchPlaceholder: 'Client or number',
          empty: _noOrders,
          onRowOpen: (order) => _openOrder(context, order, backTo: 'Orders'),
          selected: _selected,
          onSelectedChanged: (selected) => setState(() => _selected = selected),
          bulkActions: [
            MonoDataTableBulkAction(
              label: 'Ready for pickup',
              icon: const MonoIcon(MonoIcons.box),
              onSelected: _makeReady,
            ),
          ],
          rowActions: (order) => MonoDataTableRowActions(
            items: [
              MonoMenuItem(label: 'Ready for pickup', onSelected: () => _makeReady({order.number})),
              MonoMenuItem(
                label: 'Copy the number',
                onSelected: () => Clipboard.setData(ClipboardData(text: order.number)),
              ),
            ],
          ),
          pageSizes: const [10, 25, 50],
          maxHeight: double.infinity,
        ),
      ],
    ),
  );
}
