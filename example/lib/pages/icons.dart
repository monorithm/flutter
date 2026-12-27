import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Icons',
  group: GalleryGroup.base,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'All icons (${MonoIconCatalog.all.length})',
        children: [_IconGrid(MonoIconCatalog.all.toList())],
      ),
      GallerySection(
        title: 'Icons with a direction',
        children: [
          const MonoText(
            'These icons point to the other side in a layout from right to left.',
            color: MonoTextColor.secondary,
          ),
          _IconGrid([
            for (final icon in MonoIconCatalog.all)
              if (icon.mirror) icon,
          ]),
        ],
      ),
    ],
  ),
);

class _IconGrid extends StatelessWidget {
  const _IconGrid(this.icons);

  final List<MonoIconData> icons;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final least = MediaQuery.textScalerOf(context).scale(80);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + mono.space.x2) / (least + mono.space.x2)).floor().clamp(1, 12);
        final width = (constraints.maxWidth - mono.space.x2 * (columns - 1)) / columns;
        return Wrap(
          spacing: mono.space.x2,
          runSpacing: mono.space.x5,
          children: [
            for (final icon in icons)
              SizedBox(
                width: width,
                child: Column(
                  spacing: mono.space.x2,
                  children: [
                    MonoIcon(icon, size: mono.size.iconLg),
                    MonoText(
                      icon.name,
                      size: MonoTextSize.caption,
                      color: MonoTextColor.muted,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
