import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Bottom sheet',
  group: GalleryGroup.overlays,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Modal',
        children: [
          Wrap(spacing: 12, runSpacing: 12, children: [_Comments(), _Options(), _Filters(), _LongList()]),
        ],
      ),
      GallerySection(title: 'Persistent', children: [_Results()]),
    ],
  ),
);

/// The rows of a sheet.
class SheetRows extends StatelessWidget {
  const SheetRows({super.key, required this.name, this.count = 24});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.mono.space.x3,
    children: [for (var i = 1; i <= count; i++) Text('$name $i')],
  );
}

class _Comments extends StatelessWidget {
  const _Comments();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => showMonoSheet<void>(
      context: context,
      title: 'Comments',
      count: 24,
      builder: (context) => const SheetRows(name: 'Comment'),
      footerBuilder: (context) => MonoButton(block: true, onPressed: () {}, child: const Text('Add a comment')),
    ),
    child: const Text('Comments'),
  );
}

/// The user must see all the content: the sheet opens at Full.
class _Options extends StatelessWidget {
  const _Options();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => showMonoSheet<void>(
      context: context,
      title: 'Options',
      initialSnap: MonoSheetSnap.full,
      builder: (context) => const SheetRows(name: 'Option', count: 16),
      footerBuilder: (context) => MonoButton(
        block: true,
        variant: MonoButtonVariant.primary,
        onPressed: () => Navigator.pop(context),
        child: const Text('Add to the cart'),
      ),
    ),
    child: const Text('Opens at Full'),
  );
}

/// The content is shorter than half of the screen: one snap point.
class _Filters extends StatelessWidget {
  const _Filters();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => showMonoSheet<void>(
      context: context,
      title: 'Filters',
      builder: (context) => const SheetRows(name: 'Filter', count: 4),
      footerBuilder: (context) =>
          MonoButton(block: true, onPressed: () => Navigator.pop(context), child: const Text('Show 24 results')),
    ),
    child: const Text('Short content'),
  );
}

/// A lazy list has its own scroll view.
class _LongList extends StatelessWidget {
  const _LongList();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => showMonoSheet<void>(
      context: context,
      title: 'Orders',
      count: 1000,
      scrolls: false,
      builder: (context) => ListView.builder(
        padding: EdgeInsets.symmetric(horizontal: context.mono.space.x4),
        itemCount: 1000,
        itemExtent: 44,
        itemBuilder: (context, index) =>
            Align(alignment: AlignmentDirectional.centerStart, child: Text('Order ${index + 1}')),
      ),
    ),
    child: const Text('Long list'),
  );
}

class _Results extends StatelessWidget {
  const _Results();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => Navigator.push(
      context,
      MonoPageRoute<void>(
        builder: (context) => ColoredBox(
          color: context.mono.color.bg,
          child: MonoPersistentSheet(
            title: 'Results',
            count: 24,
            content: const SheetRows(name: 'Result'),
            child: Center(
              child: MonoButton(onPressed: () => Navigator.pop(context), child: const Text('Remove the sheet')),
            ),
          ),
        ),
      ),
    ),
    child: const Text('Show the sheet'),
  );
}
