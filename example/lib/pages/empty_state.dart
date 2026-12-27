import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Empty state', group: GalleryGroup.display, builder: (context) => const _Page());

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'With an icon and an action',
        children: [
          MonoEmptyState(
            icon: const MonoIcon(MonoIcons.receipt),
            title: 'No orders at this time',
            text: 'When a customer orders an item, the order shows here.',
            action: MonoEmptyStateAction(
              label: 'Add an item',
              startIcon: const MonoIcon(MonoIcons.plus),
              onPressed: () {},
            ),
          ),
        ],
      ),
      const GallerySection(
        title: 'With no action',
        children: [
          MonoEmptyState(
            icon: MonoIcon(MonoIcons.search),
            title: 'No results',
            text: 'No item has this name. Look for a different word.',
          ),
        ],
      ),
      GallerySection(
        title: 'With no icon',
        children: [
          MonoEmptyState(
            title: 'No messages',
            text: 'When a person writes to you, the message shows here.',
            action: MonoEmptyStateAction(label: 'Write a message', onPressed: () {}),
          ),
        ],
      ),
    ],
  );
}
