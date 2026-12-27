import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';

import '../gallery.dart';
import '../media/sample_playback.dart';

final page = GalleryPage(title: 'Video player', group: GalleryGroup.media, builder: (context) => const _Page());

const _lines = [
  'The loom is ready.',
  'Each bag takes two days to make.',
  'We cut the handles from one piece of leather.\nThen we sew them by hand.',
  'The last step is the lining.',
];

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final SampleVideo _long = SampleVideo(45, captions: _lines);
  final SampleVideo _short = SampleVideo(4, hue: 40);
  final SampleVideo _tall = SampleVideo(8, hue: 130, aspectRatio: 9 / 16, captions: _lines);
  final SampleVideo _broken = SampleVideo(9, kind: SampleKind.broken);

  @override
  void dispose() {
    for (final video in [_long, _short, _tall, _broken]) {
      video.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'With captions',
        children: [
          MonoVideoPlayer(label: 'How we make a bag', playback: _long, hasCaptions: true, initialCaptions: true),
        ],
      ),
      GallerySection(
        title: 'A short video, for the end state',
        children: [MonoVideoPlayer(label: 'Morning light', playback: _short)],
      ),
      GallerySection(
        title: 'A small player, and a video with a different ratio',
        children: [
          SizedBox(
            width: 300,
            child: MonoVideoPlayer(label: 'A tall video', playback: _tall, hasCaptions: true, initialCaptions: true),
          ),
        ],
      ),
      GallerySection(
        title: 'Failed',
        children: [MonoVideoPlayer(label: 'A video that cannot play', playback: _broken)],
      ),
    ],
  );
}
