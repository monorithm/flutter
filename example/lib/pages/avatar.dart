import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

const _people = [
  MonoAvatarItem(name: 'Sam Rivera'),
  MonoAvatarItem(name: 'Alex Kim'),
  MonoAvatarItem(name: 'Robin Diaz'),
  MonoAvatarItem(name: 'Jo Park'),
];

final page = GalleryPage(
  title: 'Avatar',
  group: GalleryGroup.display,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Person',
        children: [
          _Samples([
            for (final size in MonoAvatarSize.values) MonoAvatar(name: 'Sam Rivera', size: size),
            for (final size in MonoAvatarSize.values)
              MonoAvatar(name: 'Sam Rivera', size: size, image: const SampleImage(1)),
          ]),
        ],
      ),
      GallerySection(
        title: 'Organization',
        children: [
          _Samples([
            for (final size in MonoAvatarSize.values)
              MonoAvatar(name: 'Sample shop', kind: MonoAvatarKind.organization, size: size),
          ]),
        ],
      ),
      GallerySection(
        title: 'Button',
        children: [
          _Samples([
            MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}),
            MonoAvatarButton(name: 'Sam Rivera', image: const SampleImage(1), expanded: true, onPressed: () {}),
            const MonoAvatarButton(name: 'Sam Rivera', disabledReason: 'Sign in first', onPressed: null),
          ]),
        ],
      ),
      GallerySection(
        title: 'Group',
        children: [
          _Samples([
            for (final size in MonoAvatarSize.values)
              MonoAvatarGroup(items: _people, total: 128, noun: 'followers', size: size),
          ]),
        ],
      ),
    ],
  ),
);

class _Samples extends StatelessWidget {
  const _Samples(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: children);
}
