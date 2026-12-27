import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

MonoComboboxOption<String> _topic(String path, String label, {String? locked}) => MonoComboboxOption(
  value: '$path/$label',
  label: label,
  path: path,
  enabled: locked == null,
  disabledReason: locked,
);

final _topics = [
  _topic('Luggage and bags', 'Shopping totes'),
  _topic('Luggage and bags', 'Backpacks'),
  _topic('Luggage and bags', 'Messenger bags'),
  _topic('Clothing > Accessories', 'Handbags'),
  _topic('Clothing > Accessories', 'Wallets'),
  _topic('Clothing', 'Dresses', locked: 'Approval needed'),
  _topic('Clothing', 'Shirts and tops', locked: 'Approval needed'),
  _topic('Home and garden > Decor', 'Baskets'),
  _topic('Home and garden > Decor', 'Wall art'),
  _topic('Furniture', 'Caf\u00e9 tables'),
  _topic('Furniture', 'Chairs'),
  _topic('Hobbies > Arts and crafts', 'Craft supplies'),
];

const _names = [
  'Accra', 'Bogot\u00e1', 'Cairo', 'Hanoi', 'Lima', 'Lisbon', 'Nairobi', 'Osaka', 'Oslo', 'Porto', 'Quito', 'Seoul', //
  'Zurich',
];

final _cities = [for (final name in _names) MonoComboboxOption(value: name.toLowerCase(), label: name)];

/// A search on a server: it answers after 1.2 s. The query "error" fails.
Future<List<MonoComboboxOption<String>>> _search(String query, Future<void> cancelled) async {
  await Future<void>.delayed(const Duration(milliseconds: 1200)); // ignore-rule: The time of a sample server.
  if (query.toLowerCase().startsWith('error')) throw Exception('No connection');
  return _cities.where((city) => city.label.toLowerCase().contains(query.toLowerCase())).toList();
}

final page = GalleryPage(
  title: 'Combobox',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'A hierarchy, with locked options',
        children: [
          _Column([
            MonoCombobox(
              label: 'Category',
              options: _topics,
              placeholder: 'Search the categories',
              help: 'Try bag, cafe, or clothing',
              name: 'category',
            ),
            MonoCombobox(
              label: 'Category, with a value',
              options: _topics,
              initialValue: 'Luggage and bags/Shopping totes',
              optional: true,
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'A list with no path',
        children: [
          _Column([MonoCombobox(label: 'City', options: _cities, placeholder: 'Search the cities')]),
        ],
      ),
      GallerySection(
        title: 'Suggestions before the user types',
        children: [
          _Column([
            MonoCombobox(
              label: 'Category',
              options: _topics,
              suggestions: [
                MonoComboboxGroup(label: 'Recent', options: _topics.sublist(0, 1)),
                MonoComboboxGroup(label: 'From your items', options: _topics.sublist(7, 8)),
              ],
              placeholder: 'Search the categories',
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'A search on a server',
        children: [
          _Column([
            MonoCombobox(
              label: 'City',
              onSearch: _search,
              suggestions: [MonoComboboxGroup(label: 'Recent', options: _cities.sublist(0, 2))],
              help: 'Write error to see the error',
              placeholder: 'Search the cities',
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Error and disabled',
        children: [
          _Column([
            MonoCombobox(
              label: 'Category',
              options: _topics,
              error: 'Select a category',
              placeholder: 'Search the categories',
            ),
            MonoCombobox(
              label: 'Category',
              options: _topics,
              initialValue: 'Furniture/Chairs',
              enabled: false,
              disabledReason: 'An order uses this category',
            ),
          ]),
        ],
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
