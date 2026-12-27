import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

class _Stored extends StatefulWidget {
  const _Stored();

  @override
  State<_Stored> createState() => _StoredState();
}

class _StoredState extends State<_Stored> {
  String? _value = '+4930123456';

  @override
  Widget build(BuildContext context) {
    final value = _value;
    String text(Locale locale) => value == null ? 'none' : MonoPhoneField.format(value, locale: locale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x3,
      children: [
        MonoPhoneField(
          label: 'Phone number',
          locale: const Locale('en', 'DE'),
          value: value ?? '',
          onChanged: (next) => setState(() => _value = next),
        ),
        Text(
          'Value: ${value ?? 'none'}. In Germany: ${text(const Locale('de', 'DE'))}. '
          'In other countries: ${text(const Locale('fr', 'FR'))}.',
          style: galleryStyle(context, MonoTextSize.small, color: context.mono.color.fg2),
        ),
      ],
    );
  }
}

final page = GalleryPage(
  title: 'Phone field',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'The value in E.164', children: [_Stored()]),
      GallerySection(
        title: 'States',
        children: [
          GalleryFields([
            MonoPhoneField(label: 'Phone number', locale: Locale('en', 'GH'), name: 'phone'),
            MonoPhoneField(
              label: 'Mobile number',
              locale: Locale('fr', 'FR'),
              initialValue: '+33612345678',
              optional: true,
              help: 'The courier calls this number',
            ),
            MonoPhoneField(
              label: 'Phone number',
              locale: Locale('en', 'US'),
              initialValue: '+12025550143',
              error: 'An account with this number exists. Use a different number',
            ),
            MonoPhoneField(
              label: 'Phone number',
              locale: Locale('en', 'GB'),
              initialValue: '+447400123456',
              enabled: false,
              disabledReason: 'Finish the open orders first',
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Only some countries',
        children: [
          GalleryFields([
            MonoPhoneField(label: 'Phone number', countries: ['DE', 'AT', 'CH'], defaultCountry: 'AT'),
          ]),
        ],
      ),
      GallerySection(
        title: 'Right-to-left, with the digits of the locale',
        children: [
          GalleryFields([
            Directionality(
              textDirection: TextDirection.rtl,
              child: MonoPhoneField(
                label: '\u0631\u0642\u0645 \u0627\u0644\u0647\u0627\u062a\u0641',
                locale: Locale('ar', 'EG'),
                // The field accepts these digits. The default sample has the digits 0 to 9.
                placeholder: '\u0661\u0660\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667',
                help: '',
              ),
            ),
          ]),
        ],
      ),
    ],
  ),
);
