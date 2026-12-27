import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Popover',
  group: GalleryGroup.overlays,
  builder: (context) => Wrap(
    spacing: 32,
    runSpacing: 32,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      MonoPopover(
        title: 'Share the list',
        description: 'Each person with the link can see it.',
        contentBuilder: (context, close) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            const MonoTextField(label: 'Link', initialValue: 'example.com/list', readOnly: true),
            MonoButton(variant: MonoButtonVariant.primary, onPressed: close, child: const Text('Copy')),
          ],
        ),
        builder: (context, controller) => MonoButton(
          variant: MonoButtonVariant.outline,
          startIcon: const MonoIcon(MonoIcons.share),
          onPressed: controller.toggle,
          child: const Text('Share'),
        ),
      ),
      MonoPopover(
        title: 'Columns',
        size: MonoPopoverSize.lg,
        align: MonoPopoverAlign.end,
        contentBuilder: (context, close) => const Text('Select the columns that the table shows.'),
        builder: (context, controller) =>
            MonoButton(onPressed: controller.toggle, child: const Text('Large, at the end edge')),
      ),
      MonoPopover(
        title: 'Share the list',
        container: MonoOverlayContainer.sheet,
        contentBuilder: (context, close) =>
            MonoButton(variant: MonoButtonVariant.primary, onPressed: close, child: const Text('Copy the link')),
        builder: (context, controller) =>
            MonoButton(variant: MonoButtonVariant.ghost, onPressed: controller.toggle, child: const Text('As a sheet')),
      ),
    ],
  ),
);
