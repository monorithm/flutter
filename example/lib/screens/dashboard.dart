import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'order.dart';
import 'product.dart';
import 'shop.dart';
import 'sign_in.dart';

/// The home of a seller on a phone: five destinations, with the overview of the shop first.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _index = 4;
  String _shop = shopName;

  /// The orders with a notification, and the ones that the user read.
  static final List<Order> _news = orders.take(4).toList();
  final Set<String> _read = {_news.last.number};
  final DateTime _start = DateTime.now();

  // The open list stays when a different window gives a different header.
  final GlobalKey _bell = GlobalKey();

  void _select(int index) {
    if (index == 2) return _create();
    setState(() => _index = index);
  }

  void _create() => showMonoSheet<void>(
    context: context,
    title: 'Create',
    builder: (context) => MonoList(
      label: 'Create',
      children: [
        for (final (icon, title) in const [
          (MonoIcons.bag, 'Product'),
          (MonoIcons.coupon, 'Discount'),
          (MonoIcons.receipt, 'Invoice'),
        ])
          MonoListRow.button(start: MonoIcon(icon), title: title, onPressed: () => Navigator.pop(context)),
      ],
    ),
  );

  void _switchShop() => showMonoSheet<void>(
    context: context,
    title: 'Switch shop',
    builder: (context) => MonoRadioGroup<String>(
      label: 'Shop',
      initialValue: _shop,
      onChanged: (value) {
        if (value != null) setState(() => _shop = value);
        Navigator.pop(context);
      },
      options: const [
        MonoRadioGroupOption(value: shopName, label: shopName, description: 'You are the owner.'),
        MonoRadioGroupOption(value: 'Second shop', label: 'Second shop', description: 'You are a member.'),
      ],
    ),
    footerBuilder: (context) => MonoButton(
      block: true,
      onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
      child: const Text('Leave the demo'),
    ),
  );

  Widget _phoneHeader(BuildContext context, int index) => switch (index) {
    0 => MonoAppBar.primary(
      title: 'Discover',
      end: [MonoIconButton(label: 'Cart', icon: const MonoIcon(MonoIcons.bag), onPressed: () {})],
    ),
    1 => const MonoAppBar.primary(title: 'Explore'),
    3 => MonoAppBar.primary(
      title: 'Orders',
      end: [MonoIconButton(label: 'Search orders', icon: const MonoIcon(MonoIcons.search), onPressed: () {})],
    ),
    _ => MonoAppBar.account(
      switcher: MonoAppBarSwitcher(name: _shop, onPressed: _switchShop),
      end: [_notifications(context)],
    ),
  };

  /// The bell with its list. [context] is a place in the shell.
  Widget _notifications(BuildContext context) => MonoNotificationBell(
    key: _bell,
    groups: [
      MonoNotificationGroup(
        label: 'New',
        items: [
          for (final (index, order) in _news.indexed)
            MonoNotification(
              id: order.number,
              title: order.state == OrderState.problem
                  ? 'The delivery to ${order.customer} has a problem'
                  : 'New order of ${order.customer}',
              text: '${order.number} \u00b7 ${price(context, order.total)}',
              time: _start.subtract(Duration(minutes: 4 + 17 * index)),
              unread: !_read.contains(order.number),
              tone: order.state == OrderState.problem ? MonoNotificationTone.danger : MonoNotificationTone.neutral,
              icon: MonoIcon(order.state == OrderState.problem ? MonoIcons.warning : MonoIcons.receipt),
            ),
        ],
      ),
    ],
    onOpen: (item) {
      setState(() => _read.add(item.id));
      _openOrder(context, _news.firstWhere((order) => order.number == item.id), 'Overview');
    },
    onMarkRead: (item) => setState(() => _read.add(item.id)),
    onMarkAllRead: () => setState(() => _read.addAll([for (final order in _news) order.number])),
  );

  @override
  Widget build(BuildContext context) => MonoAppShell(
    label: 'Main',
    groups: const [
      MonoDestinationGroup(
        destinations: [
          MonoDestination(label: 'Discover', icon: MonoIcon(MonoIcons.home)),
          MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
          MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
          MonoDestination(label: 'My page', icon: MonoIcon(MonoIcons.user)),
        ],
      ),
    ],
    currentIndex: _index,
    onSelected: _select,
    header: MonoAppBar.header(
      start: const MonoAppShellToggle(),
      end: [
        Builder(builder: _notifications),
        MonoAvatarButton(name: 'Sam Rivera', onPressed: _switchShop),
      ],
      child: Text(_shop),
    ),
    phoneHeaderBuilder: _phoneHeader,
    builder: (context, index) => switch (index) {
      0 => const _Discover(),
      1 => const _Explore(),
      3 => const _Orders(),
      _ => const _Overview(),
    },
  );
}

/// Opens an order.
void _openOrder(BuildContext context, Order order, String backTo) =>
    MonoAppShell.openDetail<void>(context, (_) => OrderScreen(order, backTo: backTo));

/// The period of the numbers.
enum _Period {
  week('7d', 'in the last 7 days', [
    (label: 'Sales', cents: 421000, count: 0, change: 0.06),
    (label: 'Orders', cents: 0, count: 21, change: 0.17),
    (label: 'Average order', cents: 20000, count: 0, change: -0.02),
  ]),
  month('30d', 'in the last 30 days', [
    (label: 'Sales', cents: 1842000, count: 0, change: 0.12),
    (label: 'Orders', cents: 0, count: 86, change: 0.1),
    (label: 'Average order', cents: 21400, count: 0, change: -0.03),
  ]),
  quarter('QTD', 'in this quarter', [
    (label: 'Sales', cents: 3176000, count: 0, change: 0.18),
    (label: 'Orders', cents: 0, count: 149, change: 0.16),
    (label: 'Average order', cents: 21300, count: 0, change: 0.01),
  ]);

