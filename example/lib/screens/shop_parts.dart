import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'comments.dart';
import 'product_photo.dart';
import 'shop.dart';
import 'sign_in.dart';

/// The text of an amount in cents.
String price(BuildContext context, int cents) => MonoFormats.of(context).moneyMinor(cents, currency);

/// The text of a large amount, with no cents.
String roundPrice(BuildContext context, int cents) =>
    MonoFormats.of(context).money((cents / 100).round(), currency, decimals: 0);

/// Copies a link and tells it. A real app opens the share sheet of the platform.
void share(BuildContext context, String path) {
  Clipboard.setData(ClipboardData(text: 'https://shop.example/$path'));
  MonoToasts.of(context).show(title: 'The link is copied');
}

/// Places the order. A user who is not signed in signs in first. True: the order is placed.
Future<bool> buy(BuildContext context, Shop shop, Amounts amounts) async {
  if (!shop.isSignedIn) {
    final isSignedIn = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MonoPageRoute(fullscreenDialog: true, builder: (_) => SignInScreen(order: amounts)));
    if (isSignedIn != true || !context.mounted) return false;
    shop.isSignedIn = true;
  }
  final order = shop.place(amounts);
  MonoToasts.of(context)
      .show(title: 'Order ${order.id} is placed', text: '${order.items}, ${price(context, amounts.total)}');
  return true;
}

/// The amounts of a cart or of an order, with their total.
class AmountList extends StatelessWidget {
  const AmountList(this.amounts, {super.key});

  final Amounts amounts;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    return MonoKeyValueList(
      items: [
        MonoKeyValueItem('Products', price(context, amounts.products), numeric: true),
        if (amounts.percentOff > 0)
          MonoKeyValueItem(
            'Discount of ${formats.percent(amounts.percentOff / 100)}',
            price(context, -amounts.discount),
            numeric: true,
          ),
        MonoKeyValueItem(
          'Delivery',
          amounts.delivery.cost == 0 ? 'Free' : price(context, amounts.delivery.cost),
          numeric: true,
        ),
        MonoKeyValueItem('Total', price(context, amounts.total), numeric: true, strong: true),
      ],
    );
  }
}

/// The products of a cart or of an order.
class ProductLines extends StatelessWidget {
  const ProductLines(this.lines, {super.key, this.onRemove});

  final List<OrderLine> lines;
  final ValueChanged<OrderLine>? onRemove;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Column(
      spacing: mono.space.x3,
      children: [
        for (final line in lines)
          Row(
            spacing: mono.space.x3,
            children: [
              ProductThumbnail(line.product.photo),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MonoText(line.product.name),
                    MonoText(
                      [?line.size, '${line.count} \u00d7 ${price(context, line.price)}'].join(' \u00b7 '),
                      size: MonoTextSize.small,
                      color: MonoTextColor.muted,
                      tabular: true,
                    ),
                  ],
                ),
              ),
              MonoText(price(context, line.amount), tabular: true),
              if (onRemove case final onRemove?)
                MonoIconButton(
                  label: 'Remove ${line.product.name}',
                  icon: const MonoIcon(MonoIcons.delete),
                  onPressed: () => onRemove(line),
                ),
            ],
          ),
      ],
    );
  }
}

/// The delivery with its cost. A press opens the other ways to get the order.
class DeliveryRow extends StatelessWidget {
  const DeliveryRow(this.shop, {super.key, required this.value, required this.onChanged});

  final Shop shop;
  final Delivery value;
  final ValueChanged<Delivery> onChanged;

  Future<void> _select(BuildContext context) async {
    final delivery = await showMonoSheet<Delivery>(
      context: context,
      title: 'Delivery',
      builder: (context) => MonoRadioGroup<Delivery>(
        variant: MonoRadioGroupVariant.cards,
        label: 'Delivery',
        labelHidden: true,
        value: value,
        onChanged: (value) => Navigator.pop(context, value),
        options: [
          for (final delivery in Delivery.values.where(shop.deliveries.contains))
            MonoRadioGroupOption(
              value: delivery,
              label: delivery.label,
              description: delivery.time,
              detail: _cost(context, delivery),
            ),
        ],
      ),
    );
    if (delivery != null) onChanged(delivery);
  }

  static String _cost(BuildContext context, Delivery delivery) =>
      delivery.cost == 0 ? 'Free' : price(context, delivery.cost);

  @override
  Widget build(BuildContext context) => MonoListRow.button(
    variant: MonoListRowVariant.outline,
    start: MonoIcon(value == Delivery.pickup ? MonoIcons.store : MonoIcons.truck),
    title: value.label,
    text: '${_cost(context, value)} \u00b7 ${value.time}',
    onPressed: () => _select(context),
  );
}

/// The posts of the shop. A press opens the video.
class PostGrid extends StatelessWidget {
  const PostGrid(this.shop, {super.key});

  final Shop shop;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    return MonoCardGrid(
      columns: 4,
      minWidth: 140,
      children: [
        for (final (index, post) in shop.posts.indexed)
          MonoCard.link(
            semanticLabel: 'Video of the ${post.product.name.toLowerCase()}',
            onPressed: () => Navigator.of(
              context,
              rootNavigator: true,
            ).push(MonoPageRoute<void>(builder: (_) => CommentsScreen(shop, initialIndex: index))),
            children: [
              MonoCardMedia(
                badge: '0:12',
                child: ProductImage(
                  post.product.photo,
                  alt: '',
                  ratio: MonoImageFrameRatio.portrait,
                  radius: MonoImageFrameRadius.none,
                ),
              ),
              MonoCardBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MonoText(post.product.name),
                    MonoText(
                      '${formats.compact(post.likes)} likes',
                      size: MonoTextSize.small,
                      color: MonoTextColor.muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// The days of the numbers on a dashboard.
enum Period {
  week(7),
  month(30),
  quarter(90);

  const Period(this.days);

  final int days;

  String get label => '${days}d';
}

/// The control for the days of the numbers.
class PeriodControl extends StatelessWidget {
  const PeriodControl({super.key, required this.value, required this.onChanged});

  final Period value;
  final ValueChanged<Period> onChanged;

  @override
  Widget build(BuildContext context) => MonoSegmentedControl<Period>(
    label: 'Period',
    value: value,
    onChanged: onChanged,
    segments: [for (final period in Period.values) MonoSegment(value: period, label: period.label)],
  );
}

/// The three numbers of a period, and the next payout.
class NumberCards extends StatelessWidget {
  const NumberCards(this.shop, this.period, {super.key});

  final Shop shop;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    final now = shop.numbers(period.days), before = shop.numbers(period.days, before: period.days);
    final payout = shop.payout(0);
    return MonoCardGrid(
      columns: 4,
      minWidth: 140,
      children: [
        for (final (label, value, number, numberBefore) in [
          ('Sales', roundPrice(context, now.sales), now.sales, before.sales),
          ('Orders', formats.number(now.orders), now.orders, before.orders),
          ('Average order', roundPrice(context, now.average), now.average, before.average),
        ])
          MonoCard(
            children: [
              MonoCrossFade(
                id: period,
                child: MonoCardStat(
                  label: label,
                  headingLevel: 2,
                  value: value,
                  change: formats.percent(number / numberBefore - 1, decimals: 0, plusSign: true),
                  period: 'in ${period.days} days',
                ),
              ),
            ],
          ),
        MonoCard(
          children: [
            MonoCardStat(
              label: 'Next payout',
              headingLevel: 2,
              value: roundPrice(context, payout.sales - payout.fee),
              period: 'on ${formats.dayMonth(payout.date)}',
            ),
          ],
        ),
      ],
    );
  }
}
