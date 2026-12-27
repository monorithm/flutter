import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

String _km(double value) => '${value.round()} km';

final page = GalleryPage(
  title: 'Slider',
  group: GalleryGroup.inputs,
  builder: (context) {
    final formats = MonoFormats.of(context);
    String euro(double value) => formats.money(value, 'EUR', decimals: 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'One value',
          children: [
            GalleryFields([
              MonoSlider(label: 'Maximum price', initialValue: 240, max: 500, step: 10, format: euro, showLimits: true),
              MonoSlider(label: 'Volume', initialValue: 0.6, format: formats.percent),
              MonoSlider(label: 'Volume', format: formats.percent, showLimits: true),
            ]),
          ],
        ),
        GallerySection(
          title: 'A range',
          children: [
            GalleryFields([
              _PriceRange(format: euro),
              MonoSliderRange(label: 'Price', max: 500, step: 10, format: euro),
            ]),
          ],
        ),
        GallerySection(
          title: 'Steps',
          children: [
            GalleryFields([
              const MonoSlider(
                label: 'Text size',
                initialValue: 3,
                min: 1,
                max: 5,
                stepped: true,
                minText: 'Small',
                maxText: 'Large',
                help: 'The text of the page changes immediately.',
              ),
              MonoSlider(
                label: 'Zoom',
                initialValue: 1.5,
                min: 0.5,
                max: 3,
                step: 0.1,
                format: (value) => formats.number(value, minDecimals: 1),
                showLimits: true,
              ),
              const MonoSlider(label: 'Temperature', initialValue: -4, min: -10, max: 10, showLimits: true),
            ]),
          ],
        ),
        const GallerySection(
          title: 'Disabled',
          children: [
            MonoSlider(
              label: 'Delivery distance',
              initialValue: 20,
              max: 50,
              format: _km,
              showLimits: true,
              enabled: false,
              disabledReason: 'Turn on delivery to change the distance.',
            ),
          ],
        ),
        GallerySection(
          title: 'Right-to-left',
          children: [
            Directionality(
              textDirection: TextDirection.rtl,
              child: GalleryFields([
                MonoSlider(
                  label: '\u0627\u0644\u0633\u0639\u0631 \u0627\u0644\u0623\u0642\u0635\u0649',
                  initialValue: 240,
                  max: 500,
                  step: 10,
                  format: euro,
                  showLimits: true,
                ),
                MonoSliderRange(
                  label: '\u0627\u0644\u0633\u0639\u0631',
                  startLabel: '\u0627\u0644\u0623\u062f\u0646\u0649',
                  endLabel: '\u0627\u0644\u0623\u0642\u0635\u0649',
                  initialValue: (start: 100, end: 400),
                  max: 500,
                  step: 10,
                  format: euro,
                  showLimits: true,
                ),
              ]),
            ),
          ],
        ),
      ],
    );
  },
);

class _PriceRange extends StatefulWidget {
  const _PriceRange({required this.format});

  final String Function(double value) format;

  @override
  State<_PriceRange> createState() => _PriceRangeState();
}

class _PriceRangeState extends State<_PriceRange> {
  MonoSliderValues _range = (start: 100, end: 400);

  @override
  Widget build(BuildContext context) => MonoSliderRange(
    label: 'Price',
    value: _range,
    max: 500,
    step: 10,
    format: widget.format,
    showLimits: true,
    help: _range.start == _range.end ? 'Only items with this price show.' : 'Only items in this range show.',
    onChanged: (range) => setState(() => _range = range),
  );
}