  const _Period(this.label, this.text, this.stats);

  final String label;
  final String text;
  final List<({String label, int cents, int count, double change})> stats;
}

class _Overview extends StatefulWidget {
  const _Overview();

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  _Period _period = _Period.month;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final formats = MonoFormats.of(context);
    return MonoPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: mono.space.x4,
        children: [
          MonoPageHead(
            title: 'Overview',
            actions: [
              MonoSegmentedControl<_Period>(
                label: 'Period',
                value: _period,
                onChanged: (value) => setState(() => _period = value),
                segments: [for (final period in _Period.values) MonoSegment(value: period, label: period.label)],
              ),
            ],
          ),
          MonoCardGrid(
            columns: 4,
            minWidth: 140,
            children: [
              for (final stat in _period.stats)
                MonoCard(
                  children: [
                    MonoCrossFade(
                      id: _period,
                      child: MonoCardStat(
                        label: stat.label,
                        headingLevel: 2,
                        value: stat.count > 0 ? formats.number(stat.count) : price(context, stat.cents),
                        change: formats.percent(stat.change, plusSign: true),
                        period: _period.text,
                      ),
                    ),
                  ],
                ),
              MonoCard(
                children: [MonoCardStat(label: 'Next payout', headingLevel: 2, value: price(context, 324000))],
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: context.mono.space.x3,
            children: [
              const MonoHeading('Orders to send', level: 2, size: MonoTextSize.title3),
              MonoTextLink('View all', onPressed: () {}),
            ],
          ),
          orderList(context, orders.take(3), backTo: 'Overview'),
        ],
      ),
    );
  }
}

MonoList orderList(BuildContext context, Iterable<Order> orders, {required String backTo}) => MonoList(
  // The rows are in line with the heading above them.
  flush: true,
  label: 'Orders',
  children: [
    for (final order in orders)
      MonoListRow.link(
        start: MonoAvatar(name: order.customer, decorative: true),
        title: order.customer,
        text: '${order.number} \u00b7 ${order.items}',
        code: true,
        value: price(context, order.total),
        badge: MonoBadge(order.state.label, tone: order.state.tone),
        onPressed: () => _openOrder(context, order, backTo),
      ),
  ],
);

class _Orders extends StatefulWidget {
  const _Orders();

  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  static const _all = 'all';

  String _state = _all;

  @override
  Widget build(BuildContext context) => MonoPageBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MonoPageHead(title: 'Orders'),
        Padding(
          padding: EdgeInsets.only(bottom: context.mono.space.x3),
          child: MonoMenu(
            label: 'State of the orders',
            groups: [
              MonoMenuChoiceGroup(
                value: _state,
                onChanged: (value) => setState(() => _state = value),
                items: [
                  const MonoMenuChoice(value: _all, label: 'All orders'),
                  for (final state in OrderState.values) MonoMenuChoice(value: state.name, label: state.label),
                ],
              ),
            ],
            builder: (context, controller) => MonoChipGroup(
              label: 'Filters',
              children: [
                MonoChip.menu(
                  label: 'State',
                  value: OrderState.values.asNameMap()[_state]?.label,
                  expanded: controller.isOpen,
                  onPressed: controller.toggle,
                ),
              ],
            ),
          ),
        ),
        orderList(context, [
          for (final order in orders)
            if (_state == _all || order.state.name == _state) order,
        ], backTo: 'Orders'),
      ],
    ),
  );
}

class _Explore extends StatelessWidget {
  const _Explore();

  @override
  Widget build(BuildContext context) => const MonoPageBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoPageHead(title: 'Explore'),
        MonoEmptyState(
          icon: MonoIcon(MonoIcons.explore),
          title: 'No shops near you',
          text: 'New shops show here when they open.',
        ),
      ],
    ),
  );
}

/// The products in a grid. A press opens the page of the product.
class _Discover extends StatelessWidget {
  const _Discover();

  void _open(BuildContext context, Product product) => MonoAppShell.openDetail<void>(
    context,
    (context) => ProductScreen(product, backTo: 'Discover', onBuy: () => _buy(context, product)),
  );

  void _buy(BuildContext context, Product product) {
    final page = ModalRoute.of(context);
    Navigator.push(
      context,
      MonoPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => SignInScreen(
          product: product,
          onSignedIn: (context) {
            MonoToasts.of(context).show(title: 'You are signed in');
            Navigator.popUntil(context, (route) => route == page);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MonoPageBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MonoPageHead(title: 'Discover'),
        MonoCardGrid(
          columns: 4,
          minWidth: 140,
          children: [
            for (final product in Product.values)
              MonoCard.link(
                semanticLabel: '${product.title}, ${price(context, product.price)}',
                onPressed: () => _open(context, product),
                children: [
                  MonoCardMedia(child: ProductImage(product, radius: MonoImageFrameRadius.none)),
                  MonoCardBody(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MonoText(product.title),
                        MonoText(price(context, product.price), color: MonoTextColor.secondary, tabular: true),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}
