import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'screen_parts.dart';
import 'shop.dart';

/// One order: its customer, its steps, and its amounts.
class OrderScreen extends StatelessWidget {
  const OrderScreen(this.order, {super.key, this.backTo});

  final Order order;
  final String? backTo;

  Future<void> _cancel(BuildContext context) async {
    final cancels = await showMonoDialog(
      context: context,
      title: 'Cancel this order?',
      description: '${order.customer} gets ${price(context, order.total)} back. You cannot undo this.',
      confirmLabel: 'Cancel the order',
      cancelLabel: 'Keep the order',
      variant: MonoDialogVariant.destructive,
    );
    if (cancels && context.mounted) _close(context, '${order.number} is canceled');
  }

  void _close(BuildContext context, String result) {
    MonoToasts.of(context).show(title: result);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.detail(title: order.number, backTo: backTo),
        Expanded(
          child: ScreenBody(
            bar: MonoActionBar(
              primary: MonoButton(
                variant: MonoButtonVariant.primary,
                size: MonoButtonSize.lg,
                onPressed: () => _close(context, '${order.number} is marked as sent'),
                child: const Text('Mark as sent'),
              ),
              secondary: [
                MonoButton(
                  variant: MonoButtonVariant.ghost,
                  size: MonoButtonSize.lg,
                  onPressed: () => _cancel(context),
                  child: const Text('Cancel the order'),
                ),
              ],
            ),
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
              const MonoHeading('Status', level: 2, size: MonoTextSize.title3),
              const MonoTimeline(
                label: 'Status of the order',
                current: 2,
                steps: [
                  MonoTimelineStep(label: 'Order placed', date: '24 Dec, 09:12'),
                  MonoTimelineStep(label: 'Paid', date: '24 Dec, 09:14'),
                  MonoTimelineStep(label: 'Ready to send', date: 'Today'),
                  MonoTimelineStep(label: 'Delivered', date: 'Expected 30 Dec'),
                ],
              ),
              const MonoHeading('Amounts', level: 2, size: MonoTextSize.title3),
              MonoKeyValueList(
                items: [
                  MonoKeyValueItem('Products', price(context, order.total - deliveryPrice ~/ 4), numeric: true),
                  MonoKeyValueItem('Delivery', price(context, deliveryPrice ~/ 4), numeric: true),
                  MonoKeyValueItem('Total', price(context, order.total), numeric: true, strong: true),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
