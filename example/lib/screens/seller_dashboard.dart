import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'edit_product.dart';
import 'order.dart';
import 'product_photo.dart';
import 'shop.dart';
import 'shop_parts.dart';

/// The dashboard of a seller, for a computer and a tablet. On a phone, all the parts are in one column.
class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen(this.shop, {super.key});

  final Shop shop;

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  static const _settings = 5;

  int _index = 0;
  Period _period = Period.month;

  // The open search stays when a different window gives a different header.
  final GlobalKey _search = GlobalKey();

  void _go(int index) => setState(() => _index = index);

  Widget _searchButton() => OrderSearch(
    widget.shop,
    key: _search,
    backTo: 'Overview',
    commands: [
      MonoCommandGroup(
        label: 'Numbers',
        commands: [
          for (final period in Period.values)
            MonoCommand(
              id: period.name,
              label: 'Show the last ${period.days} days',
              icon: const MonoIcon(MonoIcons.calendar),
              onSelected: () => setState(() {
                _index = 0;
                _period = period;
              }),
            ),
        ],
      ),
    ],
  );

  /// The actions of the account, next to the control in a wide window and in a sheet on a phone.
  Widget _account(Widget Function(VoidCallback open) builder) => MonoMenu(
    label: userName,
    items: [
      MonoMenuItem(label: 'Settings', icon: const MonoIcon(MonoIcons.settings), onSelected: () => _go(_settings)),
      MonoMenuItem(
        label: 'Leave the demo',
        icon: const MonoIcon(MonoIcons.back),
        onSelected: () => Navigator.of(context, rootNavigator: true).popUntil((route) => route.isFirst),
      ),
    ],
    builder: (context, controller) => builder(controller.toggle),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.shop,
    builder: (context, _) => MonoAppShell(
      label: 'Seller',
      groups: [
        MonoDestinationGroup(
          label: 'Sell',
          destinations: [
            const MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
            MonoDestination(
              label: 'Orders',
              icon: const MonoIcon(MonoIcons.receipt),
              count: widget.shop.openOrders.length,
            ),
            const MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.tag)),
            const MonoDestination(label: 'Payouts', icon: MonoIcon(MonoIcons.wallet)),
          ],
        ),
        const MonoDestinationGroup(
          label: 'Shop',
          destinations: [
            MonoDestination(label: 'Posts', icon: MonoIcon(MonoIcons.video), inTabBar: false),
            MonoDestination(label: 'Settings', icon: MonoIcon(MonoIcons.settings)),
          ],
        ),
      ],
      currentIndex: _index,
      onSelected: _go,
      header: MonoAppBar.header(
        start: const MonoAppShellToggle(),
        end: [
          _searchButton(),
          _account((open) => MonoAvatarButton(name: userName, onPressed: open)),
        ],
        child: Text(widget.shop.name),
      ),
      phoneHeaderBuilder: (context, index) => MonoAppBar.account(
        switcher: _account((open) => MonoAppBarSwitcher(name: widget.shop.name, onPressed: open)),
        end: [_searchButton()],
      ),
      builder: (context, index) => switch (index) {
        0 => _Overview(
          widget.shop,
          period: _period,
          onPeriod: (value) => setState(() => _period = value),
          onAllOrders: () => _go(1),
        ),
        1 => _Orders(widget.shop),
        2 => _Products(widget.shop),
        3 => _Payouts(widget.shop),
        4 => _Page(title: 'Posts', text: 'The videos of the shop.', children: [PostGrid(widget.shop)]),
        _ => _Settings(widget.shop),
      },
    ),
  );
}

/// A page with its title and its parts.
class _Page extends StatelessWidget {
  const _Page({required this.title, this.text, this.actions = const [], required this.children});

  final String title;
  final String? text;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MonoPageBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x4,
      children: [
        MonoPageHead(title: title, text: text, actions: actions),
        ...children,
      ],
    ),
  );
}

class _Overview extends StatefulWidget {
  const _Overview(this.shop, {required this.period, required this.onPeriod, required this.onAllOrders});

