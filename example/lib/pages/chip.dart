import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Chip', group: GalleryGroup.actions, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final List<String> _colors = [
    'Blue',
    'Dark green',
    'Red',
    'A color with a long name that goes to a second line in a narrow field',
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(
        title: 'Filters',
        children: [
          MonoChipGroup(
            label: 'Filters',
            clearLabel: 'Clear filters',
            children: [
              MonoChip(label: 'On sale', initialPressed: true),
              MonoChip(label: 'In stock'),
              MonoChip(label: 'New'),
              MonoChip(label: 'Archived', enabled: false, disabledReason: 'No item has this filter'),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Menus',
        children: [
          Wrap(
            spacing: context.mono.space.x3,
            runSpacing: context.mono.space.x3,
            children: [
              MonoChip.menu(label: 'Size', onPressed: () {}),
              MonoChip.menu(label: 'Size', value: 'Medium', onPressed: () {}),
              MonoChip.menu(label: 'Size', value: 'Medium', expanded: true, onPressed: () {}),
              const MonoChip.menu(label: 'Size', disabledReason: 'Select a category first', onPressed: null),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Input chips',
        children: [
          MonoChipGroup(
            label: 'Colors',
            children: [
              for (final color in _colors)
                MonoChip.input(
                  key: ValueKey(color),
                  label: color,
                  onRemove: () => setState(() => _colors.remove(color)),
                ),
              MonoChip.input(
                label: 'White',
                enabled: false,
                disabledReason: 'The list always has this color',
                onRemove: () {},
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
