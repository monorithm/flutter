import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

// Sample formats for this page only. An app takes its formats from open address data.

String? Function(String value, MonoAddressFieldTexts values) _digits(int length, String text) =>
    (value, _) => RegExp('^\\d{$length}\$').hasMatch(value) ? null : text;

const Map<String, List<String>> _cities = {
  'North': ['Tamale', 'Yendi'],
  'South': ['Accra', 'Tema', 'Cape Coast'],
};
const Map<String, List<String>> _areas = {
  'North': ['Central market', 'Hill side'],
  'South': ['Harbor', 'Old town', 'Garden district'],
};
const Map<String, MonoAddressFieldTexts> _places = {
  '1500001': {'region': '\u6771\u4eac\u90fd', 'city': '\u6e0b\u8c37\u533a\u795e\u5bae\u524d'},
};

List<MonoAddressFieldOption> _optionsOf(List<String> names) => [
  for (final name in names) MonoAddressFieldOption(value: name, label: name),
];

final List<MonoAddressFieldFormat> _formats = [
  MonoAddressFieldFormat(
    country: 'GH',
    note: 'The region sets the cities and the areas.',
    parts: [
      const MonoAddressFieldPart(part: 'name', label: 'Contact name', width: MonoAddressFieldWidth.half),
      const MonoAddressFieldPart(part: 'phone', label: 'Phone number', width: MonoAddressFieldWidth.half),
      MonoAddressFieldPart(
        part: 'region',
        label: 'Region',
        width: MonoAddressFieldWidth.half,
        clears: const ['city'],
        options: (_) => _optionsOf(['North', 'South']),
      ),
      MonoAddressFieldPart(
        part: 'city',
        label: 'City or town',
        width: MonoAddressFieldWidth.half,
        missing: 'Type the city or the town.',
        suggestions: (values) => _cities[values['region']] ?? const [],
      ),
      const MonoAddressFieldPart(
        part: 'address',
        label: 'Address',
        missing: 'Type the address. A landmark helps.',
        placeholder: 'House number, street, area, landmark',
        help: 'For example: House 12, Long Street, near the market.',
      ),
      const MonoAddressFieldPart(
        part: 'instructions',
        label: 'Delivery instructions',
        optional: true,
        placeholder: 'For example: Call on arrival',
      ),
    ],
    lines: const ['{name}', '{phone}', '{address}', '{city}, {region}', '{instructions}'],
  ),
  MonoAddressFieldFormat(
    country: 'DE',
    parts: [
      const MonoAddressFieldPart(part: 'name', label: 'Full name'),
      const MonoAddressFieldPart(part: 'line1', label: 'Street and house number'),
      const MonoAddressFieldPart(part: 'line2', label: 'Address line 2', optional: true),
      MonoAddressFieldPart(
        part: 'postalCode',
        label: 'Postal code',
        width: MonoAddressFieldWidth.third,
        keyboardType: TextInputType.number,
        validator: _digits(5, 'Type 5 digits, for example 10115.'),
      ),
      const MonoAddressFieldPart(part: 'city', label: 'City', width: MonoAddressFieldWidth.twoThirds),
      const MonoAddressFieldPart(part: 'phone', label: 'Phone number'),
    ],
    lines: const ['{name}', '{line1}', '{line2}', '{postalCode} {city}', '{phone}'],
  ),
  MonoAddressFieldFormat(
    country: 'JP',
    // The texts and the lines in Japanese have the voice and the font of Japanese.
    locale: const Locale('ja'),
    note: 'The postal code fills the prefecture and the city. Try 1500001.',
    parts: [
      MonoAddressFieldPart(
        part: 'postalCode',
        label: 'Postal code',
        width: MonoAddressFieldWidth.half,
        keyboardType: TextInputType.number,
        validator: (value, _) =>
            RegExp(r'^\d{3}-?\d{4}$').hasMatch(value) ? null : 'Type 7 digits, for example 150-0001.',
        fill: (value) async => _places[value.replaceAll('-', '')],
      ),
      const MonoAddressFieldPart(part: 'region', label: 'Prefecture', width: MonoAddressFieldWidth.half),
      const MonoAddressFieldPart(part: 'city', label: 'City, ward, and district'),
      const MonoAddressFieldPart(part: 'line1', label: 'Block and building'),
      const MonoAddressFieldPart(part: 'name', label: 'Full name', width: MonoAddressFieldWidth.half),
      const MonoAddressFieldPart(part: 'phone', label: 'Phone number', width: MonoAddressFieldWidth.half),
    ],
    lines: const ['\u3012{postalCode}', '{region}{city}{line1}', '{name}', '{phone}'],
  ),
  MonoAddressFieldFormat(
    country: 'EG',
    locale: const Locale('ar'),
    parts: [
      const MonoAddressFieldPart(part: 'name', label: 'Full name'),
      const MonoAddressFieldPart(part: 'line1', label: 'Street and house number'),
      MonoAddressFieldPart(
        part: 'city',
        label: 'City',
        width: MonoAddressFieldWidth.half,
        suggestions: (_) => const [
          '\u0627\u0644\u0642\u0627\u0647\u0631\u0629',
          '\u0627\u0644\u0625\u0633\u0643\u0646\u062f\u0631\u064a\u0629',
        ],
      ),
      const MonoAddressFieldPart(part: 'phone', label: 'Phone number', width: MonoAddressFieldWidth.half),
    ],
    lines: const ['{name}', '{line1}', '{city}', '{phone}'],
  ),
  MonoAddressFieldFormat(
    country: 'US',
    parts: [
      const MonoAddressFieldPart(part: 'name', label: 'Full name'),
      const MonoAddressFieldPart(part: 'line1', label: 'Street address'),
      const MonoAddressFieldPart(part: 'line2', label: 'Apartment, suite, or unit', optional: true),
      const MonoAddressFieldPart(part: 'city', label: 'City', width: MonoAddressFieldWidth.third),
      MonoAddressFieldPart(
        part: 'region',
        label: 'State',
        width: MonoAddressFieldWidth.third,
        options: (_) => const [
          MonoAddressFieldOption(value: 'CA', label: 'California'),
          MonoAddressFieldOption(value: 'IL', label: 'Illinois'),
          MonoAddressFieldOption(value: 'NY', label: 'New York'),
          MonoAddressFieldOption(value: 'TX', label: 'Texas'),
        ],
      ),
      MonoAddressFieldPart(
        part: 'postalCode',
        label: 'ZIP code',
        width: MonoAddressFieldWidth.third,
        keyboardType: TextInputType.number,
        validator: _digits(5, 'Type 5 digits.'),
      ),
      const MonoAddressFieldPart(part: 'phone', label: 'Phone number'),
    ],
    lines: const ['{name}', '{line1}, {line2}', '{city}, {region} {postalCode}', '{phone}'],
  ),
];

