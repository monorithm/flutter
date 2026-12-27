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
              MonoBreadcrumbItem(label: 'Sales', icon: const MonoIcon(MonoIcons.store), onPressed: () {}),
              const MonoBreadcrumbItem(label: 'Overview'),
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
              MonoBreadcrumbItem(label: 'Sales', onPressed: () {}),
              MonoBreadcrumbItem(label: 'Orders', onPressed: () {}),
              const MonoBreadcrumbItem(label: 'Order 1047'),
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
              const MonoBreadcrumbItem(label: 'Team'),
              MonoBreadcrumbItem(label: 'Members', onPressed: () {}),
              const MonoBreadcrumbItem(label: 'Invitations'),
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
                  MonoBreadcrumbItem(label: 'An area with a very long name', onPressed: () {}),
                  const MonoBreadcrumbItem(label: 'The current page'),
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
                    MonoBreadcrumbItem(label: level, onPressed: () {}),
                  const MonoBreadcrumbItem(label: 'Blue, size M'),
                ],
              ),
            ),
          ),
        ],
      ),
    ],
  ),
);
