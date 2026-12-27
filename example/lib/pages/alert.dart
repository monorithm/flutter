import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Alert', group: GalleryGroup.feedback, builder: (context) => const _Page());

const _messages = [
  (MonoTone.info, 'A new version is available', 'The app installs it at the next start.'),
  (MonoTone.success, 'Your profile is complete', 'Other people can find you now.'),
  (MonoTone.warning, 'Your storage is almost full', 'Delete files, or get more storage.'),
  (MonoTone.danger, 'The payment did not complete', 'Use a different card, or try again.'),
];

final _retry = MonoAlertAction(label: 'Try again', onPressed: () {});

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _isOpen = true;

  static List<Widget> _spaced(List<Widget> alerts) => [Column(spacing: 12, children: alerts)];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Inline',
        children: _spaced([
          for (final (tone, title, text) in _messages)
            MonoAlert(tone: tone, title: title, text: text, action: tone == MonoTone.danger ? _retry : null),
        ]),
      ),
      GallerySection(
        title: 'Banner',
        children: _spaced([
          for (final (tone, title, text) in _messages)
            MonoAlert.banner(tone: tone, title: title, text: text, action: tone == MonoTone.danger ? _retry : null),
          const MonoAlert.banner(
            tone: MonoTone.neutral,
            icon: MonoIcon(MonoIcons.offline),
            title: 'You are offline',
            text: 'Your changes stay on this device.',
            blocking: true,
          ),
          if (_isOpen)
            MonoAlert.banner(
              title: 'A banner that closes',
              text: 'Press the close button.',
              secondLine: 'The text below it moves up.',
              onDismiss: () => setState(() => _isOpen = false),
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MonoButton(onPressed: () => setState(() => _isOpen = true), child: const Text('Show the banner')),
            ),
        ]),
      ),
      GallerySection(
        title: 'A stack of five banners: two show',
        children: [
          MonoAlertStack(
            dismissedLabel: 'You closed all the messages that you can close.',
            banners: [
              const MonoAlertBanner(
                id: 'verified',
                tone: MonoTone.success,
                title: 'Your account is verified',
                text: 'You can use all the functions.',
                dismissible: true,
              ),
              const MonoAlertBanner(
                id: 'offline',
                tone: MonoTone.neutral,
                icon: MonoIcon(MonoIcons.offline),
                title: 'You are offline',
                text: 'Your changes stay on this device.',
                dismissible: true,
              ),
              const MonoAlertBanner(
                id: 'version',
                title: 'A new version is available',
                text: 'The app installs it at the next start.',
                dismissible: true,
              ),
              const MonoAlertBanner(
                id: 'storage',
                tone: MonoTone.warning,
                title: 'Your storage is almost full',
                text: 'Delete files, or get more storage.',
                dismissible: true,
              ),
              MonoAlertBanner(
                id: 'payment',
                tone: MonoTone.danger,
                title: 'The payment did not complete',
                text: 'Use a different card, or try again.',
                action: _retry,
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Action below the text at each width',
        children: [
          MonoAlert(
            tone: MonoTone.warning,
            title: 'Your storage is almost full',
            text: 'Delete files, or get more storage.',
            action: MonoAlertAction(label: 'Get more storage', onPressed: () {}),
            actionBelow: true,
          ),
        ],
      ),
    ],
  );
}
