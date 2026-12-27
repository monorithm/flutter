import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import 'ir.dart';

/// The name of a member of an enum for an id of the design: toggle-on gives toggleOn.
String _name(String id) => id.replaceAllMapped(RegExp('-([a-z])'), (match) => match[1]!.toUpperCase());

Duration _ms(Object? value) => Duration(milliseconds: value as int);

void main() {
  final source = irFile('feedback.json');
  final moments = source['moments'] as Json;
  final haptics = source['haptics'] as Json;
  final sounds = source['sounds'] as Json;

  test('feedback/moments: each moment has its haptic and its sound', () {
    expect(MonoMoment.values, hasLength(15));
    expect(MonoMoment.values.map((m) => m.name), orderedEquals(moments.keys.map(_name)));
    expect(momentOutputs.keys, orderedEquals(MonoMoment.values));
    for (final (i, entry) in moments.values.cast<Json>().indexed) {
      final moment = MonoMoment.values[i];
      final output = momentOutputs[moment]!;
      final haptic = entry['haptic'];
      final (on, off) = haptic is Json ? (haptic['on'] as String, haptic['off'] as String?) : (haptic as String?, null);
      expect(output.haptic?.name, on == null ? null : _name(on));
      expect(output.hapticOff?.name, off == null ? null : _name(off));
      expect(output.sound?.name, entry['sound']);
    }
  });

  test('feedback/haptics: each pattern has its priority and its gap', () {
    expect(hapticMinGap, _ms(haptics['minGapMs']));
    final patterns = haptics['patterns'] as Json;
    expect(HapticPattern.values.map((p) => p.name), orderedEquals(patterns.keys.map(_name)));
    for (final (i, entry) in patterns.values.cast<Json>().indexed) {
      final pattern = HapticPattern.values[i];
      expect(pattern.priority, entry['priority']);
      expect(pattern.gap, _ms(entry['gapMs']));
    }
  });

  test('feedback/ring: the times of the ring', () {
    final ring = source['ring'] as Json;
    expect(RingTimes.cycle, _ms(ring['cycleMs']));
    expect(RingTimes.accents, (ring['accentsMs'] as List).map(_ms));
    expect(RingTimes.lead, _ms(ring['leadMs']));
    expect(RingTimes.limit, _ms(ring['limitMs']));
  });

  test('feedback/sounds: each sound has its level, priority, and times', () {
    expect(soundFade, _ms(sounds['fadeMs']));
    final entries = sounds['sounds'] as Json;
    expect(FeedbackSound.values.map((s) => s.name), orderedEquals(entries.keys.map(_name)));
    for (final (i, entry) in entries.values.cast<Json>().indexed) {
      final sound = FeedbackSound.values[i];
      expect(sound.level.name, entry['level']);
      expect(sound.priority, entry['priority']);
      expect(sound.gap, _ms(entry['gapMs']));
      expect(sound.tail, entry['tailMs'] == null ? null : _ms(entry['tailMs']));
      expect(sound.cycle, entry['cycleMs'] == null ? null : _ms(entry['cycleMs']));
      expect(sound.once, entry['once'] ?? false);
      for (final note in (entry['notes'] as List).cast<Json>()) {
        expect(sound.dry, greaterThanOrEqualTo(_ms(note['t']) + _ms(note['d'])));
      }
    }
    expect(FeedbackSound.send.dry, const Duration(milliseconds: 220));
  });
}
