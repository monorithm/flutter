import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Breadcrumb',
  group: GalleryGroup.navigation,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'The area and the page',
        children: [
          MonoBreadcrumb(
            items: [
              MonoBreadcrumbItem('Sales', icon: const MonoIcon(MonoIcons.store), onPressed: () {}),
              const MonoBreadcrumbItem('Overview'),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Three levels',
        children: [
          MonoBreadcrumb(
            label: 'Path of the order',
            items: [
              MonoBreadcrumbItem('Sales', onPressed: () {}),
              MonoBreadcrumbItem('Orders', onPressed: () {}),
              const MonoBreadcrumbItem('Order 1047'),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A level that opens nothing',
        children: [
          MonoBreadcrumb(
            label: 'Path of the member',
            items: [
              const MonoBreadcrumbItem('Team'),
              MonoBreadcrumbItem('Members', onPressed: () {}),
              const MonoBreadcrumbItem('Invitations'),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A long name in a narrow header',
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: 320,
              child: MonoBreadcrumb(
                label: 'Path of the item',
                items: [
                  MonoBreadcrumbItem('An area with a very long name', onPressed: () {}),
                  const MonoBreadcrumbItem('The current page'),
                ],
              ),
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'A long path in a narrow header',
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: 320,
              child: MonoBreadcrumb(
                label: 'Path of the variant',
                items: [
                  for (final level in ['Products', 'Clothes', 'Shirts', 'Linen', 'Summer'])
                    MonoBreadcrumbItem(level, onPressed: () {}),
                  const MonoBreadcrumbItem('Blue, size M'),
                ],
              ),
            ),
          ),
        ],
      ),
    ],
  ),
);
