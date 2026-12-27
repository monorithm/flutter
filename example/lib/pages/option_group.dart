import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _sizes = [
  MonoOptionGroupOption(value: 's', label: 'Small'),
  MonoOptionGroupOption(value: 'm', label: 'Medium'),
  MonoOptionGroupOption(value: 'l', label: 'Large'),
  MonoOptionGroupOption(value: 'xl', label: 'Extra large', enabled: false, disabledReason: 'Not in stock'),
];
const _guests = [
  MonoOptionGroupOption(value: 1, label: '1'),
  MonoOptionGroupOption(value: 2, label: '2'),
  MonoOptionGroupOption(value: 3, label: '3'),
  MonoOptionGroupOption(value: 4, label: '4'),
  MonoOptionGroupOption(value: 5, label: '5+'),
];

final page = GalleryPage(
  title: 'Option group',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(
        title: 'An option that is not available',
        children: [
          MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 'm', help: 'Extra large is not in stock.'),
        ],
      ),
      const GallerySection(
        title: 'No selection, with an error',
        children: [
          _Guests(),
          MonoOptionGroup(
            label: 'Size',
            options: _sizes,
            initialValue: 'm',
            error: 'This size is not in stock now. Select a different size.',
          ),
        ],
      ),
      const GallerySection(
        title: 'Disabled',
        children: [
          MonoOptionGroup(
            label: 'Size',
            options: _sizes,
            initialValue: 'm',
            enabled: false,
            disabledReason: 'Select a color first.',
          ),
        ],
      ),
      const GallerySection(
        title: 'The selected option is not available',
        children: [
          MonoOptionGroup(label: 'Size', options: _sizes, initialValue: 'xl', help: 'Extra large is not in stock now.'),
        ],
      ),
      GallerySection(
        title: 'Many options in a narrow box',
        children: [
          SizedBox(
            width: 240,
            child: Column(
              spacing: context.mono.space.x4,
              children: [
                MonoOptionGroup(
                  label: 'Nights',
                  initialValue: 3,
                  help: 'The minimum is 1 night.',
                  options: [
                    for (final count in [1, 2, 3, 5, 7, 10, 14, 21])
                      MonoOptionGroupOption(value: count, label: count == 1 ? '1 night' : '$count nights'),
                  ],
                ),
                const MonoOptionGroup(
                  label: 'Beds',
                  initialValue: 'sofa',
                  options: [
                    MonoOptionGroupOption(value: 'sofa', label: 'Two single beds and one sofa bed in the living room'),
                    MonoOptionGroupOption(value: 'double', label: 'One double bed'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      const GallerySection(
        title: 'Right-to-left',
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: MonoOptionGroup(
              label: '\u0627\u0644\u0645\u0642\u0627\u0633',
              optional: true,
              optionalLabel: '(\u0627\u062e\u062a\u064a\u0627\u0631\u064a)',
              initialValue: 's',
              options: [
                MonoOptionGroupOption(value: 's', label: '\u0635\u063a\u064a\u0631'),
                MonoOptionGroupOption(value: 'm', label: '\u0645\u062a\u0648\u0633\u0637'),
                MonoOptionGroupOption(value: 'l', label: '\u0643\u0628\u064a\u0631'),
                MonoOptionGroupOption(
                  value: 'xl',
                  label: '\u0643\u0628\u064a\u0631 \u062c\u062f\u064b\u0627',
                  enabled: false,
                  disabledReason: '\u063a\u064a\u0631 \u0645\u062a\u0648\u0641\u0631',
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  ),
);

class _Guests extends StatefulWidget {
  const _Guests();

  @override
  State<_Guests> createState() => _GuestsState();
}

class _GuestsState extends State<_Guests> {
  int? _count;

  @override
  Widget build(BuildContext context) => MonoOptionGroup(
    label: 'Guests',
    isRequired: true,
    options: _guests,
    value: _count,
    error: _count == null ? 'Select the number of guests.' : null,
    onChanged: (count) => setState(() => _count = count),
  );
}
