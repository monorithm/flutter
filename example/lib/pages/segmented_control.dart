import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _periods = [
  MonoSegment(value: '7d', label: '7d'),
  MonoSegment(value: '30d', label: '30d'),
  MonoSegment(value: 'year', label: 'Year'),
];

const _views = [
  MonoSegment(value: 'grid', label: 'Grid', icon: MonoIcon(MonoIcons.grid), iconOnly: true),
  MonoSegment(value: 'list', label: 'List', icon: MonoIcon(MonoIcons.listBullet), iconOnly: true),
  MonoSegment(
    value: 'map',
    label: 'Map',
    icon: MonoIcon(MonoIcons.map),
    iconOnly: true,
    enabled: false,
    disabledReason: 'No item has a location',
  ),
];

final page = GalleryPage(
  title: 'Segmented control',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Text and icons',
        children: [
          Wrap(
            spacing: context.mono.space.x3,
            runSpacing: context.mono.space.x3,
            children: const [
              MonoSegmentedControl(label: 'Period', segments: _periods, initialValue: '30d'),
              MonoSegmentedControl(label: 'View', segments: _views),
            ],
          ),
        ],
      ),
      const GallerySection(
        title: 'Large',
        children: [MonoSegmentedControl(label: 'Period, large', size: MonoSegmentedControlSize.lg, segments: _periods)],
      ),
      const GallerySection(
        title: 'Full width',
        children: [MonoSegmentedControl(label: 'Period, full width', block: true, segments: _periods)],
      ),
      const GallerySection(
        title: 'Disabled',
        children: [MonoSegmentedControl(label: 'Period, disabled', enabled: false, segments: _periods)],
      ),
      const GallerySection(
        title: 'Icons with labels, and the width of the labels',
        children: [
          MonoSegmentedControl(
            label: 'View with labels',
            block: false,
            segments: [
              MonoSegment(value: 'grid', label: 'Grid', icon: MonoIcon(MonoIcons.grid)),
              MonoSegment(value: 'list', label: 'List', icon: MonoIcon(MonoIcons.listBullet)),
            ],
          ),
        ],
      ),
    ],
  ),
);
