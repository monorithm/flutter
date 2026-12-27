import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'order.dart';
import 'product.dart';
import 'screen_parts.dart';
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        // A new key gives each destination its own scroll position.
        child: MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: KeyedSubtree(
            key: ValueKey(_index),
            child: switch (_index) {
              0 => const _Discover(),
              1 => const _Explore(),
              3 => const _Orders(),
              _ => const _Overview(),
            },
          ),
        ),
      ),
      MonoTabBar(
        label: 'Main',
        currentIndex: _index,
        onSelected: _select,
        destinations: const [
          MonoDestination(label: 'Discover', icon: MonoIcon(MonoIcons.home)),
          MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
          MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
          MonoDestination(label: 'My page', icon: MonoIcon(MonoIcons.user)),
        ],
      ),
    ],
  );
}

/// Opens an order.
void _openOrder(BuildContext context, Order order, String backTo) =>
    Navigator.push(context, MonoPageRoute<void>(builder: (_) => OrderScreen(order, backTo: backTo)));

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

  /// The orders with a notification, and the ones that the user read.
  static final List<Order> _news = orders.take(4).toList();
  final Set<String> _read = {_news.last.number};
  final DateTime _start = DateTime.now();

  List<MonoNotificationGroup> get _notifications => [
    MonoNotificationGroup(
      label: 'New',
      items: [
        for (final (index, order) in _news.indexed)
          MonoNotification(
            id: order.number,
            title: order.state == OrderState.problem
                ? 'The payment of ${order.customer} did not go through'
                : 'New order of ${order.customer}',
            text: '${order.number} \u00b7 ${price(context, order.total)}',
            time: _start.subtract(Duration(minutes: 4 + 17 * index)),
            unread: !_read.contains(order.number),
            tone: order.state == OrderState.problem ? MonoNotificationTone.danger : MonoNotificationTone.neutral,
            icon: MonoIcon(order.state == OrderState.problem ? MonoIcons.warning : MonoIcons.receipt),
          ),
      ],
    ),
  ];

  void _openNotification(MonoNotification item) {
    setState(() => _read.add(item.id));
    _openOrder(context, _news.firstWhere((order) => order.number == item.id), 'Overview');
  }

  void _switchShop() => showMonoSheet<void>(
    context: context,
    title: 'Switch shop',
    builder: (context) => MonoRadioGroup<String>(
      label: 'Shop',
      initialValue: shopName,
      onChanged: (_) => Navigator.pop(context),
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

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final formats = MonoFormats.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.account(
          switcher: MonoAppBarSwitcher(name: shopName, onPressed: _switchShop),
          end: [
            MonoNotificationBell(
              groups: _notifications,
              onOpen: _openNotification,
              onMarkRead: (item) => setState(() => _read.add(item.id)),
              onMarkAllRead: () => setState(() => _read.addAll([for (final order in _news) order.number])),
            ),
          ],
        ),
        Expanded(
          child: ScreenBody(
            gap: mono.space.x4,
            children: [
              const MonoHeading('Overview', level: 1),
              MonoSegmentedControl<_Period>(
                label: 'Period',
                block: true,
                value: _period,
                onChanged: (value) => setState(() => _period = value),
                segments: [for (final period in _Period.values) MonoSegment(value: period, label: period.label)],
              ),
              MonoCardGrid(
                children: [
                  for (final stat in _period.stats)
                    MonoCard(
                      children: [
                        MonoCardStat(
                          label: stat.label,
                          level: 2,
                          value: stat.count > 0 ? formats.number(stat.count) : price(context, stat.cents),
                          change: formats.percent(stat.change, plusSign: true),
                          period: _period.text,
                        ),
                      ],
                    ),
                  MonoCard(
                    children: [MonoCardStat(label: 'Next payout', level: 2, value: price(context, 324000))],
                  ),
                ],
              ),
              Row(
                children: [
                  const Expanded(child: MonoHeading('Orders to send', level: 2, size: MonoTextSize.title3)),
                  MonoTextLink('View all', onPressed: () {}),
                ],
              ),
              orderList(context, orders.take(3), backTo: 'Overview'),
            ],
          ),
        ),
      ],
    );
  }
}

MonoList orderList(BuildContext context, Iterable<Order> orders, {required String backTo}) => MonoList(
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

class _Orders extends StatelessWidget {
  const _Orders();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonoAppBar.primary(
        title: 'Orders',
        end: [
          MonoIconButton(label: 'Search orders', icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
          MonoIconButton(label: 'Filter orders', icon: const MonoIcon(MonoIcons.filter), onPressed: () {}),
        ],
      ),
      Expanded(
        child: ScreenBody(children: [orderList(context, orders, backTo: 'Orders')]),
      ),
    ],
  );
}

class _Explore extends StatelessWidget {
  const _Explore();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonoAppBar.primary(title: 'Explore'),
      Expanded(
        child: Center(
          child: MonoEmptyState(
            icon: MonoIcon(MonoIcons.explore),
            title: 'No shops near you',
            text: 'New shops show here when they open.',
          ),
        ),
      ),
    ],
  );
}

/// The products in a grid. A press opens the page of the product.
class _Discover extends StatelessWidget {
  const _Discover();

  void _open(BuildContext context, Product product) => Navigator.push(
    context,
    MonoPageRoute<void>(
      builder: (context) => ProductScreen(
        product,
        backTo: 'Discover',
        onBuy: () => Navigator.push(
          context,
          MonoPageRoute<void>(
            fullscreenDialog: true,
            builder: (context) => SignInScreen(
              product: product,
              onSignedIn: (context) => Navigator.popUntil(context, (route) => route.isFirst),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.primary(
          title: 'Discover',
          end: [MonoIconButton(label: 'Cart', icon: const MonoIcon(MonoIcons.bag), onPressed: () {})],
        ),
        Expanded(
          child: ScreenBody(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.max(0.0, (constraints.maxWidth - mono.space.x3) / 2);
                  return Wrap(
                    spacing: mono.space.x3,
                    runSpacing: mono.space.x5,
                    children: [
                      for (final product in Product.values)
                        SizedBox(
                          width: width,
                          child: MonoCard.link(
                            semanticLabel: '${product.title}, ${price(context, product.price)}',
                            onPressed: () => _open(context, product),
                            children: [
                              MonoCardMedia(child: ProductImage(product)),
                              MonoCardBody(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    MonoText(product.title),
                                    MonoText(
                                      price(context, product.price),
                                      color: MonoTextColor.secondary,
                                      tabular: true,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
