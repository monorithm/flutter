import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Stepper',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Limits',
        children: [
          _Column([
            MonoStepper(label: 'Quantity', min: 1, max: 9),
            MonoStepper(label: 'Guests', min: 1, max: 4, initialValue: 4, help: 'A maximum of 4 guests.'),
          ]),
        ],
      ),
      GallerySection(
        title: 'Format and step',
        children: [
          _Column([
            MonoStepper(label: 'Nights', min: 1, max: 14, initialValue: 2, format: _nights),
            MonoStepper<double>(label: 'Hours', max: 8, step: 0.5, initialValue: 1.5, format: _hours),
          ]),
        ],
      ),
      GallerySection(title: 'Error', children: [_Rooms()]),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoStepper(
            label: 'Quantity',
            min: 1,
            max: 9,
            initialValue: 2,
            enabled: false,
            disabledReason: 'Select a size first.',
          ),
        ],
      ),
      GallerySection(
        title: 'Long label in a narrow box',
        children: [
          SizedBox(
            width: 208,
            child: MonoStepper(
              label: 'Guests who sleep in the house',
              min: 1,
              max: 9,
              initialValue: 2,
              help: 'Children count as guests.',
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'Right-to-left',
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: MonoStepper(
              label: '\u0627\u0644\u0643\u0645\u064a\u0629',
              decreaseLabel: '\u062a\u0642\u0644\u064a\u0644 \u0627\u0644\u0643\u0645\u064a\u0629',
              increaseLabel: '\u0632\u064a\u0627\u062f\u0629 \u0627\u0644\u0643\u0645\u064a\u0629',
              help: '\u0627\u0644\u062d\u062f \u0627\u0644\u0623\u0642\u0635\u0649 \u0669',
              min: 1,
              max: 9,
              initialValue: 3,
              locale: Locale('ar', 'EG'),
            ),
          ),
        ],
      ),
    ],
  ),
);

String _nights(int value) => value == 1 ? '1 night' : '$value nights';

String _hours(double value) => value.toStringAsFixed(1);

class _Column extends StatelessWidget {
  const _Column(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.x4, children: children);
}

class _Rooms extends StatefulWidget {
  const _Rooms();

  @override
  State<_Rooms> createState() => _RoomsState();
}

class _RoomsState extends State<_Rooms> {
  int _rooms = 3;

  @override
  Widget build(BuildContext context) => MonoStepper(
    label: 'Rooms',
    value: _rooms,
    onChanged: (next) => setState(() => _rooms = next),
    min: 1,
    max: 5,
    help: '2 rooms or less for one guest.',
    error: _rooms > 2 ? 'Only 2 rooms are available.' : null,
  );
}
