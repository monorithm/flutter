import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Sidebar',
  group: GalleryGroup.navigation,
  builder: (context) => const GallerySection(
    title: 'Two groups and a part at the bottom edge',
    children: [
      Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(height: 560, child: _Sidebar()),
      ),
    ],
  ),
);

class _Sidebar extends StatefulWidget {
  const _Sidebar();

  @override
  State<_Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<_Sidebar> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => MonoSidebar(
    label: 'Sample',
    currentIndex: _index,
    onSelected: (index) => setState(() => _index = index),
    footer: const MonoText('Version 2.4', size: MonoTextSize.caption, color: MonoTextColor.muted),
    groups: const [
      MonoDestinationGroup(
        label: 'Sell',
        destinations: [
          MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
          MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.tag)),
          MonoDestination(
            label: 'Payouts',
            icon: MonoIcon(MonoIcons.wallet),
            enabled: false,
            disabledReason: 'Verify the account first',
          ),
        ],
      ),
      MonoDestinationGroup(
        label: 'Page',
        destinations: [
          MonoDestination(label: 'Messages', icon: MonoIcon(MonoIcons.message), hasDot: true),
          MonoDestination(label: 'The public page of the account', icon: MonoIcon(MonoIcons.home)),
          MonoDestination(label: 'Settings', icon: MonoIcon(MonoIcons.settings)),
        ],
      ),
    ],
  );
}
