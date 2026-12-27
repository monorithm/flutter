import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Navigation rail',
  group: GalleryGroup.navigation,
  builder: (context) => const GallerySection(
    title: 'Six destinations',
    children: [
      Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(height: 500, child: _Rail()),
      ),
    ],
  ),
);

class _Rail extends StatefulWidget {
  const _Rail();

  @override
  State<_Rail> createState() => _RailState();
}

class _RailState extends State<_Rail> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => MonoNavigationRail(
    label: 'Sample',
    currentIndex: _index,
    onSelected: (index) => setState(() => _index = index),
    destinations: const [
      MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
      MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
      MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
      MonoDestination(label: 'News', icon: MonoIcon(MonoIcons.bell), hasDot: true),
      MonoDestination(label: 'Me', icon: MonoIcon(MonoIcons.user), enabled: false, disabledReason: 'Sign in first'),
    ],
  );
}
