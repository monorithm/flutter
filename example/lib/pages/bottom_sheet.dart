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
          Wrap(spacing: 12, runSpacing: 12, children: [_Comments(), _Options(), _Filters(), _LongList(), _OneState()]),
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
        padding: EdgeInsetsDirectional.fromSTEB(
          context.mono.space.x4,
          context.mono.space.x2,
          context.mono.space.x4,
          context.mono.space.x4 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: 1000,
        itemBuilder: (context, index) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(alignment: AlignmentDirectional.centerStart, heightFactor: 1, child: Text('Order ${index + 1}')),
        ),
      ),
    ),
    child: const Text('Long list'),
  );
}

/// All the parts have one state: the quantity in the content changes the amount in the footer.
class _OneState extends StatelessWidget {
  const _OneState();

  @override
  Widget build(BuildContext context) => MonoButton(
    onPressed: () => showMonoSheet<int>(context: context, builder: (context) => const _ProductOptions()),
    child: const Text('One state'),
  );
}

class _ProductOptions extends StatefulWidget {
  const _ProductOptions();

  @override
  State<_ProductOptions> createState() => _ProductOptionsState();
}

class _ProductOptionsState extends State<_ProductOptions> {
  int _quantity = 1;

  @override
  Widget build(BuildContext context) => MonoSheet(
    title: 'Quantity',
    count: _quantity,
    footer: MonoButton(
      block: true,
      variant: MonoButtonVariant.primary,
      onPressed: () => Navigator.pop(context, _quantity),
      child: Text('Buy for ${12 * _quantity} EUR'),
    ),
    child: MonoStepper<int>(
      label: 'Items',
      min: 1,
      max: 9,
      value: _quantity,
      onChanged: (value) => setState(() => _quantity = value),
    ),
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
            // The upper half of the page: the sheet does not cover the button at Half.
            child: Align(
              alignment: const Alignment(0, -0.5),
              child: MonoButton(onPressed: () => Navigator.pop(context), child: const Text('Remove the sheet')),
            ),
          ),
        ),
      ),
    ),
    child: const Text('Show the sheet'),
  );
}
