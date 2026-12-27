import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'cart.dart';
import 'edit_product.dart';
import 'order.dart';
import 'product.dart';
import 'product_photo.dart';
import 'shop.dart';
import 'shop_parts.dart';

/// The home of a phone app for a shop: the user buys in Discover and sells in My page.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen(this.shop, {super.key});

  final Shop shop;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final List<Shop> _shops = [widget.shop, Shop('Sample studio', 9)];
  late Shop _shop = widget.shop;
  int _index = 4;
  Period _period = Period.month;

  /// The orders whose notification the user read.
  final Set<String> _read = {};

  // The open list stays when a different window gives a different header.
  final GlobalKey _bell = GlobalKey();

  Future<void> _switchShop() async {
    final shop = await showMonoSheet<Shop>(
      context: context,
      title: 'Switch shop',
      builder: (context) => MonoRadioGroup<Shop>(
        label: 'Shop',
        labelHidden: true,
        variant: MonoRadioGroupVariant.cards,
        value: _shop,
        onChanged: (value) => Navigator.pop(context, value),
        options: [
          for (final (index, shop) in _shops.indexed)
            MonoRadioGroupOption(
              value: shop,
              label: shop.name,
              description: index == 0 ? 'You are the owner' : 'You are a member',
            ),
        ],
      ),
      footerBuilder: (context) => MonoButton(
        block: true,
        onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
        child: const Text('Leave the demo'),
      ),
    );
    if (shop != null && mounted) setState(() => _shop = shop);
  }

  Future<void> _create() async {
    final page = await showMonoSheet<WidgetBuilder>(
      context: context,
      title: 'Create',
      builder: (context) => MonoList(
        flush: true,
        label: 'Create',
        children: [
          MonoListRow.button(
            start: const MonoIcon(MonoIcons.bag),
            title: 'Product',
            text: 'With a photo, a price, and a description',
            onPressed: () => Navigator.pop<WidgetBuilder>(context, (_) => EditProductScreen(_shop)),
          ),
          MonoListRow.button(
            start: const MonoIcon(MonoIcons.coupon),
            title: 'Discount code',
            text: 'For the cart of your customers',
            onPressed: () => Navigator.pop<WidgetBuilder>(context, (_) => _DiscountScreen(_shop)),
          ),
        ],
      ),
    );
    if (page == null || !mounted) return;
    await Navigator.push(context, MonoPageRoute<void>(builder: page));
  }

  Widget _phoneHeader(BuildContext context, int index) => switch (index) {
    0 => MonoAppBar.primary(title: 'Discover', end: [CartButton(_shop)]),
    1 => MonoAppBar.primary(title: 'Explore', end: [CartButton(_shop)]),
    3 => MonoAppBar.primary(
      title: 'Orders',
      end: [OrderSearch(_shop, backTo: 'Orders')],
    ),
    _ => MonoAppBar.account(
      switcher: MonoAppBarSwitcher(name: _shop.name, onPressed: _switchShop),
      end: [_notifications(context)],
    ),
  };

  /// The bell with a notification for each new order. [context] is a place in the shell.
  Widget _notifications(BuildContext context) {
    final news = _shop.orders.take(4).toList();
    return MonoNotificationBell(
      key: _bell,
      groups: [
        MonoNotificationGroup(
          label: 'New',
          items: [
            for (final order in news)
              MonoNotification(
                id: order.id,
                title: order.state == OrderState.problem
                    ? 'The parcel for ${order.customer} came back'
                    : 'New order of ${order.customer}',
                text: '${order.id} \u00b7 ${price(context, order.amounts.total)}',
                time: order.placed,
                unread: !_read.contains(order.id) && order != news.last,
                tone: order.state == OrderState.problem ? MonoNotificationTone.danger : MonoNotificationTone.neutral,
                icon: MonoIcon(order.state == OrderState.problem ? MonoIcons.warning : MonoIcons.receipt),
              ),
          ],
        ),
      ],
      onOpen: (item) {
        setState(() => _read.add(item.id));
        openOrder(context, _shop, news.firstWhere((order) => order.id == item.id), backTo: 'Overview');
      },
      onMarkRead: (item) => setState(() => _read.add(item.id)),
      onMarkAllRead: () => setState(() => _read.addAll([for (final order in news) order.id])),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _shop,
    builder: (context, _) => MonoAppShell(
      label: 'Main',
      groups: [
        MonoDestinationGroup(
          destinations: [
            const MonoDestination(label: 'Discover', icon: MonoIcon(MonoIcons.home)),
            const MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
            const MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
            MonoDestination(label: 'Orders', icon: const MonoIcon(MonoIcons.receipt), count: _shop.openOrders.length),
            const MonoDestination(label: 'My page', icon: MonoIcon(MonoIcons.user)),
          ],
        ),
      ],
      currentIndex: _index,
      onSelected: (index) => index == 2 ? _create() : setState(() => _index = index),
      header: MonoAppBar.header(
        start: const MonoAppShellToggle(),
        end: [
          CartButton(_shop),
          Builder(builder: _notifications),
          MonoAvatarButton(name: userName, semanticLabel: '$userName, switch shop', onPressed: _switchShop),
        ],
        child: Text(_shop.name),
      ),
      phoneHeaderBuilder: _phoneHeader,
      builder: (context, index) => switch (index) {
        0 => _Discover(_shop),
        1 => MonoPageBody(
          child: _Parts([const MonoPageHead(title: 'Explore', text: 'New videos of the shop.'), PostGrid(_shop)]),
        ),
        3 => _Orders(_shop),
        _ => MonoPageBody(
          child: _Parts([
            MonoPageHead(
              title: 'Overview',
              actions: [PeriodControl(value: _period, onChanged: (value) => setState(() => _period = value))],
            ),
            NumberCards(_shop, _period),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: context.mono.space.x3,
              children: [
                const MonoHeading('Open orders', level: 2, size: MonoTextSize.title3),
                MonoTextLink('View all', onPressed: () => setState(() => _index = 3)),
              ],
            ),
            OrderRows(
              _shop,
              _shop.openOrders.take(MonoWindow.of(context).layout == MonoLayout.phone ? 3 : 8),
              backTo: 'Overview',
            ),
          ]),
        ),
      },
    ),
  );
}

