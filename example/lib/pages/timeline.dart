import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Timeline', group: GalleryGroup.display, builder: (context) => const _Page());

const _steps = [
  MonoTimelineStep(label: 'Paid', date: '26 Oct, 09:14'),
  MonoTimelineStep(label: 'Processing', date: '26 Oct, 11:02'),
  MonoTimelineStep(label: 'Shipped', date: '27 Oct, 08:30', note: 'with the courier'),
];
const _started = [
  MonoTimelineStep(label: 'Paid', date: '26 Oct, 09:14'),
  MonoTimelineStep(label: 'Processing', date: 'Expected 26 Oct'),
  MonoTimelineStep(label: 'Shipped', date: 'Expected 27 Oct'),
];
const _expected = MonoTimelineStep(label: 'Delivered', date: 'Expected 28 Oct');
const _delivered = MonoTimelineStep(label: 'Delivered', date: '28 Oct, 15:40');

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'In progress',
        children: [
          MonoTimeline(label: 'Status of the first order', steps: [..._steps, _expected], current: 2),
        ],
      ),
      GallerySection(
        title: 'At its start',
        children: [
          MonoTimeline(label: 'Status of the second order', steps: [..._started, _expected], current: 0),
        ],
      ),
      GallerySection(
        title: 'Completed',
        children: [
          MonoTimeline(label: 'Status of the third order', steps: [..._steps, _delivered], current: 4),
        ],
      ),
    ],
  );
}
