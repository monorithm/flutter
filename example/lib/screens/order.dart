import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'shop.dart';
import 'shop_parts.dart';

/// Opens an order in the destination of [context].
void openOrder(BuildContext context, Shop shop, Order order, {required String backTo}) =>
    MonoAppShell.openDetail<void>(context, (_) => OrderScreen(shop, order, backTo: backTo));

/// One order: its state, its products, and its amounts. The button makes the next step.
class OrderScreen extends StatelessWidget {
  const OrderScreen(this.shop, this.order, {super.key, this.backTo});

  final Shop shop;
  final Order order;
  final String? backTo;

  bool get _isPickup => order.amounts.delivery == Delivery.pickup;

  /// Gives the order a new state and goes back. The toast can undo it.
  void _finish(BuildContext context, OrderState state, String result) {
    final before = order.state;
    shop.update(() => order.state = state);
    MonoToasts.of(context).show(
      title: '${order.id} $result',
      action: MonoToastAction(label: 'Undo', onPressed: () => shop.update(() => order.state = before)),
    );
    Navigator.pop(context);
  }

  Future<void> _cancel(BuildContext context) async {
    final cancels = await showMonoDialog(
      context: context,
      title: 'Cancel this order?',
      description: '${order.customer} gets ${price(context, order.amounts.total)} back.',
      confirmLabel: 'Cancel the order',
      cancelLabel: 'Keep the order',
      variant: MonoDialogVariant.destructive,
    );
    if (cancels && context.mounted) _finish(context, OrderState.canceled, 'is canceled');
  }

  @override
  Widget build(BuildContext context) => MonoPageBody(
    appBar: MonoAppBar.detail(title: order.id, backTo: backTo),
    actionBar: order.state.isOpen
        ? MonoActionBar(
            primary: MonoButton(
              variant: MonoButtonVariant.primary,
              onPressed: () => _isPickup
                  ? _finish(context, OrderState.delivered, 'is collected')
                  : _finish(context, OrderState.sent, 'is sent'),
              child: Text(
                _isPickup
                    ? 'Mark as collected'
                    : order.state == OrderState.problem
                    ? 'Send it again'
                    : 'Mark as sent',
              ),
            ),
            secondary: [
              MonoButton(
                variant: MonoButtonVariant.ghost,
                onPressed: () => _cancel(context),
                child: const Text('Cancel the order'),
              ),
            ],
          )
        : null,
    maxWidth: context.mono.size.formMaxWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x5,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: context.mono.space.x3,
          runSpacing: context.mono.space.x2,
          children: [
            MonoIdentityLine(name: order.customer),
            MonoBadge(order.state.label, tone: order.state.tone),
          ],
        ),
        if (order.state == OrderState.problem)
          const MonoAlert(
            tone: MonoTone.danger,
            title: 'The parcel came back',
            text: 'The number of the house was missing. The customer sent the correct address.',
          ),
        _steps(context),
        const MonoHeading('Products', level: 2, size: MonoTextSize.title3),
        ProductLines(order.amounts.lines),
        AmountList(order.amounts),
      ],
    ),
  );

  Widget _steps(BuildContext context) {
    final formats = MonoFormats.of(context);
    final now = DateTime.now();
    final steps = [
      ('Order placed', Duration.zero),
      ('Paid', const Duration(minutes: 2)),
      if (order.state == OrderState.canceled)
        ('Canceled', const Duration(hours: 5))
      else if (_isPickup) ...[
        ('Ready for pickup', const Duration(hours: 3)),
        ('Collected', const Duration(days: 2)),
      ] else ...[
        (order.state == OrderState.problem ? 'Delivery problem' : 'Sent', const Duration(hours: 9)),
        ('Delivered', const Duration(days: 3)),
      ],
    ];
    final current = switch (order.state) {
      OrderState.paid => 1,
      OrderState.delivered => 3,
      _ => 2,
    };
    String date(int index, DateTime time) => index <= current
        ? formats.dateTime(time.isAfter(now) ? now : time)
        : 'Expected ${formats.dayMonth(time.isAfter(now) ? time : now)}';
    return MonoTimeline(
      label: 'State of the order',
      current: current,
      steps: [
        for (final (index, (label, after)) in steps.indexed)
          MonoTimelineStep(label: label, date: date(index, order.placed.add(after))),
      ],
    );
  }
}

/// The rows of some orders, in line with the heading above them.
class OrderRows extends StatelessWidget {
  const OrderRows(this.shop, this.orders, {super.key, required this.backTo});

  final Shop shop;
  final Iterable<Order> orders;
  final String backTo;

  @override
  Widget build(BuildContext context) => MonoList(
    flush: true,
    label: 'Orders',
    children: [
      for (final order in orders)
        MonoListRow.link(
          start: MonoAvatar(name: order.customer, decorative: true),
          title: order.customer,
          text: '${order.id} \u00b7 ${order.items}',
          code: true,
          value: price(context, order.amounts.total),
          badge: MonoBadge(order.state.label, tone: order.state.tone),
          onPressed: () => openOrder(context, shop, order, backTo: backTo),
        ),
    ],
  );
}

/// The search for an order, with its button. A dashboard can add its own [commands].
class OrderSearch extends StatelessWidget {
  const OrderSearch(this.shop, {super.key, required this.backTo, this.commands = const []});

  final Shop shop;
  final String backTo;
  final List<MonoCommandGroup> commands;

  @override
  Widget build(BuildContext context) => MonoCommandMenu(
    label: 'Search the orders',
    placeholder: 'Customer or number',
    groups: [
      MonoCommandGroup(
        label: 'Orders',
        commands: [
          for (final order in shop.orders.take(30))
            MonoCommand(
              id: order.id,
              label: order.customer,
              icon: const MonoIcon(MonoIcons.receipt),
              detail: order.id,
              keywords: [order.state.label],
              onSelected: () => openOrder(context, shop, order, backTo: backTo),
            ),
        ],
      ),
      ...commands,
    ],
    builder: (context, controller) =>
        MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: controller.open),
  );
}
