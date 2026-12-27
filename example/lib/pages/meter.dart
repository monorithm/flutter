import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Meter', group: GalleryGroup.display, builder: (context) => const _Page());

String _steps(String value, String max) => '$value of $max steps';

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  double _value = 8420;

  @override
  Widget build(BuildContext context) {
    final number = MonoFormats.of(context).number;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'A value against a goal',
          children: [
            MonoMeter(label: 'Steps today', value: _value, max: 10000, valueText: _steps),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MonoButton(
                  size: MonoButtonSize.sm,
                  onPressed: () => setState(() => _value += 1000),
                  child: const Text('Add 1,000 steps'),
                ),
                MonoButton(
                  size: MonoButtonSize.sm,
                  variant: MonoButtonVariant.ghost,
                  onPressed: () => setState(() => _value = 0),
                  child: const Text('Start again'),
                ),
              ],
            ),
          ],
        ),
        GallerySection(
          title: 'A value against a limit',
          children: [MonoMeter(label: 'Storage', value: 96, max: 240, formatValue: (value) => '${number(value)} GB')],
        ),
        const GallerySection(
          title: 'No goal',
          children: [MonoMeter(label: 'Steps on Sunday', value: 3120)],
        ),
        GallerySection(
          title: 'Only the bar',
          children: [
            Text(_steps(number(_value), number(10000)), style: galleryStyle(context, MonoTextSize.body)),
            MonoMeter(
              variant: MonoMeterVariant.bar,
              label: 'Steps today',
              value: _value,
              max: 10000,
              valueText: _steps,
            ),
          ],
        ),
      ],
    );
  }
}