  final Shop shop;
  final Period period;
  final ValueChanged<Period> onPeriod;
  final VoidCallback onAllOrders;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  // The charts keep their state when a turn of a tablet puts them next to each other.
  final GlobalKey _sales = GlobalKey();
  final GlobalKey _products = GlobalKey();

  /// Copies the orders of the period as a table.
  void _export() {
    final orders = widget.shop.sold(widget.period.days);
    final lines = [
      'number,customer,date,items,total',
      for (final order in orders)
        [
          order.id,
          order.customer,
          order.placed.toIso8601String().substring(0, 10),
          order.amounts.count,
          (order.amounts.total / 100).toStringAsFixed(2),
        ].join(','),
    ];
    Clipboard.setData(ClipboardData(text: lines.join('\n')));
    MonoToasts.of(context).show(title: '${orders.length} orders are copied', text: 'Paste them into a table.');
  }

  @override
  Widget build(BuildContext context) {
    final gap = context.mono.space.x4;
    final sales = _Sales(widget.shop, widget.period, key: _sales);
    final products = _ProductShare(widget.shop, widget.period, key: _products);
    return _Page(
      title: 'Overview',
      text: 'Your sales, the open orders, and the next payout.',
      actions: [
        PeriodControl(value: widget.period, onChanged: widget.onPeriod),
        MonoButton(
          variant: MonoButtonVariant.outline,
          startIcon: const MonoIcon(MonoIcons.copy),
          onPressed: _export,
          child: const Text('Copy the orders'),
        ),
      ],
      children: [
        NumberCards(widget.shop, widget.period),
        // An open side sheet makes the content narrower, thus the width of the window is not sufficient to select the columns.
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 640
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [sales, products])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: gap,
                  children: [
                    Expanded(flex: 2, child: sales),
                    Expanded(child: products),
                  ],
                ),
        ),
        MonoDataTable<Order>(
          label: 'Open orders',
          title: 'Open orders',
          rows: widget.shop.openOrders.take(5).toList(),
          rowId: _idOf,
          columns: _columns(),
          searchable: false,
          filterable: false,
          empty: const MonoDataTableMessage(title: 'No open orders', text: 'A new order shows here.'),
          onRowOpen: (order) => openOrder(context, widget.shop, order, backTo: 'Overview'),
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

/// The sum of the sales from the start of the period to each point, and the same for the days before it.
class _Sales extends StatelessWidget {
  const _Sales(this.shop, this.period, {super.key});

  final Shop shop;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final days = period.days,
        step = switch (period) {
          Period.week => 1,
          Period.month => 3,
          Period.quarter => 9,
        };
    final now = DateTime.now();
    final formats = MonoFormats.of(context);
    final sales = shop.numbers(days).sales, change = sales / shop.numbers(days, before: days).sales - 1;
    // The sum from the first day of the period to each point.
    List<double> sums({int before = 0}) => [
      for (var day = step; day <= days; day += step) shop.numbers(day, before: before + days - day).sales / 100,
    ];
    return MonoCard(
      children: [
        MonoChart(
          title: 'Sum of the sales',
          summary:
              '${roundPrice(context, sales)} in these $days days. That is ${formats.percent(change.abs(), decimals: 0)} '
              '${change < 0 ? 'less' : 'more'} than in the $days days before.',
          variant: MonoChartVariant.area,
          categories: MonoChartCategories.dates([
            for (var day = step; day <= days; day += step) DateTime(now.year, now.month, now.day - days + day),
          ]),
          categoryLabel: 'Day',
          valueLabel: 'Amount (EUR)',
          format: const MonoChartFormat.money(currency, decimals: 0),
          series: [
            MonoChartSeries(label: 'This period', values: sums()),
            MonoChartSeries(
              label: 'Before',
              values: sums(before: days),
            ),
          ],
        ),
      ],
    );
  }
}

/// The three best products of the period, and the other ones together.
class _ProductShare extends StatelessWidget {
  const _ProductShare(this.shop, this.period, {super.key});

