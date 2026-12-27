import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _options = [
  MonoSelectOption(value: 'home', label: 'Home'),
  MonoSelectOption(value: 'garden', label: 'Garden', description: 'Plants, tools, and furniture'),
  MonoSelectOption(value: 'office', label: 'Office'),
  MonoSelectOption(
    value: 'sport',
    label: 'Sport',
    enabled: false,
    disabledReason: 'Not available in your area at this time',
  ),
];

const _languages = [
  MonoSelectOption(value: Locale('en'), label: 'English'),
  MonoSelectOption(value: Locale('de'), label: 'Deutsch', locale: Locale('de')),
  MonoSelectOption(value: Locale('fr'), label: 'Fran\u00e7ais', locale: Locale('fr')),
  MonoSelectOption(value: Locale('ja'), label: '\u65e5\u672c\u8a9e', locale: Locale('ja')),
];

final page = GalleryPage(
  title: 'Select',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'States',
        children: [
          _Column([
            MonoSelect(
              label: 'Category',
              options: _options,
              placeholder: 'Select a category',
              help: 'It sets the page of the item',
            ),
            MonoSelect(label: 'Category, with a value', options: _options, initialValue: 'garden', optional: true),
            MonoSelect(
              label: 'Category, with an error',
              options: _options,
              placeholder: 'Select a category',
              error: 'The category is necessary for the search. Select one.',
            ),
            MonoSelect(
              label: 'Category, disabled',
              options: _options,
              initialValue: 'home',
              enabled: false,
              disabledReason: 'You cannot change the category after the first sale',
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Sizes',
        children: [
          _Column([
            MonoSelect(label: 'Small', options: _options, size: MonoSelectSize.sm, initialValue: 'office'),
            MonoSelect(label: 'Medium', options: _options, initialValue: 'office'),
            MonoSelect(label: 'Large', options: _options, size: MonoSelectSize.lg, initialValue: 'office'),
          ]),
        ],
      ),
      GallerySection(
        title: 'Names in different languages',
        children: [MonoSelect(label: 'Language', options: _languages, initialValue: Locale('ja'))],
      ),
    ],
  ),
);

class _Column extends StatelessWidget {
  const _Column(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x5, children: children);
}
