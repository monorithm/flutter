import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Tabs',
  group: GalleryGroup.navigation,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Default',
        children: [MonoTabs(label: 'Folder', tabs: _tabs)],
      ),
      GallerySection(
        title: 'With a swipe',
        children: [MonoTabs(label: 'Folder with a swipe', swipeable: true, tabs: _tabs)],
      ),
    ],
  ),
);

const _tabs = [
  MonoTab(value: 'files', label: 'Files', count: 24, panel: _Panel('24 files.')),
  MonoTab(value: 'photos', label: 'Photos', count: 1208, panel: _Panel('1,208 photos.')),
  MonoTab(value: 'about', label: 'About', panel: _Panel('A short text.')),
  MonoTab(
    value: 'members',
    label: 'Members',
    enabled: false,
    disabledReason: 'Only an owner can see the members',
    panel: SizedBox.shrink(),
  ),
];

class _Panel extends StatelessWidget {
  const _Panel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: context.mono.space.x4),
    child: Text(text),
  );
}
