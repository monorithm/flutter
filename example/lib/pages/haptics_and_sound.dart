import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
// An app does not need these tables: a component starts its haptic and its sound itself.
// ignore: implementation_imports
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../gallery.dart';
import '../settings.dart';

final page = GalleryPage(title: 'Haptics and sound', group: GalleryGroup.feedback, builder: (context) => const _Page());

/// The use of each moment, in one sentence. The list below has all the moments of the design, also one with no sentence here.
const Map<MonoMoment, String> momentUses = {
  MonoMoment.press: 'The user presses a button or a row.',
  MonoMoment.toggle: 'A switch or a checkbox changes to on or to off.',
  MonoMoment.select: 'The user selects a different value, for example a tab or a step of a slider.',
  MonoMoment.dragStart: 'An item starts to follow the finger.',
  MonoMoment.threshold: 'A gesture goes across the point where a release does an action.',
  MonoMoment.snap: 'An item goes to its place after a release.',
  MonoMoment.open: 'A sheet, a dialog, or a menu opens.',
  MonoMoment.close: 'A sheet, a dialog, or a menu closes.',
  MonoMoment.success: 'A task is complete.',
  MonoMoment.warning: 'The user must see a condition, and nothing failed.',
  MonoMoment.error: 'An action failed, or the system refused an input.',
  MonoMoment.notify: 'New content is here.',
  MonoMoment.send: 'A message or a post goes out.',
  MonoMoment.ring: 'A call or an alarm needs the user immediately.',
  MonoMoment.launch: 'The app starts.',
};

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final GallerySettings _own = GallerySettings();
  final List<String> _log = [];
  bool _records = false;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _write(MonoMomentEvent event) {
    // The ring that stops with this page has no log.
    if (!mounted) return;
    setState(() {
      _log.insert(0, '$event');
      if (_log.length > 5) _log.removeLast();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = GallerySettings.maybeOf(context);
    return settings == null
        ? ListenableBuilder(listenable: _own, builder: (context, _) => _content(_own))
        : _content(settings);
  }

  Widget _content(GallerySettings settings) => MonoFeedbackOutput(
    haptics: settings.haptics,
    sound: settings.sound,
    isRecording: _records,
    child: MonoFeedback(
      onMoment: _write,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GallerySection(
            title: 'The options of the user',
            children: [
              MonoText(
                settings.soundPlayer == null
                    ? 'This device has no sound player, thus you hear no sound here.'
                    : 'If you feel or hear nothing, examine the silent switch, the volume, and the haptics in the settings of '
                          'the device.',
                color: MonoTextColor.secondary,
              ),
              GalleryFields([
                MonoSwitch(label: 'Haptics', value: settings.haptics, onChanged: (value) => settings.haptics = value),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: context.mono.space.x2,
                  children: [
                    // The options have this name for a screen reader.
                    const ExcludeSemantics(
                      child: MonoText('Sounds', size: MonoTextSize.small, color: MonoTextColor.muted),
                    ),
                    MonoSegmentedControl<MonoSoundLevel>(
                      label: 'Sounds',
                      value: settings.sound,
                      onChanged: (value) => settings.sound = value,
                      segments: [
                        for (final MapEntry(key: level, value: name) in soundLevels.entries)
                          MonoSegment(value: level, label: name),
                      ],
                    ),
                  ],
                ),
                MonoSwitch(
                  label: 'The microphone records',
                  help: 'No haptic and no sound starts during a record.',
                  value: _records,
                  onChanged: (value) => setState(() => _records = value),
                ),
              ]),
            ],
          ),
          GallerySection(
            title: 'All moments: press one to play it',
            children: [_Moments(settings: settings, records: _records)],
          ),
          const GallerySection(title: 'The moments of a component', children: [_Samples()]),
          GallerySection(
            title: 'The last moments',
            children: [MonoText(_log.isEmpty ? 'No moment' : _log.join('\n'), color: MonoTextColor.muted)],
          ),
        ],
      ),
    ),
  );
}

/// The list of the moments. A moment with two states changes its state at each press.
class _Moments extends StatefulWidget {
  const _Moments({required this.settings, required this.records});

  final GallerySettings settings;
  final bool records;

  @override
  State<_Moments> createState() => _MomentsState();
}

class _MomentsState extends State<_Moments> {
  /// The moments that are on, for example after a toggle to on.
  final Set<MonoMoment> _on = {};
  Timer? _ring;

  @override
  void didUpdateWidget(_Moments oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The ring stops with the start of a record.
    if (widget.records && !oldWidget.records) _forgetRing();
  }