/// The parts of a page, one below the other.
class _Parts extends StatelessWidget {
  const _Parts(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x4, children: children);
}

/// The products in a grid. A press opens the page of the product.
class _Discover extends StatelessWidget {
  const _Discover(this.shop);

  final Shop shop;

  @override
  Widget build(BuildContext context) => MonoPageBody(
    child: _Parts([
      const MonoPageHead(title: 'Discover', text: 'Handmade things for your home.'),
      MonoCardGrid(
        columns: 4,
        minWidth: 140,
        children: [
          for (final product in shop.products)
            if (product.isActive)
              MonoCard.link(
                semanticLabel: '${product.name}, ${price(context, product.price)}',
                onPressed: () =>
                    MonoAppShell.openDetail<void>(context, (_) => ProductScreen(shop, product, backTo: 'Discover')),
                children: [
                  MonoCardMedia(
                    child: ProductImage(product.photo, alt: '', radius: MonoImageFrameRadius.none, tag: product),
                  ),
                  MonoCardBody(
                    // The name of the card has these two texts.
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MonoText(product.name),
                          MonoText(price(context, product.price), color: MonoTextColor.secondary, tabular: true),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        ],
      ),
    ]),
  );
}

/// The orders of the last 30 days, with a filter for their state.
class _Orders extends StatefulWidget {
  const _Orders(this.shop);

  final Shop shop;

  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  OrderState? _state;

  @override
  Widget build(BuildContext context) {
    final orders = [
      for (final order in widget.shop.orders.take(30))
        if (_state == null || order.state == _state) order,
    ];
    return MonoPageBody(
      child: _Parts([
        const MonoPageHead(title: 'Orders', text: 'The last 30 orders.'),
        MonoChipGroup(
          label: 'State of the orders',
          children: [
            for (final state in [null, ...OrderState.values])
              MonoChip(
                label: state?.label ?? 'All',
                pressed: _state == state,
                onChanged: (_) => setState(() => _state = state),
              ),
          ],
        ),
        if (orders.isEmpty)
          MonoEmptyState(
            icon: const MonoIcon(MonoIcons.receipt),
            title: 'No orders',
            text: 'No order has this state.',
            action: MonoEmptyStateAction(label: 'Show all orders', onPressed: () => setState(() => _state = null)),
          )
        else
          OrderRows(widget.shop, orders, backTo: 'Orders'),
      ]),
    );
  }
}

/// The form of a new discount code. The cart of the demo accepts it.
class _DiscountScreen extends StatelessWidget {
  const _DiscountScreen(this.shop);

  final Shop shop;

  @override
  Widget build(BuildContext context) => MonoPageBody(
    appBar: const MonoAppBar.detail(title: 'New discount code'),
    maxWidth: context.mono.size.formMaxWidth,
    scrolls: false,
    child: MonoForm(
      submitLabel: 'Create the code',
      padding: EdgeInsets.only(top: context.mono.space.x4),
      onSubmit: (data) {
        final code = (data['code']! as String).trim().toUpperCase(), percent = data['percent']! as int;
        shop.update(() => shop.codes[code] = percent);
        MonoToasts.of(context).show(title: '$code is active', text: '$percent% off all products');
        Navigator.pop(context);
        return null;
      },
      children: [
        MonoTextField(
          label: 'Code',
          type: MonoTextFieldType.code,
          name: 'code',
          help: 'The customer enters it in the cart.',
          isRequired: true,
          validator: MonoValidators.notEmpty('Enter a code'),
        ),
        const MonoStepper<int>(
          label: 'Discount in percent',
          name: 'percent',
          min: 5,
          max: 50,
          step: 5,
          initialValue: 10,
        ),
      ],
    ),
  );
}
