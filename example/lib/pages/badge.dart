import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _tones = [
  (MonoTone.info, 'In review'),
  (MonoTone.success, 'Paid'),
  (MonoTone.warning, 'Low stock'),
  (MonoTone.danger, 'Failed'),
  (MonoTone.highlight, 'New'),
];

final page = GalleryPage(
  title: 'Badge',
  group: GalleryGroup.display,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final dot in [false, true])
        GallerySection(
          title: dot ? 'With a dot, for tables and lists' : 'Tones',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MonoBadge('Draft', dot: dot),
                MonoBadge.outline('Guest', dot: dot),
                for (final (tone, label) in _tones) MonoBadge(label, tone: tone, dot: dot),
              ],
            ),
          ],
        ),
      const GallerySection(
        title: 'Counts',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MonoBadgeCount(3),
              MonoBadgeCount(12),
              MonoBadgeCount(120, max: 99),
              MonoBadgeCount(24, max: 99, variant: MonoBadgeCountVariant.quiet, semanticLabel: '24 items'),
            ],
          ),
        ],
      ),
      const GallerySection(
        title: 'A long label',
        children: [
          SizedBox(
            width: 160,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MonoBadge('Waiting for the delivery service', tone: MonoTone.warning, dot: true),
            ),
          ),
        ],
      ),
    ],
  ),
);
