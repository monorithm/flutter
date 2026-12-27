import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Dialog',
  group: GalleryGroup.overlays,
  builder: (context) => GallerySection(
    title: 'Variants',
    children: [
      Wrap(
        spacing: context.mono.space.x3,
        runSpacing: context.mono.space.x3,
        children: [
          Builder(
            builder: (context) => MonoButton(
              variant: MonoButtonVariant.primary,
              onPressed: () => unawaited(
                showMonoDialog(
                  context: context,
                  title: 'Publish this page?',
                  description: 'All people with the link can read it.',
                  confirmLabel: 'Publish page',
                  cancelLabel: 'Cancel',
                ),
              ),
              child: const Text('Publish'),
            ),
          ),
          Builder(
            builder: (context) => MonoButton(
              variant: MonoButtonVariant.destructive,
              onPressed: () => unawaited(
                showMonoDialog(
                  context: context,
                  variant: MonoDialogVariant.destructive,
                  title: 'Delete this file?',
                  description: 'The file goes to the trash for 30 days.',
                  confirmLabel: 'Delete file',
                  cancelLabel: 'Keep file',
                ),
              ),
              child: const Text('Delete'),
            ),
          ),
          Builder(
            builder: (context) => MonoButton(
              onPressed: () => unawaited(
                showMonoDialog(
                  context: context,
                  title: 'Send this message?',
                  description: 'The message goes to 24 people.',
                  confirmLabel: 'Send message',
                  cancelLabel: 'Cancel',
                  confirmEnabled: false,
                  confirmDisabledReason: 'Add a subject first',
                ),
              ),
              child: const Text('Confirm action disabled'),
            ),
          ),
        ],
      ),
    ],
  ),
);
