import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Tab bar',
  group: GalleryGroup.navigation,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(title: 'Five destinations', children: [_Bar()]),
      GallerySection(
        title: 'A disabled destination',
        children: [
          MonoTabBar(
            label: 'Main, with a disabled destination',
            currentIndex: 0,
            onSelected: (_) {},
            destinations: const [
              MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
              MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
              MonoDestination(
                label: 'Me',
                icon: MonoIcon(MonoIcons.user),
                enabled: false,
                disabledReason: 'Sign in first',
              ),
            ],
          ),
        ],
      ),
    ],
  ),
);

class _Bar extends StatefulWidget {
  const _Bar();

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => MonoTabBar(
    label: 'Main',
    currentIndex: _index,
    onSelected: (index) => setState(() => _index = index),
    destinations: const [
      MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Explore', icon: MonoIcon(MonoIcons.explore)),
      MonoDestination(label: 'Create', icon: MonoIcon(MonoIcons.create), isPrimary: true),
      MonoDestination(label: 'News', icon: MonoIcon(MonoIcons.bell), count: 12),
      MonoDestination(label: 'Me', icon: MonoIcon(MonoIcons.user), hasDot: true),
    ],
  );
}
