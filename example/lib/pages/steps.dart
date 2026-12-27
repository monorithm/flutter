import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _names = ['Delivery', 'Payment', 'Confirm'];

final page = GalleryPage(
  title: 'Steps',
  group: GalleryGroup.navigation,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'A flow of three steps', children: [_Flow()]),
      GallerySection(
        title: 'A completed flow',
        children: [MonoSteps(label: 'Completed steps', steps: _names, current: 3)],
      ),
      GallerySection(
        title: 'A narrow container',
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: 288,
              child: MonoSteps(
                label: 'Steps of the account',
                steps: ['Account', 'Address', 'Delivery', 'Payment', 'Confirm'],
                current: 2,
              ),
            ),
          ),
        ],
      ),
    ],
  ),
);

class _Flow extends StatefulWidget {
  const _Flow();

  @override
  State<_Flow> createState() => _FlowState();
}

class _FlowState extends State<_Flow> {
  int _current = 1;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.mono.space.x4,
    children: [
      MonoSteps(label: 'Checkout steps', steps: _names, current: _current),
      Wrap(
        spacing: context.mono.space.x2,
        runSpacing: context.mono.space.x2,
        children: [
          MonoButton(
            variant: MonoButtonVariant.outline,
            onPressed: _current == 0 ? null : () => setState(() => _current--),
            child: const Text('Back'),
          ),
          MonoButton(
            variant: MonoButtonVariant.primary,
            onPressed: _current == _names.length ? null : () => setState(() => _current++),
            child: const Text('Continue'),
          ),
        ],
      ),
    ],
  );
}
