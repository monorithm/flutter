import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

final page = GalleryPage(title: 'Card', group: GalleryGroup.display, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int _count = 0;

  MonoCard _storage({bool loading = false}) => MonoCard(
    loading: loading,
    children: [
      MonoCardHeader(
        title: 'Storage',
        headingLevel: 3,
        actions: [MonoIconButton(label: 'Storage actions', icon: const MonoIcon(MonoIcons.more), onPressed: () {})],
      ),
      const MonoCardBody(child: Text('You use 12 GB of 50 GB.')),
      MonoCardFooter(
        children: [MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text('Get more storage'))],
      ),
    ],
  );

  List<Widget> _cards({bool loading = false}) => [
    _storage(loading: loading),
    MonoCard(
      loading: loading,
      children: const [
        MonoCardStat(label: 'Visits', headingLevel: 3, value: '18,420', change: '+12%', period: 'in the last 30 days'),
      ],
    ),
    MonoCard(
      loading: loading,
      children: const [
        MonoCardStat(
          label: 'New accounts',
          headingLevel: 3,
          value: '1,204',
          trend: MonoChartSparkline(
            label: 'New accounts increased from 31 to 52 a day in the last 30 days',
            values: [31, 34, 30, 38, 41, 39, 44, 43, 48, 52],
          ),
          change: '+9%',
          period: 'in the last 30 days',
        ),
      ],
    ),
    MonoCard(
      loading: loading,
      children: [
        MonoChart(
          title: 'Visits each month',
          headingLevel: 3,
          variant: MonoChartVariant.bar,
          categories: MonoChartCategories.dates([for (var month = 1; month <= 6; month++) DateTime(2026, month)]),
          categoryLabel: 'Month',
          unit: 'visits',
          series: const [
            MonoChartSeries(label: 'Visits', values: [7800, 12600, 9700, 15500, 16450, 18420]),
          ],
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Static',
        children: [MonoCardGrid(columns: 1, children: _cards())],
      ),
      const GallerySection(
        title: 'Two columns, and one column for a large text',
        children: [
          MonoCardGrid(
            children: [
              MonoCard(
                children: [
                  MonoCardStat(label: 'Sales', headingLevel: 3, value: r'-$1,240', change: '-8%', period: 'this week'),
                ],
              ),
              MonoCard(
                children: [
                  MonoCardStat(label: 'Orders', headingLevel: 3, value: '64', change: '+3%', period: 'this week'),
                ],
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'As many columns as the grid has space for, with a list',
        children: [
          MonoCardGrid(
            minWidth: 220,
            children: [
              MonoCard(
                children: [
                  const MonoCardHeader(title: 'Orders', headingLevel: 3),
                  MonoList(
                    label: 'Orders',
                    flush: true,
                    children: [
                      for (final name in const ['Sam Rivera', 'Alex Kim'])
                        MonoListRow.link(key: ValueKey(name), title: name, onPressed: () {}),
                    ],
                  ),
                ],
              ),
              _storage(),
              const MonoCard(
                children: [MonoCardStat(label: 'Visits', headingLevel: 3, value: '18,420')],
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Interactive',
        children: [
          MonoCard.link(
            size: MonoCardSize.lg,
            onPressed: () {},
            children: const [
              MonoCardHeader(title: 'A link to a page', headingLevel: 3),
              MonoCardBody(child: Text('The full card is the target.')),
            ],
          ),
          MonoCard.button(
            size: MonoCardSize.lg,
            onPressed: () => setState(() => _count++),
            children: [
              const MonoCardHeader(title: 'A button', headingLevel: 3),
              MonoCardBody(child: Text('Pressed $_count times.')),
            ],
          ),
          const MonoCard.button(
            size: MonoCardSize.lg,
            onPressed: null,
            disabledReason: 'The item is not available',
            children: [
              MonoCardHeader(title: 'Disabled', headingLevel: 3),
              MonoCardBody(child: Text('The item is not available.')),
            ],
          ),
        ],
      ),
      const GallerySection(
        title: 'With a photo',
        children: [
          _Item(title: 'Sample item', counter: 'Photo 1 of 4', price: 'EUR 48.00', stock: 'In stock', inStock: true),
          _Item(title: 'An item with one photo', badge: 'New', price: 'EUR 32.00', stock: 'Sold out'),
        ],
      ),
      GallerySection(title: 'Loading: one card', children: [_storage(loading: true)]),
      GallerySection(
        title: 'Loading: a group of cards',
        children: [
          // One skeleton around the group: it has the one status text, and the cards show none.
          MonoSkeleton(
            label: 'Loading',
            loading: true,
            shapes: MonoCardGrid(columns: 1, children: _cards(loading: true)),
          ),
        ],
      ),
    ],
  );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.title,
    this.counter,
    this.badge,
    required this.price,
    required this.stock,
    this.inStock = false,
  });

  final String title;
  final String? counter;
  final String? badge;
  final String price;
  final String stock;
  final bool inStock;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 256,
    child: MonoCard.link(
      onPressed: () {},
      children: [
        MonoCardMedia(
          counter: counter,
          badge: badge,
          child: const AspectRatio(
            aspectRatio: 1,
            child: Image(image: SampleImage(2), fit: BoxFit.cover, semanticLabel: 'A landscape'),
          ),
        ),
        MonoCardHeader(title: title, headingLevel: 3),
        MonoCardBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MonoText('Sample shop'),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  MonoText(price, color: MonoTextColor.strong, strong: true, tabular: true),
                  MonoBadge(stock, tone: inStock ? MonoTone.success : MonoTone.neutral),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
