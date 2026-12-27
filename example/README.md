# The gallery of monorithm_ui

This app shows the parts of the package on a phone or a tablet. Each page shows one part. The controls at the top change the theme, the density, the direction, the text size, the contrast, and the motion.

## Start the gallery

1. Get the packages: `flutter pub get`.
2. Start the app on a device: `flutter run`.

## Hear the sounds

The page "Haptics and sound" plays each moment of the design. On iOS and Android, the file `lib/media/gallery_sounds.dart` is the sound player of this app. In a browser and on a computer, this app has no sound player.

## Examine all pages on a device

This command opens each page on a device, scrolls it to its end and back, and then opens the next one. It needs no touch.

`flutter run -t tool/tour.dart -d <device>`

The log gets one line for each page, with the scrolled distance and the number of slow and lost frames, and one line for each error. Each line starts with `TOUR `. The result also shows on the screen at the end.

- Before the start, set the automatic lock of a phone to Never. Turn off the low power mode, because it shows fewer frames.
- With `--dart-define=TOUR=all`, two more rounds follow: a text of 200 %, and a layout from right to left in the light theme.
- A debug build finds more errors. A build with `--profile` gives the true times of the frames.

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
