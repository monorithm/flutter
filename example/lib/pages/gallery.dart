import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

final page = GalleryPage(title: 'Gallery', group: GalleryGroup.media, builder: (context) => const _Page());

const _texts = ['Front', 'Side with the zipper', 'Back', null, 'Inside pocket', 'Strap'];

final _photos = [
  for (final (index, text) in _texts.indexed)
    MonoGalleryPhoto(image: SampleImage(index + 1, width: 800, height: 1000), alt: text),
];
final _many = [
  for (var index = 0; index < 14; index++) MonoGalleryPhoto(image: SampleImage(index + 20, width: 800, height: 1000)),
];
const _square = [MonoGalleryPhoto(image: SampleImage(41)), MonoGalleryPhoto(image: SampleImage(42))];

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'Six photos: thumbnails and arrows, or a swipe and dots in a narrow window',
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: MonoGallery(title: 'Travel bag', photos: _photos, first: true),
          ),
        ],
      ),
      GallerySection(
        title: 'More than six photos: the counter only',
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: MonoGallery(title: 'Lamp', photos: _many, initialIndex: 3),
          ),
        ],
      ),
      const GallerySection(
        title: 'A square ratio, and one photo with no thumbnails',
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 24,
            children: [
              SizedBox(
                width: 268,
                child: MonoGallery(title: 'Cup', photos: _square, ratio: MonoImageFrameRatio.square),
              ),
              SizedBox(
                width: 268,
                child: MonoGallery(
                  title: 'Chair',
                  photos: [MonoGalleryPhoto(image: SampleImage(43))],
                  ratio: MonoImageFrameRatio.square,
                ),
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A photo that cannot load',
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: const MonoGallery(
              title: 'Vase',
              photos: [
                MonoGalleryPhoto(image: BrokenImage()),
                MonoGalleryPhoto(image: SampleImage(44, width: 800, height: 1000)),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}
