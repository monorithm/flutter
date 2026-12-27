import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

const _languages = [
  Locale('en'),
  Locale('de'),
  Locale('fr'),
  Locale('es'),
  Locale('pt'),
  Locale('ar'),
  Locale('hi'),
  Locale('ja'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  Locale('sw'),
  Locale('ha'),
  Locale('ak'),
];
const _system = [Locale('en', 'GB')];

class _Controlled extends StatefulWidget {
  const _Controlled();

  @override
  State<_Controlled> createState() => _ControlledState();
}

class _ControlledState extends State<_Controlled> {
  Locale _locale = const Locale('de', 'DE');

  @override
  Widget build(BuildContext context) => MonoLocalePicker(
    languages: _languages,
    regions: const ['GH', 'DE', 'EG', 'FR', 'IN', 'JP', 'KE', 'US'],
    systemLocales: _system,
    value: _locale,
    onChanged: (locale) => setState(() => _locale = locale),
    currency: 'EUR',
  );
}

final page = GalleryPage(
  title: 'Locale picker',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(title: 'The language and the region', children: [_Controlled()]),
      GallerySection(
        title: 'From the system, with no preview',
        children: [
          MonoLocalePicker(
            languages: [Locale('en'), Locale('fr')],
            regions: ['FR', 'GB', 'US'],
            systemLocales: _system,
            preview: false,
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoLocalePicker(
            languages: [Locale('en'), Locale('fr')],
            regions: ['FR', 'GB', 'US'],
            systemLocales: _system,
            initialValue: Locale('fr', 'FR'),
            enabled: false,
          ),
        ],
      ),
    ],
  ),
);
