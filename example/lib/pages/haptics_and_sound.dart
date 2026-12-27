import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Haptics and sound', group: GalleryGroup.feedback, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  bool _haptics = true;
  MonoSoundLevel _sound = MonoSoundLevel.alerts;
  bool _records = false;
  bool _wifi = true;
  double _volume = 40;
  final List<String> _log = [];

  void _write(MonoMomentEvent event) => setState(() {
    _log.insert(0, '$event');
    if (_log.length > 5) _log.removeLast();
  });

  @override
  Widget build(BuildContext context) => MonoFeedbackOutput(
    haptics: _haptics,
    sound: _sound,
    isRecording: _records,
    child: MonoFeedback(
      onMoment: _write,
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GallerySection(
              title: 'The options of the user',
              children: [
                const MonoText(
                  'These options are only for this page, and the log shows its moments. An app gives its sound player with '
                  'MonoApp.soundPlayer. In a browser, this example app has none. The page Moments has all the moments.',
                  color: MonoTextColor.secondary,
                ),
                MonoSwitch(label: 'Haptics', value: _haptics, onChanged: (value) => setState(() => _haptics = value)),
                MonoSegmentedControl<MonoSoundLevel>(
                  label: 'Sound',
                  value: _sound,
                  onChanged: (value) => setState(() => _sound = value),
                  segments: const [
                    MonoSegment(value: MonoSoundLevel.off, label: 'Off'),
                    MonoSegment(value: MonoSoundLevel.alerts, label: 'Alerts'),
                    MonoSegment(value: MonoSoundLevel.all, label: 'All'),
                  ],
                ),
                MonoSwitch(
                  label: 'The microphone records',
                  value: _records,
                  onChanged: (value) => setState(() => _records = value),
                ),
              ],
            ),
            GallerySection(
              title: 'The moments of an app',
              children: [
                for (final moment in [
                  MonoMoment.success,
                  MonoMoment.warning,
                  MonoMoment.error,
                  MonoMoment.notify,
                  MonoMoment.send,
                  MonoMoment.launch,
                ])
                  MonoButton(
                    variant: MonoButtonVariant.secondary,
                    onPressed: () => MonoFeedback.emit(context, moment),
                    child: Text(moment.name),
                  ),
                MonoButton(onPressed: () => MonoFeedback.emit(context, MonoMoment.ring), child: const Text('ring')),
                MonoButton(
                  variant: MonoButtonVariant.secondary,
                  onPressed: () => MonoFeedback.emit(context, MonoMoment.ring, variant: 'off'),
                  child: const Text('Stop the ring'),
                ),
              ],
            ),
            GallerySection(
              title: 'The moments of a component',
              children: [
                MonoSwitch(label: 'Wi-Fi', value: _wifi, onChanged: (value) => setState(() => _wifi = value)),
                MonoSlider(
                  label: 'Volume',
                  value: _volume,
                  max: 100,
                  step: 10,
                  onChanged: (value) => setState(() => _volume = value),
                ),
              ],
            ),
            GallerySection(
              title: 'The last moments',
              children: [MonoText(_log.isEmpty ? 'No moment' : _log.join('\n'), color: MonoTextColor.muted)],
            ),
          ],
        ),
      ),
    ),
  );
}
