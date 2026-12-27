import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'List row', group: GalleryGroup.display, builder: (context) => const _Page());

const _orders = [
  (name: 'Sam Rivera', text: '#1048 \u00b7 2 items', total: 'EUR 48.00', badge: MonoBadge('Paid', tone: MonoTone.info)),
  (
    name: 'Alex Kim',
    text: '#1043 \u00b7 1 item',
    total: 'EUR 15.00',
    badge: MonoBadge('Ready for pickup', tone: MonoTone.highlight),
  ),
  (
    name: 'Robin Lee',
    text: '#1041 \u00b7 2 items',
    total: 'EUR 1,240.50',
    badge: MonoBadge('Delivery problem', tone: MonoTone.danger),
  ),
];
const _sequences = ['Newest first', 'Oldest first', 'Largest total'];

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int _sequence = 0;
  final Set<String> _sent = {};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'The rows of a list',
        children: [
          MonoList(
            label: 'Orders to send',
            children: [
              for (final order in _orders)
                if (!_sent.contains(order.name))
                  MonoListRow.link(
                    key: ValueKey(order.name),
                    start: MonoAvatar(name: order.name, decorative: true),
                    title: order.name,
                    text: order.text,
                    code: true,
                    value: order.total,
                    badge: order.badge,
                    onPressed: () => setState(() => _sent.add(order.name)),
                  ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'One row that stands alone',
        children: [
          MonoListRow.button(
            variant: MonoListRowVariant.outline,
            start: const MonoIcon(MonoIcons.truck),
            title: 'Delivery to your address',
            text: 'EUR 4.90 \u00b7 1 to 2 days',
            onPressed: () {},
          ),
          const MonoListRow.button(
            variant: MonoListRowVariant.outline,
            start: MonoIcon(MonoIcons.truck),
            title: 'Delivery to a pickup point',
            text: 'Not available for this order',
            onPressed: null,
            disabledReason: 'The order is too large for a pickup point',
          ),
        ],
      ),
      GallerySection(
        title: 'A row with a value',
        children: [
          MonoListRow.button(
            variant: MonoListRowVariant.outline,
            title: 'Sequence',
            value: _sequences[_sequence],
            onPressed: () => setState(() => _sequence = (_sequence + 1) % _sequences.length),
          ),
        ],
      ),
      GallerySection(
        title: 'Long texts',
        children: [
          MonoList(
            label: 'Members',
            children: [
              MonoListRow.button(
                start: const MonoIcon(MonoIcons.user),
                title: 'A member with a long name that does not fit on one line',
                text: 'The second line can also be long, and it goes to the next line too',
                value: 'EUR 12,480.00',
                onPressed: () {},
              ),
              MonoListRow.button(
                start: const MonoIcon(MonoIcons.user),
                title: 'Robin Lee',
                chevron: true,
                onPressed: () {},
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
