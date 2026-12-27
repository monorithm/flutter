import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Icon button', group: GalleryGroup.actions, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final size in MonoButtonSize.values)
        GallerySection(
          title: 'Size ${size.name}',
          children: [
            _Row(
              children: [
                for (final variant in MonoIconButtonVariant.values)
                  MonoIconButton(
                    label: 'Search, ${variant.name}',
                    variant: variant,
                    size: size,
                    icon: const MonoIcon(MonoIcons.search),
                    onPressed: () {},
                  ),
              ],
            ),
          ],
        ),
      GallerySection(
        title: 'With a dot badge',
        children: [
          _Row(
            children: [
              for (final variant in [MonoIconButtonVariant.ghost, MonoIconButtonVariant.round])
                MonoIconButton(
                  label: 'Notifications',
                  badge: 'New items',
                  variant: variant,
                  icon: const MonoIcon(MonoIcons.bell),
                  onPressed: () {},
                ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          _Row(
            children: [
              for (final variant in MonoIconButtonVariant.values)
                MonoIconButton(
                  label: 'More, ${variant.name}',
                  variant: variant,
                  disabledReason: 'Select an item first',
                  icon: const MonoIcon(MonoIcons.more),
                  onPressed: null,
                ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Two states',
        children: [
          MonoIconButton(
            label: 'Save',
            icon: const MonoIcon(MonoIcons.save),
            pressedIcon: const MonoIcon(MonoIcons.saveFilled),
            pressed: _saved,
            onPressed: () => setState(() => _saved = !_saved),
          ),
        ],
      ),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: context.mono.space.x3,
    runSpacing: context.mono.space.x3,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
}
