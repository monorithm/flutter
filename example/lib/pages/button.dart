import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Button',
  group: GalleryGroup.actions,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Variants',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final variant in MonoButtonVariant.values)
                MonoButton(variant: variant, onPressed: () {}, child: Text(variant.name)),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Sizes and icons',
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final size in MonoButtonSize.values)
                MonoButton(
                  size: size,
                  startIcon: const MonoIcon(MonoIcons.plus),
                  onPressed: () {},
                  child: const Text('Add product'),
                ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'States',
        children: [
          const _Save(),
          const MonoButton(onPressed: null, disabledReason: 'Add a photo first', child: Text('Disabled')),
          MonoButton(
            block: true,
            variant: MonoButtonVariant.primary,
            onPressed: () {},
            child: const Text('Full width'),
          ),
          SizedBox(
            width: 200,
            child: MonoButton(onPressed: () {}, child: const Text('A long label goes to a second line')),
          ),
        ],
      ),
    ],
  ),
);

class _Save extends StatefulWidget {
  const _Save();

  @override
  State<_Save> createState() => _SaveState();
}

class _SaveState extends State<_Save> {
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => MonoButton(
    variant: MonoButtonVariant.primary,
    loading: _saving,
    loadingLabel: 'Saving',
    onPressed: _save,
    child: const Text('Save changes'),
  );
}
