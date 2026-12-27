import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Spaces, corners, and shadows',
  group: GalleryGroup.base,
  builder: (context) {
    final mono = context.mono;
    final space = mono.space;
    final radius = mono.radius;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'Spaces',
          children: [
            for (final (name, value) in [
              ('x1', space.x1),
              ('x2', space.x2),
              ('x3', space.x3),
              ('x4', space.x4),
              ('x5', space.x5),
              ('x6', space.x6),
              ('x8', space.x8),
              ('x10', space.x10),
            ])
              Row(
                spacing: space.x3,
                children: [
                  SizedBox(width: 88, child: MonoText('$name: ${value.round()} px', tabular: true)),
                  ColoredBox(
                    color: mono.color.accent,
                    child: SizedBox(width: value, height: 16),
                  ),
                ],
              ),
          ],
        ),
        GallerySection(
          title: 'Corners',
          children: [
            Wrap(
              spacing: space.x4,
              runSpacing: space.x4,
              children: [
                for (final (name, value) in [
                  ('sm', radius.sm),
                  ('md', radius.md),
                  ('lg', radius.lg),
                  ('xl', radius.xl),
                ])
                  _Box(
                    '$name: ${value.round()} px',
                    BoxDecoration(
                      color: mono.color.raised,
                      border: Border.all(color: mono.color.line),
                      borderRadius: BorderRadius.circular(value),
                    ),
                  ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'Shadows',
          children: [
            Wrap(
              spacing: space.x6,
              runSpacing: space.x6,
              children: [
                for (final (name, shadow) in [('raised', mono.shadow.raised), ('overlay', mono.shadow.overlay)])
                  _Box(
                    name,
                    BoxDecoration(
                      color: mono.color.raised,
                      boxShadow: shadow,
                      borderRadius: BorderRadius.circular(radius.lg),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  },
);

class _Box extends StatelessWidget {
  const _Box(this.name, this.decoration);

  final String name;
  final BoxDecoration decoration;

  @override
  Widget build(BuildContext context) => Column(
    spacing: context.mono.space.x2,
    children: [
      DecoratedBox(decoration: decoration, child: const SizedBox.square(dimension: 88)),
      MonoText(name, size: MonoTextSize.small, color: MonoTextColor.muted),
    ],
  );
}
