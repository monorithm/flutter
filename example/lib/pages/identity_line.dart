import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _shop = MonoAvatarKind.organization;
const _stacked = MonoIdentityLineVariant.stacked;

final page = GalleryPage(
  title: 'Identity line',
  group: GalleryGroup.display,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'On one line',
        children: [
          const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim'),
          const MonoIdentityLine(name: 'Sample shop', handle: '@sampleshop', kind: _shop),
          MonoIdentityLine(name: 'Sam Rivera', handle: '@sam', onPressed: () {}),
          const MonoIdentityLine(name: 'Alex Kim', handle: '@a-very-long-handle-that-does-not-fit-on-the-line'),
          const MonoIdentityLine(name: 'Alex Kim', handle: '@alexkim', verified: true),
          const MonoIdentityLine(
            name: 'The Sample shop for bags, baskets, and small furniture',
            handle: '@sampleshop',
            kind: _shop,
            verified: true,
          ),
        ],
      ),
      GallerySection(
        title: 'On two lines',
        children: [
          const MonoIdentityLine(name: 'Alex Kim', handle: 'Administrator', variant: _stacked),
          MonoIdentityLine(name: 'Sample shop', handle: '24 members', kind: _shop, variant: _stacked, onPressed: () {}),
          MonoIdentityLine(
            name: 'Sample shop',
            handle: 'Bags and baskets',
            kind: _shop,
            variant: _stacked,
            verified: true,
            verifiedLabel: 'Verified seller',
            onPressed: () {},
          ),
        ],
      ),
    ],
  ),
);