  @override
  void deactivate() {
    // The ring has no control on the next page.
    if (_ring != null) _emit(MonoMoment.ring, 'off');
    _forgetRing();
    super.deactivate();
  }

  void _forgetRing() {
    _ring?.cancel();
    _ring = null;
  }

  void _emit(MonoMoment moment, String? variant) =>
      MonoFeedback.emit(context, moment, variant: variant, source: 'gallery');

  void _play(MonoMoment moment) {
    if (moment == MonoMoment.ring) return _playRing();
    if (momentOutputs[moment]?.hapticOff == null) return _emit(moment, null);
    final isOn = !_on.contains(moment);
    setState(() => isOn ? _on.add(moment) : _on.remove(moment));
    _emit(moment, isOn ? 'on' : 'off');
  }

  void _playRing() {
    final starts = _ring == null;
    setState(() {
      _forgetRing();
      if (starts && !widget.records) {
        _ring = Timer(RingTimes.lead + RingTimes.limit, () => setState(_forgetRing));
      }
    });
    _emit(MonoMoment.ring, starts ? null : 'off');
  }

  @override
  Widget build(BuildContext context) => MonoList(
    label: 'All moments',
    flush: true,
    children: [
      for (final moment in MonoMoment.values)
        MonoListRow.button(
          key: ValueKey(moment),
          title: _nameOf(moment),
          text: [?momentUses[moment], _outputOf(moment, widget.settings)].join('\n'),
          badge: switch (moment) {
            MonoMoment.ring when _ring != null => const MonoBadge('Press to stop', tone: MonoTone.warning),
            _ when _on.contains(moment) => const MonoBadge('On', tone: MonoTone.success),
            _ => null,
          },
          onPressed: () => _play(moment),
        ),
    ],
  );
}

/// Two components that start their moments themselves.
class _Samples extends StatefulWidget {
  const _Samples();

  @override
  State<_Samples> createState() => _SamplesState();
}

class _SamplesState extends State<_Samples> {
  bool _wifi = true;
  double _volume = 40;

  @override
  Widget build(BuildContext context) => GalleryFields([
    MonoSwitch(label: 'Wi-Fi', value: _wifi, onChanged: (value) => setState(() => _wifi = value)),
    MonoSlider(
      label: 'Volume',
      value: _volume,
      max: 100,
      step: 10,
      onChanged: (value) => setState(() => _volume = value),
    ),
  ]);
}

/// The name of a value of the design as text, for example "Drag start".
String _nameOf(Enum value) {
  final words = value.name.replaceAllMapped(RegExp('[A-Z]'), (match) => ' ${match[0]!.toLowerCase()}');
  return words[0].toUpperCase() + words.substring(1);
}

/// What the moment plays here. The names come from the design, and the cause tells why the device plays nothing.
String _outputOf(MonoMoment moment, GallerySettings settings) {
  final output = momentOutputs[moment];
  final haptic = output?.haptic;
  final sound = output?.sound;
  if (haptic == null && sound == null) return 'Plays nothing. The motion shows it.';

  final hasHaptic = haptic != null && _formsOf(haptic).isNotEmpty;
  final hasSound = sound != null && settings.soundPlayer != null;
  if (!hasHaptic && !hasSound) {
    return 'Plays nothing on this device. The design has ${[if (haptic != null) 'the haptic ${_nameOf(haptic).toLowerCase()}', if (sound != null) 'the sound ${_nameOf(sound).toLowerCase()}'].join(' and ')}.';
  }
  final parts = [
    if (haptic != null)
      hasHaptic
          ? 'Haptic: ${[haptic, ?output?.hapticOff].map((pattern) => _nameOf(pattern).toLowerCase()).join(', ')}'
                '${settings.haptics ? '' : ' (off)'}'
          : 'No haptic on this device',
    if (sound != null)
      hasSound ? 'Sound: ${_nameOf(sound).toLowerCase()}${_limitOf(sound, settings.sound)}' : 'No sound on this device',
  ];
  return '${parts.join('. ')}.';
}

/// The cause that the player does not play the sound now, or plays it only one time.
String _limitOf(FeedbackSound sound, MonoSoundLevel level) => level == MonoSoundLevel.off
    ? ' (off)'
    : level == MonoSoundLevel.alerts && sound.level == SoundLevel.all
    ? ' (only with All)'
    : sound.once
    ? ' (one time after each start of the app)'
    : '';

/// The forms of the haptic on this system. Only a phone and a tablet have haptics.
List<Enum> _formsOf(HapticPattern pattern) => switch (defaultTargetPlatform) {
  TargetPlatform.iOS when !kIsWeb => pattern.ios,
  TargetPlatform.android when !kIsWeb => pattern.android,
  _ => const [],
};
