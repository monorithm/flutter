import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Switch',
  group: GalleryGroup.inputs,
  builder: (context) => const GallerySection(
    title: 'States',
    children: [
      GalleryFields([
        MonoSwitch(label: 'Alerts', help: 'A message for each new comment', initialValue: true),
        MonoSwitch(label: 'Weekly summary'),
        MonoSwitch(label: 'Monthly summary', error: 'The change did not apply. Try again'),
        MonoSwitch(label: 'Location', enabled: false, disabledReason: 'The system does not permit the location'),
        MonoSwitch(
          label: 'Backup',
          initialValue: true,
          enabled: false,
          disabledReason: 'Your organization controls this option',
        ),
      ]),
    ],
  ),
);
