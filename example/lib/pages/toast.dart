import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Toast',
  group: GalleryGroup.feedback,
  builder: (context) {
    final gap = context.mono.space.x3;
    final toasts = MonoToasts.of(context);
    Widget row(List<Widget> buttons) => Wrap(spacing: gap, runSpacing: gap, children: buttons);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GallerySection(
          title: 'Tones',
          children: [
            row([
              MonoButton(
                onPressed: () =>
                    toasts.show(tone: MonoToastTone.info, title: 'A new comment', text: 'On the page Overview'),
                child: const Text('Info'),
              ),
              MonoButton(
                onPressed: () => toasts.show(tone: MonoToastTone.success, title: 'Changes saved'),
                child: const Text('Success'),
              ),
              MonoButton(
                onPressed: () => toasts.show(tone: MonoToastTone.warning, title: 'Your storage is almost full'),
                child: const Text('Warning'),
              ),
              MonoButton(
                onPressed: () => toasts.show(
                  tone: MonoToastTone.danger,
                  title: 'Changes not saved',
                  action: MonoToastAction(label: 'Try again', onPressed: () {}),
                ),
                child: const Text('Danger'),
              ),
            ]),
          ],
        ),
        GallerySection(
          title: 'Action and loading',
          children: [
            row([
              MonoButton(
                onPressed: () => toasts.show(
                  tone: MonoToastTone.success,
                  title: 'Item hidden',
                  action: MonoToastAction(label: 'Undo', onPressed: () {}),
                ),
                child: const Text('With an action'),
              ),
              MonoButton(
                onPressed: () async {
                  final toast = toasts.show(tone: MonoToastTone.loading, title: 'Uploading 3 photos');
                  await Future<void>.delayed(const Duration(seconds: 2));
                  toast.update(tone: MonoToastTone.success, title: '3 photos uploaded');
                },
                child: const Text('Loading, then the result'),
              ),
              MonoButton(variant: MonoButtonVariant.ghost, onPressed: toasts.closeAll, child: const Text('Close all')),
            ]),
          ],
        ),
      ],
    );
  },
);