  final Shop shop;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final sums = <Product, int>{};
    for (final order in shop.sold(period.days)) {
      for (final line in order.amounts.lines) {
        final amount = line.amount * (100 - order.amounts.percentOff) ~/ 100;
        sums.update(line.product, (sum) => sum + amount, ifAbsent: () => amount);
      }
    }
    final parts = sums.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final others = 'Other (${parts.length - 3})';
    return MonoCard(
      children: [
        const MonoCardHeader(title: 'Sales by product', headingLevel: 2),
        MonoChartShare(
          label: 'Sales by product',
          format: const MonoChartFormat.money(currency, decimals: 0),
          parts: [
            for (final part in parts.take(3)) MonoChartPart(label: part.key.name, value: part.value / 100),
            if (parts.length > 3)
              MonoChartPart(label: others, value: parts.skip(3).fold(0, (sum, part) => sum + part.value) / 100),
          ],
          messages: MonoChartMessages(other: others),
        ),
      ],
    );
  }
}

String _idOf(Order order) => order.id;

/// The columns of the two tables. In the full table, the user can sort the rows.
List<MonoDataTableColumn<Order>> _columns({bool sortable = false}) => [
  const MonoDataTableColumn.text(id: 'number', header: 'Order', value: _idOf, code: true),
  MonoDataTableColumn.text(id: 'customer', header: 'Customer', value: (order) => order.customer, sortable: sortable),
  MonoDataTableColumn.date(id: 'date', header: 'Date', value: (order) => order.placed, sortable: sortable),
  MonoDataTableColumn.number(
    id: 'items',
    header: 'Items',
    value: (order) => order.amounts.count,
    optional: sortable,
    place: MonoDataTablePlace.none,
  ),
  MonoDataTableColumn.status(
    id: 'state',
    header: 'State',
    value: (order) => order.state.name,
    statuses: [
      for (final state in OrderState.values)
        MonoDataTableStatus(value: state.name, label: state.label, tone: state.tone),
    ],
  ),
  MonoDataTableColumn.amount(
    id: 'total',
    header: 'Total',
    value: (order) => MonoDataTableAmount(order.amounts.total, currency),
    sortable: sortable,
  ),
];

/// All the orders, with the search, the filter, the sort, the pages, and the actions on the selected rows.
class _Orders extends StatefulWidget {
  const _Orders(this.shop);

  final Shop shop;

  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  Set<String> _selected = {};

  void _send(Set<String> ids) {
    final orders = [
      for (final order in widget.shop.openOrders)
        if (ids.contains(order.id)) order,
    ];
    widget.shop.update(() {
      for (final order in orders) {
        order.state = OrderState.sent;
      }
    });
    setState(() => _selected = {});
    MonoToasts.of(context).show(
      title: switch (orders) {
        [] => 'These orders are not open',
        [final order] => '${order.id} is sent',
        _ => '${orders.length} orders are sent',
      },
    );
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Orders',
    text: 'All the orders of the last 180 days.',
    children: [
      MonoDataTable<Order>(
        label: 'Orders',
        rows: widget.shop.orders,
        rowId: _idOf,
        columns: _columns(sortable: true),
        searchLabel: 'Search the orders',
        searchPlaceholder: 'Customer or number',
        empty: const MonoDataTableMessage(title: 'No orders', text: 'A new order shows here.'),
        onRowOpen: (order) => openOrder(context, widget.shop, order, backTo: 'Orders'),
        selected: _selected,
        onSelectedChanged: (selected) => setState(() => _selected = selected),
        bulkActions: [
          MonoDataTableBulkAction(label: 'Mark as sent', icon: const MonoIcon(MonoIcons.truck), onSelected: _send),
        ],
        rowActions: (order) => MonoDataTableRowActions(
          items: [
            if (order.state.isOpen) MonoMenuItem(label: 'Mark as sent', onSelected: () => _send({order.id})),
            MonoMenuItem(
              label: 'Copy the number',
              onSelected: () {
                Clipboard.setData(ClipboardData(text: order.id));
                MonoToasts.of(context).show(title: '${order.id} is copied');
              },
            ),
          ],
        ),
        pageSizes: const [10, 25, 50],
        maxHeight: double.infinity,
      ),
    ],
  );
}

