import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'App bar',
  group: GalleryGroup.navigation,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'The header of a wide window',
        children: [
          // In the width of a phone, the breadcrumb gets the space of the name.
          LayoutBuilder(
            builder: (context, constraints) => MonoAppBar.header(
              start: MonoIconButton(label: 'Toggle sidebar', icon: const MonoIcon(MonoIcons.sidebar), onPressed: () {}),
              brand: constraints.maxWidth < 600 ? null : const Text('Sample shop'),
              end: [
                MonoIconButton(
                  variant: MonoIconButtonVariant.round,
                  label: 'Search',
                  icon: const MonoIcon(MonoIcons.search),
                  onPressed: () {},
                ),
              ],
              child: MonoBreadcrumb(
                items: [
                  MonoBreadcrumbItem(label: 'Sales', onPressed: () {}),
                  const MonoBreadcrumbItem(label: 'Overview'),
                ],
              ),
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'A primary screen of a phone',
        children: [
          MonoAppBar.primary(
            title: 'Orders',
            headingLevel: 2,
            end: [
              MonoIconButton(label: 'Search orders', icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
              MonoIconButton(label: 'Filter orders', icon: const MonoIcon(MonoIcons.filter), onPressed: () {}),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'The first screen of an account',
        children: [
          MonoAppBar.account(
            switcher: MonoAppBarSwitcher(name: 'Sample shop', onPressed: () {}),
            end: [MonoIconButton(label: 'News', icon: const MonoIcon(MonoIcons.bell), onPressed: () {})],
          ),
        ],
      ),
      GallerySection(
        title: 'A detail screen of a phone',
        children: [
          MonoAppBar.detail(
            title: 'Order 1047',
            headingLevel: 2,
            backTo: 'Orders',
            end: [MonoIconButton(label: 'More actions', icon: const MonoIcon(MonoIcons.more), onPressed: () {})],
          ),
          const MonoAppBar.detail(
            title: 'A long title of a screen that does not fit in the width of the bar',
            headingLevel: 2,
            backTo: 'Orders',
          ),
        ],
      ),
      GallerySection(
        title: 'A screen that covers the page',
        children: [
          MonoAppBar.cover(
            end: [MonoTextLink('Help', color: MonoTextLinkColor.secondary, onPressed: () {})],
          ),
        ],
      ),
    ],
  ),
);
