import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';
import '../media/sample_playback.dart';

final page = GalleryPage(title: 'Feed video', group: GalleryGroup.media, builder: (context) => const _Page());

const _long = 'The workshop makes each bag by hand. One person cuts the leather, and a different person sews it. ';

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _isSaved = false;
  String _feed = 'you';

  List<Widget> get _actions => [
    MonoFeedAction(
      label: 'Save, ${_isSaved ? '1,205' : '1,204'} saves',
      icon: const MonoIcon(MonoIcons.save),
      pressedIcon: const MonoIcon(MonoIcons.saveFilled),
      count: '1.2K',
      pressed: _isSaved,
      onPressed: () => setState(() => _isSaved = !_isSaved),
    ),
    MonoFeedAction(label: 'Comments, 128', icon: const MonoIcon(MonoIcons.comment), count: '128', onPressed: () {}),
    MonoFeedAction(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
  ];

  List<Widget> _information(String name, String text) => [
    MonoIdentityLine(name: name),
    Text(text),
    MonoButton(size: MonoButtonSize.sm, onPressed: () {}, child: const Text(r'Travel bag, $48')),
  ];

  Widget _post(String label, double hue, int seconds, {required String name, required String text}) => MonoFeedVideo(
    key: ValueKey(label),
    label: label,
    duration: Duration(seconds: seconds),
    poster: SamplePoster(hue),
    createPlayback: () => SampleVideo(seconds, hue: hue, aspectRatio: 9 / 16),
    heading: MonoSegmentedControl<String>(
      label: 'Feed',
      block: false,
      segments: const [
        MonoSegment(value: 'following', label: 'Following'),
        MonoSegment(value: 'you', label: 'For you'),
      ],
      value: _feed,
      onChanged: (feed) => setState(() => _feed = feed),
    ),
    information: _information(name, text),
    actions: _actions,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'A feed: the up and down keys go to the previous and the next post',
        children: [
          SizedBox(
            height: 640,
            child: MonoVideoFeed(
              label: _feed == 'you' ? 'For you' : 'Following',
              children: [
                _post('New travel bags, by Alex Kim', 210, 8, name: 'Alex Kim', text: 'New travel bags are available.'),
                _post('Morning light, by Sam Lee', 30, 6, name: 'Sam Lee', text: 'The workshop at six in the morning.'),
                _post('The hills, by Kai Ito', 130, 10, name: 'Kai Ito', text: 'A walk above the valley.'),
              ],
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'The data saver, and a video that cannot play',
        children: [
          SizedBox(
            width: 260,
            child: MonoFeedVideo(
              label: 'Data saver',
              poster: const SamplePoster(210),
              dataSaver: true,
              duration: const Duration(seconds: 45),
              createPlayback: () => SampleVideo(45, hue: 210, aspectRatio: 9 / 16),
              heading: const Text('For you'),
              information: const [MonoIdentityLine(name: 'Alex Kim')],
            ),
          ),
          SizedBox(
            width: 260,
            child: MonoFeedVideo(
              label: 'Failed',
              poster: const SamplePoster(0),
              createPlayback: () => SampleVideo(9, hue: 0, aspectRatio: 9 / 16, kind: SampleKind.broken),
              heading: const Text('For you'),
              information: const [MonoIdentityLine(name: 'Alex Kim')],
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'The ratio of the video: 1 to 1, and 16 to 9',
        children: [
          SizedBox(
            width: 300,
            child: MonoFeedVideo(
              label: 'The studio',
              poster: const SamplePoster(280, width: 640, height: 640),
              ratio: MonoImageFrameRatio.square,
              createPlayback: () => SampleVideo(6, hue: 280, aspectRatio: 1),
              heading: const Text('For you'),
              information: const [MonoIdentityLine(name: 'Alex Kim')],
            ),
          ),
          SizedBox(
            width: 460,
            child: MonoFeedVideo(
              label: 'The road',
              poster: const SamplePoster(60, width: 960, height: 540),
              ratio: MonoImageFrameRatio.wide,
              createPlayback: () => SampleVideo(6, hue: 60),
              heading: const Text('For you'),
              information: const [MonoIdentityLine(name: 'Kai Ito')],
              actions: _actions,
            ),
          ),
        ],
      ),
      GallerySection(
        title: 'A long text scrolls below the top row',
        children: [
          SizedBox(
            width: 260,
            child: MonoFeedVideo(
              label: 'How we make a bag',
              poster: const SamplePoster(30),
              createPlayback: () => SampleVideo(6, hue: 30, aspectRatio: 9 / 16),
              heading: const Text('For you'),
              information: _information('Sam Lee', _long * 6),
              actions: _actions,
            ),
          ),
        ],
      ),
    ],
  );
}
