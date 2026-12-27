# The gallery of monorithm_ui

This app shows the parts of the package on a phone or a tablet. Each page shows one part. The controls at the top change the theme, the density, the direction, the text size, the contrast, and the motion.

## Start the gallery

1. Get the packages: `flutter pub get`.
2. Start the app on a device: `flutter run`.

## Hear the sounds

The page "Haptics and sound" plays each moment of the design. On iOS and Android, the file `lib/media/gallery_sounds.dart` is the sound player of this app. In a browser and on a computer, this app has no sound player.

## Add a page

1. Make the file `lib/pages/<name>.dart` with one page:

```dart
import 'package:flutter/widgets.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Button',
  group: GalleryGroup.actions,
  builder: (context) => const GallerySection(
    title: 'Sizes',
    children: [Text('The samples')],
  ),
);
```

2. In the folder of the package, write the list of the pages again: `dart run tool/exports.dart`.

A page scrolls, and it has margins. If the content fills the screen, for example an app shell, set `fillsScreen: true`.
