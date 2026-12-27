import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Icons',
  group: GalleryGroup.base,
  builder: (context) {
    final mono = context.mono;
    return Wrap(
      spacing: mono.space.x3,
      runSpacing: mono.space.x5,
      children: [
        for (final icon in MonoIconCatalog.all)
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(88),
            child: Column(
              spacing: mono.space.x2,
              children: [
                MonoIcon(icon, size: mono.size.iconLg),
                Text(
                  icon.name,
                  textAlign: TextAlign.center,
                  style: galleryStyle(context, MonoTextSize.caption, color: mono.color.fgMuted),
                ),
              ],
            ),
          ),
      ],
    );
  },
);
