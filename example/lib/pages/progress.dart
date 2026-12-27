import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Progress', group: GalleryGroup.feedback, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  double _value = 0.32;
  bool _loading = true;
  Timer? _timer;

  void _start() {
    _timer?.cancel();
    setState(() => _value = 0);
    _timer = Timer.periodic(const Duration(milliseconds: 400), (timer) {
      setState(() => _value = math.min(1, _value + 0.04));
      if (_value == 1) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Bar',
        children: [
          MonoProgressBar(label: 'Uploading 3 photos', value: _value, resultLabel: 'Uploaded'),
          const MonoProgressBar(label: 'Uploading a file', value: 96, max: 240, valueText: '96 of 240 KB'),
          const MonoProgressBar(label: 'Preparing the export'),
          MonoButton(size: MonoButtonSize.sm, onPressed: _start, child: const Text('Start again')),
        ],
      ),
      const GallerySection(
        title: 'Spinner',
        children: [MonoSpinner(label: 'Saving')],
      ),
      GallerySection(
        title: 'Skeleton',
        children: [
          MonoSkeleton(
            label: 'Loading the profile',
            resultLabel: '1 profile',
            loading: _loading,
            shapes: Row(
              spacing: 12,
              children: [
                MonoSkeletonShape.media(
                  width: context.mono.size.avatarMd,
                  height: context.mono.size.avatarMd,
                  radius: context.mono.radius.full,
                ),
                const Expanded(
                  child: Column(
                    spacing: 8,
                    children: [MonoSkeletonShape(widthFactor: 0.5), MonoSkeletonShape(widthFactor: 0.75)],
                  ),
                ),
              ],
            ),
            child: Text('The profile is ready.', style: galleryStyle(context, MonoTextSize.body)),
          ),
          MonoButton(
            size: MonoButtonSize.sm,
            onPressed: () => setState(() => _loading = !_loading),
            child: Text(_loading ? 'Show the content' : 'Show the skeleton'),
          ),
        ],
      ),
    ],
  );
}