const Map<String, String> _saved = {
  'name': 'Sam Rivera',
  'line1': '12 Long Street',
  'postalCode': '10115',
  'city': 'Berlin',
};

/// A place for the sample, and the question of the system for the permission.
Future<MonoAddressFieldPin> _locate() async {
  await Future<void>.delayed(const Duration(seconds: 1));
  return const MonoAddressFieldPin(latitude: 5.6, longitude: -0.19, accuracy: 12);
}

class _Delivery extends StatefulWidget {
  const _Delivery();

  @override
  State<_Delivery> createState() => _DeliveryState();
}

class _DeliveryState extends State<_Delivery> {
  static const Locale _home = Locale('en', 'GH');
  final MonoAddressFieldController _controller = MonoAddressFieldController();
  MonoAddressFieldValue _value = const MonoAddressFieldValue(country: 'GH', values: {'name': 'Sam Rivera'});
  bool _isSent = false;

  @override
  Widget build(BuildContext context) {
    final format = _formats.where((format) => format.country == _value.country).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: context.mono.space.x4,
      children: [
        MonoAddressField(
          label: 'Delivery address',
          formats: _formats,
          controller: _controller,
          value: _value,
          onChanged: (next) => setState(() {
            _value = next;
            _isSent = false;
          }),
          locale: _home,
          location: _value.country == 'GH'
              ? MonoAddressFieldLocationSpec(
                  label: 'Location for the courier',
                  areas: (values) => _optionsOf(_areas[values['region']] ?? const []),
                  pin: true,
                  pinHelp: 'Only the courier of this order sees the pin.',
                  locate: _locate,
                )
              : null,
        ),
        MonoButton(
          variant: MonoButtonVariant.primary,
          onPressed: () {
            if (_controller.check()) setState(() => _isSent = true);
          },
          child: const Text('Continue'),
        ),
        MonoText(
          _isSent ? 'The address is complete.' : 'The address in its format:',
          size: MonoTextSize.small,
          color: MonoTextColor.secondary,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in format?.linesOf(context, _value.values, locale: _home) ?? const <MonoAddressFieldLine>[])
              MonoText(line.text, size: MonoTextSize.small, locale: line.locale),
          ],
        ),
      ],
    );
  }
}

final page = GalleryPage(
  title: 'Address field',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const GallerySection(title: 'The country sets the fields', children: [_Delivery()]),
      GallerySection(
        title: 'An error of the server',
        children: [
          MonoAddressField(
            label: 'Delivery address',
            formats: _formats,
            locale: const Locale('en', 'DE'),
            initialValue: const MonoAddressFieldValue(country: 'DE', values: {..._saved, 'phone': '+4930123456'}),
            errors: const {'postalCode': 'We do not deliver to this postal code.'},
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoAddressField(
            label: 'Billing address',
            formats: _formats,
            initialValue: const MonoAddressFieldValue(country: 'DE', values: _saved),
            enabled: false,
            disabledReason: 'The invoice has this address. Make a new invoice to change it.',
          ),
        ],
      ),
    ],
  ),
);
