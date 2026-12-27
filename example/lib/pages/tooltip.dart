import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Tooltip',
  group: GalleryGroup.overlays,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'A short fact, or a key',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MonoTooltip(
                label: 'Toggle the sidebar',
                keys: 'Ctrl B',
                child: MonoIconButton(label: 'Sidebar', icon: const MonoIcon(MonoIcons.sidebar), onPressed: () {}),
              ),
              MonoTooltip(
                label: 'Copy a link for your team',
                side: MonoTooltipSide.bottom,
                child: MonoButton(
                  variant: MonoButtonVariant.outline,
                  startIcon: const MonoIcon(MonoIcons.share),
                  onPressed: () {},
                  child: const Text('Share'),
                ),
              ),
              MonoTooltip(
                label: 'The value of the last 7 days, projected to the end of the month from the values of the last 90 days',
                child: MonoButton(
                  variant: MonoButtonVariant.ghost,
                  endIcon: const MonoIcon(MonoIcons.info),
                  onPressed: () {},
                  child: const Text('Projected'),
                ),
              ),
              const MonoTooltip(
                label: 'Add an item first',
                child: MonoButton(
                  variant: MonoButtonVariant.primary,
                  onPressed: null,
                  disabledReason: 'Add an item first',
                  child: Text('Publish'),
                ),
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'With no Tooltip: each control with only an icon shows its name',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
              const MonoIconButton(
                label: 'Delete',
                icon: MonoIcon(MonoIcons.delete),
                onPressed: null,
                disabledReason: 'Select an item first',
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'The label is next to the icon button: no tip',
        children: [
          Row(
            spacing: 8,
            children: [
              MonoIconButton(label: 'Search', tooltip: false, icon: const MonoIcon(MonoIcons.search), onPressed: () {}),
              Flexible(
                child: ExcludeSemantics(child: Text('Search', style: galleryStyle(context, MonoTextSize.body))),
              ),
            ],
          ),
        ],
      ),
    ],
  ),
);
