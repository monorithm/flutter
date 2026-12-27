import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Key-value list', group: GalleryGroup.display, builder: (context) => const _Page());

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(
        title: 'One order',
        children: [
          MonoKeyValueList(
            items: [
              MonoKeyValueItem('Customer', 'Alex Kim'),
              MonoKeyValueItem('Delivery', 'Courier'),
              MonoKeyValueItem.widget('Status', MonoBadge('Shipped', tone: MonoTone.highlight)),
              MonoKeyValueItem('Note', null),
              MonoKeyValueItem('Address', '12 Long Street, the second floor, the door on the left side'),
              MonoKeyValueItem('Total', '120.00', numeric: true, strong: true),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A person and a link as values',
        children: [
          MonoKeyValueList(
            items: [
              const MonoKeyValueItem.widget(
                'Customer',
                MonoIdentityLine(name: 'Alex Kim', variant: MonoIdentityLineVariant.inline),
              ),
              MonoKeyValueItem.widget('Parcel', MonoTextLink('PX 1048', size: MonoTextSize.small, onPressed: () {})),
              MonoKeyValueItem.widget(
                'Return',
                MonoTextLink(
                  'How to send an order back, and who pays for the delivery',
                  size: MonoTextSize.small,
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
