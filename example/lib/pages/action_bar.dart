import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Action bar', group: GalleryGroup.actions, builder: (context) => const _Page());

const _long = 'Save the changes and send the report to each member';

MonoButton _button(
  String label, {
  MonoButtonVariant variant = MonoButtonVariant.secondary,
  MonoButtonSize size = MonoButtonSize.md,
}) => MonoButton(variant: variant, size: size, onPressed: () {}, child: Text(label));

class _Page extends StatelessWidget {
  const _Page();

  static MonoActionBar _bar({
    MonoActionBarLayout layout = MonoActionBarLayout.auto,
    String save = 'Save the changes',
    String? status,
    Widget? startAction,
  }) => MonoActionBar(
    layout: layout,
    status: status,
    startAction: startAction,
    secondary: [_button('Cancel', variant: MonoButtonVariant.ghost)],
    primary: _button(save, variant: MonoButtonVariant.primary),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'For the width of the window', children: [_bar()]),
      GallerySection(
        title: 'With a status',
        children: [_bar(status: 'Saved 2 minutes ago')],
      ),
      GallerySection(
        title: 'With an action that is apart',
        children: [_bar(startAction: _button('Delete', variant: MonoButtonVariant.destructive))],
      ),
      for (final layout in [MonoActionBarLayout.stack, MonoActionBarLayout.row])
        GallerySection(
          title: layout == MonoActionBarLayout.stack ? 'A column with long texts' : 'A row with long texts',
          children: [
            SizedBox(
              width: 256,
              child: _bar(
                layout: layout,
                save: _long,
                status: 'Saved 2 minutes ago',
                startAction: _button('Undo', size: MonoButtonSize.sm),
              ),
            ),
          ],
        ),
      GallerySection(
        title: 'At the bottom edge',
        children: [
          SizedBox(
            height: 360,
            child: MonoActionBarView(
              bar: _bar(layout: MonoActionBarLayout.row),
              child: const SizedBox(
                height: 600,
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Text('The content scrolls, and the bar stays at the bottom edge.'),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
