import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Menu', group: GalleryGroup.actions, builder: (context) => const _Page());

final _items = [
  MonoMenuItem(label: 'Edit', icon: const MonoIcon(MonoIcons.edit), shortcut: 'E', onSelected: () {}),
  MonoMenuItem(label: 'Duplicate', icon: const MonoIcon(MonoIcons.copy), shortcut: 'D', onSelected: () {}),
  const MonoMenuItem(
    label: 'Share link',
    icon: MonoIcon(MonoIcons.share),
    onSelected: null,
    disabledReason: 'Publish the item first',
  ),
];
final _groups = [
  MonoMenuGroup(label: 'Item', items: _items),
  MonoMenuGroup(
    label: 'View',
    items: [
      MonoMenuItem(label: 'Open in a new tab', onSelected: () {}),
      MonoMenuItem(label: 'Show the history', onSelected: () {}),
    ],
  ),
];
final _remove = MonoMenuItem(label: 'Delete item', icon: const MonoIcon(MonoIcons.delete), onSelected: () {});

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  String _size = 'medium';

  static const _sizes = [
    MonoMenuChoice(value: 'all', label: 'All sizes'),
    MonoMenuChoice(value: 'small', label: 'Small'),
    MonoMenuChoice(value: 'medium', label: 'Medium'),
    MonoMenuChoice(value: 'large', label: 'Large', enabled: false, disabledReason: 'No large items in stock'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'At the trigger',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              MonoMenu(
                label: 'Item actions',
                items: _items,
                destructive: _remove,
                container: MonoOverlayContainer.popover,
                builder: (context, menu) =>
                    MonoIconButton(label: 'Item actions', icon: const MonoIcon(MonoIcons.more), onPressed: menu.toggle),
              ),
              MonoMenu(
                label: 'Groups',
                groups: _groups,
                destructive: _remove,
                container: MonoOverlayContainer.popover,
                builder: (context, menu) =>
                    MonoButton(variant: MonoButtonVariant.outline, onPressed: menu.toggle, child: const Text('Groups')),
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Action sheet',
        children: [
          MonoMenu(
            label: 'Actions in a sheet',
            groups: _groups,
            destructive: _remove,
            container: MonoOverlayContainer.sheet,
            builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Actions in a sheet')),
          ),
        ],
      ),
      GallerySection(
        title: 'By the width of the window',
        children: [
          MonoMenu(
            label: 'Automatic',
            items: _items,
            builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Automatic')),
          ),
        ],
      ),
      GallerySection(
        title: 'A different trigger',
        children: [
          MonoMenu(
            label: 'Size',
            groups: [
              MonoMenuChoiceGroup(items: _sizes, value: _size, onChanged: (size) => setState(() => _size = size)),
            ],
            builder: (context, menu) => MonoChip.menu(
              label: 'Size',
              value: _size == 'all' ? null : _sizes.firstWhere((item) => item.value == _size).label,
              expanded: menu.isOpen,
              onPressed: menu.toggle,
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoMenu(
            label: 'Actions',
            items: _items,
            builder: (context, menu) =>
                const MonoButton(onPressed: null, disabledReason: 'Select an item first', child: Text('Actions')),
          ),
        ],
      ),
    ],
  );
}
