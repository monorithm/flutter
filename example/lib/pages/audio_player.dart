import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/media.dart';

import '../gallery.dart';
import '../media/sample_playback.dart';

final page = GalleryPage(title: 'Audio player', group: GalleryGroup.media, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  static const Duration _length = Duration(seconds: 14);
  final List<double> _first = samplePeaks(14, 1);
  final List<double> _second = samplePeaks(9, 4);
  final List<SampleSound> _sounds = [
    SampleSound(14),
    SampleSound(9),
    SampleSound(9),
    SampleSound(9, kind: SampleKind.slow),
    SampleSound(42, kind: SampleKind.broken),
    SampleSound(14),
    SampleSound(14),
  ];

  @override
  void dispose() {
    for (final sound in _sounds) {
      sound.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      GallerySection(
        title: 'Voice notes: one item plays at a time',
        children: [
          MonoAudioPlayer(label: 'Voice note, 12 May', playback: _sounds[0], peaks: _first),
          MonoAudioPlayer(label: 'Voice note, 13 May', playback: _sounds[1], peaks: _second),
        ],
      ),
      GallerySection(
        title: 'No waveform data',
        children: [MonoAudioPlayer(label: 'Interview', playback: _sounds[2])],
      ),
      GallerySection(
        title: 'Loading and failed, with the same size',
        children: [
          MonoAudioPlayer(label: 'Slow voice note', playback: _sounds[3]),
          MonoAudioPlayer(label: 'Broken voice note', playback: _sounds[4], duration: const Duration(seconds: 42)),
        ],
      ),
      GallerySection(
        title: 'In a small space',
        children: [
          SizedBox(
            width: 260,
            child: MonoAudioPlayer(label: 'Voice note, small', playback: _sounds[5], peaks: _first),
          ),
        ],
      ),
      GallerySection(
        title: 'The digits of a different language',
        children: [
          Localizations.override(
            context: context,
            locale: const Locale('ar', 'EG'),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: MonoAudioPlayer(
                label: '\u0631\u0633\u0627\u0644\u0629 \u0635\u0648\u062a\u064a\u0629',
                playback: _sounds[6],
                duration: _length,
                peaks: _first,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
