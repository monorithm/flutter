import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Multi-combobox', group: GalleryGroup.inputs, builder: (context) => const _Samples());

const _names = [
  'North',
  'North east',
  'East',
  'South east',
  'South',
  'South west',
  'West',
  'North west',
  'Center',
  'Coast',
  'Islands',
  'Lake district',
  'Upper valley',
  'Lower valley',
];

final _regions = [for (final name in _names) MonoComboboxOption(value: name.toLowerCase(), label: name)];
final _limited = [
  for (final option in _regions)
    option.value == 'islands'
        ? const MonoComboboxOption(
            value: 'islands',
            label: 'Islands',
            enabled: false,
            disabledReason: 'Approval needed',
          )
        : option,
];

class _Samples extends StatelessWidget {
  const _Samples();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'States',
        children: [
          GalleryFields([
            MonoMultiCombobox(
              label: 'Delivery regions',
              options: _limited,
              placeholder: 'Search the regions',
              help: 'Select each region that you deliver to',
              name: 'regions',
            ),
            MonoMultiCombobox(
              label: 'Delivery regions, two values',
              options: _regions,
              initialValue: const ['north', 'coast'],
              optional: true,
            ),
            MonoMultiCombobox(
              label: 'Delivery regions, five values',
              options: _regions,
              initialValue: const ['north', 'coast', 'lake district', 'upper valley', 'east'],
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Error and disabled',
        children: [
          GalleryFields([
            MonoMultiCombobox(
              label: 'Delivery regions',
              options: _regions,
              placeholder: 'Search the regions',
              error: 'Select one region or more',
            ),
            MonoMultiCombobox(
              label: 'Delivery regions',
              options: _regions,
              initialValue: const ['north', 'coast', 'west', 'east'],
              enabled: false,
              disabledReason: 'Finish the open orders first',
            ),
          ]),
        ],
      ),
    ],
  );
}
