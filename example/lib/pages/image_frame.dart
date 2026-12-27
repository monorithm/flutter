import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../samples.dart';

final page = GalleryPage(title: 'Image frame', group: GalleryGroup.media, builder: (context) => const _Page());

class _Item extends StatelessWidget {
  const _Item({required this.name, required this.width, required this.child});

  final String name;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      SizedBox(width: width, child: child),
      Text(name, style: galleryStyle(context, MonoTextSize.caption, color: context.mono.color.fgMuted)),
    ],
  );
}

class _Page extends StatelessWidget {
  const _Page();

  static Widget _items(List<Widget> children) => Wrap(spacing: 12, runSpacing: 12, children: children);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Ratios',
        children: [
          _items(const [
            _Item(
              name: 'square, 1 : 1',
              width: 180,
              child: MonoImageFrame(
                alt: 'Hills at noon',
                ratio: MonoImageFrameRatio.square,
                image: SampleImage(1),
                first: true,
              ),
            ),
            _Item(
              name: 'portrait, 4 : 5',
              width: 180,
              child: MonoImageFrame(alt: 'Hills in the morning', image: SampleImage(2, height: 1000)),
            ),
            _Item(
              name: 'story, 9 : 16',
              width: 140,
              child: MonoImageFrame(
                alt: 'Hills in the evening',
                ratio: MonoImageFrameRatio.story,
                image: SampleImage(3, width: 720, height: 1280),
              ),
            ),
            _Item(
              name: 'wide, 16 : 9',
              width: 320,
              child: MonoImageFrame(
                alt: 'Hills in the rain',
                ratio: MonoImageFrameRatio.wide,
                image: SampleImage(4, width: 1280, height: 720),
              ),
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'States',
        children: [
          _items(const [
            _Item(
              name: 'Loading',
              width: 180,
              child: MonoImageFrame(alt: 'Hills', ratio: MonoImageFrameRatio.square, image: null),
            ),
            _Item(
              name: 'Loaded, with a thumbnail',
              width: 180,
              child: MonoImageFrame(
                alt: 'Hills',
                ratio: MonoImageFrameRatio.square,
                thumbnail: SampleImage(5, width: 80, height: 80),
                image: SampleImage(5),
              ),
            ),
            _Item(
              name: 'Failed',
              width: 180,
              child: MonoImageFrame(alt: 'Hills', ratio: MonoImageFrameRatio.square, image: BrokenImage()),
            ),
            _Item(
              name: 'Processing',
              width: 180,
              child: MonoImageFrame(alt: 'Hills', ratio: MonoImageFrameRatio.square, image: null, processing: true),
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Thumbnails, with the medium radius',
        children: [
          _items([
            for (final seed in [6, 7, 8])
              _Item(
                name: 'Loaded',
                width: 64,
                child: MonoImageFrame(alt: 'Hills', radius: MonoImageFrameRadius.md, image: SampleImage(seed)),
              ),
            const _Item(
              name: 'Failed',
              width: 64,
              child: MonoImageFrame(alt: 'Hills', radius: MonoImageFrameRadius.md, image: BrokenImage()),
            ),
            const _Item(
              name: 'Processing',
              width: 64,
              child: MonoImageFrame(alt: 'Hills', radius: MonoImageFrameRadius.md, image: null, processing: true),
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'The same photo on a card and on a page',
        children: [
          const _Item(
            name: 'The card: square, 1 : 1',
            width: 140,
            child: MonoImageFrame(
              alt: 'Hills in the snow',
              ratio: MonoImageFrameRatio.square,
              image: SampleImage(9, height: 1000),
              heroTag: 'hills/1',
            ),
          ),
          MonoButton(
            onPressed: () => Navigator.of(context).push(MonoPageRoute<void>(builder: (context) => const _PhotoPage())),
            child: const Text('Open the page'),
          ),
        ],
      ),
    ],
  );
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.mono.color.bg,
    child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const MonoImageFrame(alt: 'Hills in the snow', image: SampleImage(9, height: 1000), heroTag: 'hills/1'),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: MonoButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back to the card')),
          ),
        ],
      ),
    ),
  );
}
