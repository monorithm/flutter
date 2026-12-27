import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Button', group: GalleryGroup.actions, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _loading = false;

  static String _name(MonoButtonVariant variant) =>
      variant.name.replaceRange(0, 1, variant.name.substring(0, 1).toUpperCase());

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
                for (final variant in MonoButtonVariant.values)
                  MonoButton(variant: variant, size: size, onPressed: () {}, child: Text(_name(variant))),
              ],
            ),
          ],
        ),
      GallerySection(
        title: 'Icons',
        children: [
          _Row(
            children: [
              MonoButton(
                variant: MonoButtonVariant.primary,
                startIcon: const MonoIcon(MonoIcons.plus),
                onPressed: () {},
                child: const Text('Add item'),
              ),
              MonoButton(
                endIcon: const MonoIcon(MonoIcons.chevronRight),
                onPressed: () {},
                child: const Text('Continue'),
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Loading',
        children: [
          _Row(
            children: [
              MonoButton(
                variant: MonoButtonVariant.primary,
                loading: _loading,
                loadingLabel: 'Saving',
                onPressed: () => setState(() => _loading = true),
                child: const Text('Save'),
              ),
              MonoButton(loading: true, loadingLabel: 'Loading', onPressed: () {}, child: const Text('Load')),
              MonoButton(
                variant: MonoButtonVariant.ghost,
                onPressed: () => setState(() => _loading = false),
                child: const Text('Stop'),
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
              for (final variant in MonoButtonVariant.values)
                MonoButton(
                  variant: variant,
                  onPressed: null,
                  disabledReason: 'Complete the form first',
                  child: Text(_name(variant)),
                ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A long label',
        children: [
          SizedBox(
            width: 200,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MonoButton(onPressed: () {}, child: const Text('Add this product to the list of the shop')),
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'Full width',
        children: [
          MonoButton(
            variant: MonoButtonVariant.primary,
            size: MonoButtonSize.lg,
            block: true,
            onPressed: () {},
            child: const Text('Continue'),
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