/// The products with their sales. A press opens the form of the product.
class _Products extends StatelessWidget {
  const _Products(this.shop);

  final Shop shop;

  void _edit(BuildContext context, Product? product) =>
      MonoAppShell.openDetail<void>(context, (_) => EditProductScreen(shop, product: product, backTo: 'Products'));

  @override
  Widget build(BuildContext context) {
    final sold = <Product, int>{};
    for (final line in shop.sold(30).expand((order) => order.amounts.lines)) {
      sold.update(line.product, (count) => count + line.count, ifAbsent: () => line.count);
    }
    return _Page(
      title: 'Products',
      text: 'A product that is not active does not show in the shop.',
      actions: [
        MonoButton(
          variant: MonoButtonVariant.primary,
          startIcon: const MonoIcon(MonoIcons.plus),
          onPressed: () => _edit(context, null),
          child: const Text('New product'),
        ),
      ],
      children: [
        MonoList(
          flush: true,
          label: 'Products',
          children: [
            for (final product in shop.products)
              MonoListRow.link(
                start: ProductThumbnail(product.photo),
                title: product.name,
                text: '${sold[product] ?? 0} sold in 30 days',
                value: price(context, product.price),
                badge: product.isActive
                    ? const MonoBadge('Active', tone: MonoTone.success)
                    : const MonoBadge('Not active'),
                onPressed: () => _edit(context, product),
              ),
          ],
        ),
      ],
    );
  }
}

/// The next payout with its calculation, and the ones before it.
class _Payouts extends StatelessWidget {
  const _Payouts(this.shop);

  final Shop shop;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    final next = shop.payout(0);
    String days(Payout payout) => '${formats.dayMonth(payout.from)} to ${formats.dayMonth(payout.to)}';
    return _Page(
      title: 'Payouts',
      text: 'Each Wednesday, you get the money for the orders of the week before.',
      children: [
        MonoCard(
          children: [
            MonoCardStat(
              label: 'Next payout',
              headingLevel: 2,
              value: price(context, next.sales - next.fee),
              period: 'on ${formats.date(next.date)}',
            ),
            MonoKeyValueList(
              items: [
                MonoKeyValueItem('Sales, ${days(next)}', price(context, next.sales), numeric: true),
                MonoKeyValueItem('Fee of ${formats.percent(0.03)}', price(context, -next.fee), numeric: true),
                MonoKeyValueItem('Payout', price(context, next.sales - next.fee), numeric: true, strong: true),
              ],
            ),
          ],
        ),
        const MonoHeading('Paid', level: 2, size: MonoTextSize.title3),
        MonoKeyValueList(
          items: [
            for (final payout in [for (var week = 1; week <= 6; week++) shop.payout(week)])
              MonoKeyValueItem(formats.date(payout.date), price(context, payout.sales - payout.fee), numeric: true),
          ],
        ),
      ],
    );
  }
}

/// The options of the shop. Each switch operates immediately.
class _Settings extends StatelessWidget {
  const _Settings(this.shop);

  final Shop shop;

  Widget _delivery(Delivery delivery, String label, String help) => MonoSwitch(
    label: label,
    help: help,
    value: shop.deliveries.contains(delivery),
    onChanged: (isOn) => shop.update(() => isOn ? shop.deliveries.add(delivery) : shop.deliveries.remove(delivery)),
  );

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Settings',
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.mono.space.fieldGap,
        children: [
          _delivery(Delivery.pickup, 'Pickup at the shop', 'Customers can collect their order.'),
          _delivery(Delivery.express, 'Express delivery', 'The parcel arrives on the next day.'),
          MonoSwitch(
            label: 'Email for each new order',
            help: 'We send it to the owner of the shop.',
            value: shop.sendsEmail,
            onChanged: (isOn) => shop.update(() => shop.sendsEmail = isOn),
          ),
        ],
      ),
    ],
  );
}
