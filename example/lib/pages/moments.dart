import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
// An app does not need these tables: a component starts its haptic and its sound itself.
// ignore: implementation_imports
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../gallery.dart';
import '../settings.dart';

final page = GalleryPage(title: 'Moments', group: GalleryGroup.feedback, builder: (context) => const _Page());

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

  /// The state of the moments with a state, for example the last toggle was on.
  final Set<MonoMoment> _on = {};
  Timer? _ring;

  @override
  void deactivate() {
    // The ring has no control on the next page.
    if (_ring != null) _emit(MonoMoment.ring, 'off');
    _ring?.cancel();
    _ring = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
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
    final isOn = _ring == null;
    _ring?.cancel();
    setState(() {
      _ring = isOn
          ? Timer(RingTimes.lead + RingTimes.limit, () {
              if (mounted) setState(() => _ring = null);
            })
          : null;
    });
    _emit(MonoMoment.ring, isOn ? null : 'off');
  }

  @override
  Widget build(BuildContext context) {
    final settings = GallerySettings.maybeOf(context);
    return settings == null
        ? ListenableBuilder(listenable: _own, builder: (context, _) => _content(context, _own))
        : _content(context, settings);
  }

  Widget _content(BuildContext context, GallerySettings settings) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GallerySection(
          title: 'Feel and hear them',
          children: [
            const MonoText(
              'Press a moment to play it. If you feel or hear nothing, examine the silent switch, the volume, and the haptics '
              'in the settings of the device.',
              color: MonoTextColor.secondary,
            ),
            MonoSwitch(label: 'Haptics', value: settings.haptics, onChanged: (value) => settings.haptics = value),
            const MonoText('Sounds', size: MonoTextSize.small, color: MonoTextColor.muted),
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
        GallerySection(
          title: 'All moments',
          children: [
            MonoList(
              label: 'All moments',
              children: [
                for (final moment in MonoMoment.values)
                  MonoListRow.button(
                    key: ValueKey(moment),
                    title: _nameOf(moment),
                    text: [?momentUses[moment], _outputOf(moment, settings)].join('\n'),
                    badge: switch (moment) {
                      MonoMoment.ring when _ring != null => const MonoBadge('Press to stop', tone: MonoTone.warning),
                      _ when _on.contains(moment) => const MonoBadge('On', tone: MonoTone.success),
                      _ => null,
                    },
                    onPressed: () => _play(moment),
                  ),
              ],
            ),
          ],
        ),
        SizedBox(height: mono.space.x4),
      ],
    );
  }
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
