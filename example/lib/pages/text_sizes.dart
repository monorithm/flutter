import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Text sizes',
  group: GalleryGroup.base,
  builder: (context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'Sizes',
          children: [
            for (final size in MonoTextSize.values)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MonoText(size.name, size: size),
                  MonoText(
                    '${mono.metrics(size).fontSize.round()} px, line ${mono.metrics(size).lineHeight.round()} px',
                    size: MonoTextSize.small,
                    color: MonoTextColor.muted,
                  ),
                ],
              ),
          ],
        ),
        const GallerySection(
          title: 'Paragraph',
          children: [
            MonoText(
              'The text follows the text size of the user. A title grows by 60 % of the change, thus it does not become '
              'too large. A control is as high as its text, or higher.',
            ),
          ],
        ),
      ],
    );
  },
);
