import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'shop.dart';
import 'shop_parts.dart';

/// Opens the cart of the user. The dot tells that it has products.
class CartButton extends StatelessWidget {
  const CartButton(this.shop, {super.key});

  final Shop shop;

  Future<void> _open(BuildContext context) async {
    final amounts = await showMonoSheet<Amounts>(context: context, builder: (_) => _CartSheet(shop));
    if (amounts == null || !context.mounted) return;
    if (await buy(context, shop, amounts)) shop.update(shop.cart.clear);
  }

  @override
  Widget build(BuildContext context) => MonoIconButton(
    label: 'Cart',
    icon: const MonoIcon(MonoIcons.bag),
    badge: shop.cart.isEmpty
        ? null
        : switch (Amounts(shop.cart).count) {
            1 => '1 product',
            final count => '$count products',
          },
    onPressed: () => _open(context),
  );
}

class _CartSheet extends StatefulWidget {
  const _CartSheet(this.shop);

  final Shop shop;

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  Delivery _delivery = Delivery.standard;
  String _code = '';

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    if (shop.cart.isEmpty) {
      return const MonoSheet(
        title: 'Cart',
        child: MonoEmptyState(
          icon: MonoIcon(MonoIcons.bag),
          title: 'Your cart is empty',
          text: 'Open a product and add it to the cart.',
        ),
      );
    }
    final amounts = Amounts(List.of(shop.cart), delivery: _delivery, percentOff: shop.codes[_code] ?? 0);
    return MonoSheet(
      title: 'Cart',
      count: amounts.count,
      footer: MonoActionBar(
        layout: MonoActionBarLayout.stack,
        primary: MonoButton(
          variant: MonoButtonVariant.primary,
          onPressed: () => Navigator.pop(context, amounts),
          child: Text('Buy now \u00b7 ${price(context, amounts.total)}'),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.mono.space.x5,
        children: [
          ProductLines(shop.cart, onRemove: (line) => setState(() => shop.update(() => shop.cart.remove(line)))),
          MonoTextField(
            label: 'Discount code',
            type: MonoTextFieldType.code,
            optional: true,
            help: 'The code ${shop.codes.keys.first} is for this demo.',
            onChanged: (value) => setState(() => _code = value.trim().toUpperCase()),
          ),
          DeliveryRow(shop, value: _delivery, onChanged: (value) => setState(() => _delivery = value)),
          AmountList(amounts),
        ],
      ),
    );
  }
}
