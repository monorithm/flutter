import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Accordion',
  group: GalleryGroup.display,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'One at a time',
        children: [
          MonoAccordion(initialValue: {'materials'}, sections: _product),
        ],
      ),
      GallerySection(
        title: 'More than one',
        children: [
          MonoAccordion(multiple: true, initialValue: {'language', 'profile'}, sections: _options),
        ],
      ),
      GallerySection(
        title: 'Long texts',
        children: [
          MonoAccordion(initialValue: {'long'}, sections: _long),
        ],
      ),
    ],
  ),
);

const _product = [
  MonoAccordionSection(
    value: 'materials',
    title: 'Materials and care',
    summary: 'Cotton, washable',
    content: Text(
      'Wash the shirt at 30 degrees with similar colors. Do not put it in a dryer. Iron it on the inner side.',
    ),
  ),
  MonoAccordionSection(
    value: 'delivery',
    title: 'Delivery',
    summary: 'Two to four days',
    content: Text('We send each package on the next work day. You get a message when it is on its way.'),
  ),
  MonoAccordionSection(
    value: 'sizes',
    title: 'Sizes',
    summary: 'From S to XL',
    content: Text('The shirt has a regular fit. If you are between two sizes, select the larger size.'),
  ),
  MonoAccordionSection(
    value: 'returns',
    title: 'Returns',
    summary: '30 days',
    content: Text('You can send an item back in 30 days. The item must be clean and in its package.'),
  ),
];

const _options = [
  MonoAccordionSection(
    value: 'language',
    title: 'Language and region',
    content: Text('The language of the menus, and the format of the dates and the numbers.'),
  ),
  MonoAccordionSection(value: 'profile', title: 'Profile', content: _Profile()),
  MonoAccordionSection(
    value: 'about',
    title: 'About this app',
    content: Text('The version, the licenses, and the contact address.'),
  ),
];

const _long = [
  MonoAccordionSection(
    value: 'long',
    title: 'A long title that does not fit on one line of a narrow column, thus it goes to a second line',
    summary: 'A long summary goes to more lines too. The header becomes higher, and no text is cut.',
    content: Text('The chevron stays at the center of the header.'),
  ),
  MonoAccordionSection(value: 'short', title: 'A short title', content: Text('A section with no summary.')),
];

class _Profile extends StatelessWidget {
  const _Profile();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const MonoTextField(label: 'Display name', initialValue: 'Sample user'),
      SizedBox(height: context.mono.space.x4),
      MonoButton(onPressed: () {}, child: const Text('Save')),
    ],
  );
}
