import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/sound_specs.dart';
import 'package:monorithm_ui/src/feedback/synth.dart';

import '../tokens/ir.dart';

/// The reference render of the design, at 48,000 Hz: the first 16 digits of the SHA-256 of the left samples and then the
/// right samples.
const _reference = {
  FeedbackSound.success: 'd0880e20bbcd79c9',
  FeedbackSound.warning: '9a1716095c537f0f',
  FeedbackSound.error: '34cf6e459d0913e4',
  FeedbackSound.notify: 'b8cd669fa55cf28d',
  FeedbackSound.send: 'acf73c5158859cf0',
  FeedbackSound.toggle: 'ebb0fb98c04e8cf5',
  FeedbackSound.select: '689983f2d6402194',
  FeedbackSound.ring: '8b740fae7f00bedd',
  FeedbackSound.signature: 'f482e95e5bd7478b',
};

void main() {
  test('the parameters are the ones of the design', () {
    final design = irFile('feedback.json')['sounds'] as Json;
    final voice = design['voice'] as Json;
    expect(voice, {
      'a4': SoundVoice.a4,
      'partials': [
        for (final (ratio, level) in SoundVoice.partials) [ratio, level],
      ],
      'partialDamping': SoundVoice.partialDamping,
      'unisonCents': SoundVoice.unisonCents,
      'unisonVoices': SoundVoice.unisonVoices,
      'tiltHz': SoundVoice.tiltHz,
      'bloom': SoundVoice.bloom,
      'attackMs': SoundVoice.attackMs,
      'releaseMs': SoundVoice.releaseMs,
      'fadeOutMs': SoundVoice.fadeOutMs,
      'lowCutHz': SoundVoice.lowCutHz,
    });
    expect(design['rooms'], {
      for (final room in SoundRoom.values)
        room.name: {
          'rt60Ms': room.rt60Ms,
          'preDelayMs': room.preDelayMs,
          'wetDb': room.wetDb,
          'width': room.width,
          'hfRatio': room.hfRatio,
        },
    });
    final sounds = design['sounds'] as Json;
    expect(sounds.keys, unorderedEquals(FeedbackSound.values.map((sound) => sound.name)));
    for (final MapEntry(:key, :value) in soundSpecs.entries) {
      final sound = sounds[key.name] as Json;
      expect(value.decayMs, sound['decayMs'], reason: key.name);
      expect(value.gainDb, sound['gainDb'], reason: key.name);
      expect(value.room.name, sound['room'], reason: key.name);
      expect(value.attackMs, sound['attackMs'], reason: key.name);
      expect(value.releaseMs, sound['releaseMs'], reason: key.name);
      final notes = (sound['notes'] as List).cast<Json>();
      expect(value.notes, hasLength(notes.length));
      for (final (index, note) in value.notes.indexed) {
        final expected = notes[index];
        expect(
          (note.startMs, note.pitch, note.lengthMs, note.pan, note.gainDb, note.decayMs, note.attackMs),
          (
            expected['t'],
            expected['pitch'],
            expected['d'],
            expected['pan'] ?? 0,
            expected['gainDb'] ?? 0,
            expected['decayMs'],
            expected['attackMs'],
          ),
          reason: '${key.name} $index',
        );
      }
    }
  });

  for (final MapEntry(key: sound, value: digits) in _reference.entries) {
    test('the samples of ${sound.name} are equal to the reference, bit for bit', () {
      final (left, right) = renderSound(sound);
      final time = sound.cycle ?? sound.dry + sound.tail!;
      expect(left, hasLength(time.inMilliseconds * 48));
      final bytes = BytesBuilder()
        ..add(left.buffer.asUint8List())
        ..add(right.buffer.asUint8List());
      expect(sha256.convert(bytes.takeBytes()).toString().substring(0, 16), digits);
    });
  }

  test('a sound starts and ends in silence, and it does not clip', () {
    for (final sound in [FeedbackSound.success, FeedbackSound.toggle]) {
      final (left, _) = renderSound(sound);
      expect(left.first.abs(), lessThan(1e-3));
      expect(left.last.abs(), lessThan(1e-6));
      expect(left.every((value) => value.abs() < 1), isTrue);
    }
  });

  test('the end of the ring goes on into its start with no step', () {
    final (left, _) = renderSound(FeedbackSound.ring);
    var largest = 0.0;
    for (var i = 1; i < left.length; i++) {
      final step = (left[i] - left[i - 1]).abs();
      if (step > largest) largest = step;
    }
    expect((left.first - left.last).abs(), lessThanOrEqualTo(largest));
  });

  test('the file has the header of a WAV file and all samples', () {
    final file = renderSoundFile(FeedbackSound.select);
    final data = ByteData.sublistView(file);
    expect(String.fromCharCodes(file.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(file.sublist(8, 16)), 'WAVEfmt ');
    expect(String.fromCharCodes(file.sublist(36, 40)), 'data');
    expect(data.getUint32(4, Endian.little), file.length - 8);
    expect(data.getUint16(22, Endian.little), 2);
    expect(data.getUint32(24, Endian.little), 48000);
    expect(data.getUint16(34, Endian.little), 16);
    expect(data.getUint32(40, Endian.little), 870 * 48 * 4);
    final (left, right) = renderSound(FeedbackSound.select);
    expect(data.getInt16(44 + 4000 * 4, Endian.little), closeTo(left[4000] * 32767, 0.51));
    expect(data.getInt16(46 + 4000 * 4, Endian.little), closeTo(right[4000] * 32767, 0.51));
  });

  test('the name of a pitch gives its frequency, and a wrong name is an error', () {
    expect(frequencyOf('A4'), 440);
    expect(frequencyOf('E2'), closeTo(82.407, 0.01));
    expect(frequencyOf('C#4'), closeTo(277.183, 0.01));
    expect(frequencyOf('Db4'), closeTo(277.183, 0.01));
    expect(() => frequencyOf('H4'), throwsArgumentError);
  });
}
