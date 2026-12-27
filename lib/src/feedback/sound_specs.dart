// The voice, the rooms, and the notes of the sounds. The values are the ones of `sounds` in the feedback file of the design.
// test/feedback/sound_specs_test.dart fails if a value is different.
import 'feedback.g.dart';

/// The voice of all sounds: the harmonic partials of a note, and its envelope. The times are in ms.
abstract final class SoundVoice {
  /// The frequency of the pitch A4, in Hz.
  static const double a4 = 440;

  /// How much faster a higher partial decays.
  static const double partialDamping = 0.12;

  /// The difference between the outer oscillators of a partial, in cents.
  static const double unisonCents = 5;

  /// The number of the oscillators of a partial.
  static const double unisonVoices = 3;

  /// Above this frequency, a partial becomes quieter.
  static const double tiltHz = 1100;

  /// How much later a higher partial starts.
  static const double bloom = 1;

  /// The time to the full level.
  static const double attackMs = 40;

  /// The time to silence at the end of a note.
  static const double releaseMs = 60;

  /// The fade at the end of a sound.
  static const double fadeOutMs = 60;

  /// Below this frequency, a sound has no output.
  static const double lowCutHz = 55;

  /// The ratio of each partial to the pitch, and its level.
  static const List<(double, double)> partials = [
    (1, 1),
    (2, 0.85),
    (3, 0.72),
    (4, 0.62),
    (5, 0.55),
    (6, 0.5),
    (7, 0.45),
    (8, 0.41),
    (9, 0.37),
    (10, 0.34),
    (11, 0.31),
    (12, 0.28),
    (13, 0.25),
    (14, 0.22),
    (15, 0.2),
    (16, 0.18),
    (17, 0.16),
    (18, 0.14),
    (19, 0.12),
    (20, 0.1),
  ];
}

/// The room of the reverb of a sound.
enum SoundRoom {
  /// The room small.
  small(rt60Ms: 800, preDelayMs: 6, wetDb: -10, width: 0.8, hfRatio: 0.45),

  /// The room hall.
  hall(rt60Ms: 2000, preDelayMs: 16, wetDb: -5, width: 0.8, hfRatio: 0.35),

  /// The room large.
  large(rt60Ms: 3500, preDelayMs: 24, wetDb: -4, width: 0.8, hfRatio: 0.3);

  const SoundRoom({
    required this.rt60Ms,
    required this.preDelayMs,
    required this.wetDb,
    required this.width,
    required this.hfRatio,
  });

  /// The time in which the reverb becomes 60 dB quieter.
  final double rt60Ms;

  /// The time before the reverb starts.
  final double preDelayMs;

  /// The level of the reverb, relative to the notes.
  final double wetDb;

  /// The width of the reverb, from 0 to 1.
  final double width;

  /// The time for a high frequency, relative to [rt60Ms].
  final double hfRatio;
}

/// One note of a sound.
final class SoundNote {
  /// A note that starts at [startMs] and has the length [lengthMs].
  const SoundNote(
    this.startMs,
    this.pitch,
    this.lengthMs, {
    this.pan = 0,
    this.gainDb = 0,
    this.decayMs,
    this.attackMs,
  });

  /// The time from the start of the sound.
  final double startMs;

  /// The name of the pitch, for example `C#4`.
  final String pitch;

  /// The length.
  final double lengthMs;

  /// The place, from -1 (left) to 1 (right).
  final double pan;

  /// The level, relative to the sound.
  final double gainDb;

  /// The time of the decay, or null for the one of the sound.
  final double? decayMs;

  /// The time to the full level, or null for the one of the sound.
  final double? attackMs;
}

/// The parameters of one sound.
final class SoundSpec {
  /// The parameters of a sound with [notes].
  const SoundSpec({
    required this.decayMs,
    required this.gainDb,
    required this.room,
    this.attackMs,
    this.releaseMs,
    required this.notes,
  });

  /// The time of the decay of a note.
  final double decayMs;

  /// The level of the sound.
  final double gainDb;

  /// The room.
  final SoundRoom room;

  /// The time to the full level of a note, or null for the one of the voice.
  final double? attackMs;

  /// The time to silence at the end of a note, or null for the one of the voice.
  final double? releaseMs;

  /// The notes.
  final List<SoundNote> notes;
}

/// The parameters of each sound. The length of its tail and of its cycle are in [FeedbackSound].
const Map<FeedbackSound, SoundSpec> soundSpecs = {
  FeedbackSound.success: SoundSpec(
    decayMs: 260,
    gainDb: -21.69,
    room: SoundRoom.hall,
    notes: [
      SoundNote(0, 'B2', 140, gainDb: -3),
      SoundNote(0, 'B3', 140, pan: 0.35, gainDb: -6),
      SoundNote(0, 'F#4', 140, pan: -0.35, gainDb: -6),
      SoundNote(0, 'B4', 140, pan: 0.55, gainDb: -8),
      SoundNote(150, 'E2', 250),
      SoundNote(150, 'E3', 250, pan: -0.35, gainDb: -3),
      SoundNote(150, 'B3', 250, pan: 0.35, gainDb: -5),
      SoundNote(150, 'E4', 250, pan: -0.55, gainDb: -5),
      SoundNote(150, 'G#4', 250, pan: 0.55, gainDb: -7),
      SoundNote(150, 'B4', 250, pan: -0.7, gainDb: -8),
      SoundNote(150, 'E5', 250, pan: 0.7, gainDb: -10),
      SoundNote(150, 'F#5', 250, pan: 0.2, gainDb: -12),
    ],
  ),
  FeedbackSound.warning: SoundSpec(
    decayMs: 220,
    gainDb: -21.92,
    room: SoundRoom.hall,
    notes: [
      SoundNote(0, 'C#3', 180),
      SoundNote(0, 'C#4', 180, pan: -0.4, gainDb: -3),
      SoundNote(0, 'G#4', 180, pan: 0.4, gainDb: -3),
      SoundNote(0, 'C#5', 180, pan: -0.6, gainDb: -5),
      SoundNote(0, 'G#5', 180, pan: 0.6, gainDb: -8),
      SoundNote(200, 'C#3', 200),
      SoundNote(200, 'C#4', 200, pan: -0.4, gainDb: -3),
      SoundNote(200, 'G#4', 200, pan: 0.4, gainDb: -3),
      SoundNote(200, 'C#5', 200, pan: -0.6, gainDb: -5),
      SoundNote(200, 'G#5', 200, pan: 0.6, gainDb: -8),
    ],
  ),
  FeedbackSound.error: SoundSpec(
    decayMs: 260,
    gainDb: -21.06,
    room: SoundRoom.hall,
    notes: [
      SoundNote(0, 'B2', 140, gainDb: -3),
      SoundNote(0, 'B3', 140, pan: 0.35, gainDb: -6),
      SoundNote(0, 'F#4', 140, pan: -0.35, gainDb: -6),
      SoundNote(0, 'B4', 140, pan: 0.55, gainDb: -8),
      SoundNote(150, 'G#2', 250),
      SoundNote(150, 'G#3', 250, pan: -0.4, gainDb: -3),
      SoundNote(150, 'G#4', 250, pan: 0.4, gainDb: -4),
      SoundNote(150, 'G#5', 250, gainDb: -8),
    ],
  ),
  FeedbackSound.notify: SoundSpec(
    decayMs: 420,
    gainDb: -22.62,
    room: SoundRoom.hall,
    attackMs: 80,
    notes: [
      SoundNote(0, 'F#2', 600),
      SoundNote(0, 'F#3', 600, pan: -0.35, gainDb: -3),
      SoundNote(0, 'C#4', 600, pan: 0.35, gainDb: -5),
      SoundNote(0, 'F#4', 600, pan: -0.55, gainDb: -5),
      SoundNote(0, 'C#5', 600, pan: 0.55, gainDb: -7),
      SoundNote(0, 'F#5', 600, pan: -0.7, gainDb: -9),
      SoundNote(0, 'G#5', 600, pan: 0.7, gainDb: -11),
      SoundNote(200, 'G#5', 400, pan: 0.4, gainDb: -10),
    ],
  ),
  FeedbackSound.send: SoundSpec(
    decayMs: 200,
    gainDb: -19.47,
    room: SoundRoom.hall,
    attackMs: 25,
    notes: [
      SoundNote(0, 'B2', 220),
      SoundNote(0, 'B3', 220, pan: 0.35, gainDb: -3),
      SoundNote(0, 'F#4', 220, pan: -0.35, gainDb: -3),
      SoundNote(0, 'B4', 220, pan: 0.55, gainDb: -5),
      SoundNote(60, 'F#5', 160, pan: 0.5, gainDb: -8),
      SoundNote(60, 'B5', 160, pan: -0.5, gainDb: -10),
    ],
  ),
  FeedbackSound.toggle: SoundSpec(
    decayMs: 45,
    gainDb: -23.94,
    room: SoundRoom.small,
    attackMs: 6,
    releaseMs: 20,
    notes: [
      SoundNote(0, 'E2', 90),
      SoundNote(0, 'E3', 90, pan: -0.35, gainDb: -3),
      SoundNote(0, 'B3', 90, pan: 0.35, gainDb: -5),
      SoundNote(0, 'E4', 90, pan: -0.55, gainDb: -5),
    ],
  ),
  FeedbackSound.select: SoundSpec(
    decayMs: 38,
    gainDb: -22.83,
    room: SoundRoom.small,
    attackMs: 6,
    releaseMs: 20,
    notes: [
      SoundNote(0, 'F#2', 70),
      SoundNote(0, 'F#3', 70, pan: -0.35, gainDb: -3),
      SoundNote(0, 'C#4', 70, pan: 0.35, gainDb: -5),
      SoundNote(0, 'F#4', 70, pan: -0.55, gainDb: -5),
    ],
  ),
  FeedbackSound.ring: SoundSpec(
    decayMs: 420,
    gainDb: -18.09,
    room: SoundRoom.large,
    attackMs: 30,
    notes: [
      SoundNote(0, 'E2', 400),
      SoundNote(0, 'E3', 400, pan: -0.35, gainDb: -3),
      SoundNote(0, 'B3', 400, pan: 0.35, gainDb: -5),
      SoundNote(0, 'E4', 400, pan: -0.55, gainDb: -8),
      SoundNote(0, 'G#4', 400, pan: 0.55, gainDb: -12),
      SoundNote(400, 'E2', 800),
      SoundNote(400, 'E3', 800, pan: -0.35, gainDb: -3),
      SoundNote(400, 'B3', 800, pan: 0.35, gainDb: -5),
      SoundNote(400, 'E4', 800, pan: -0.55, gainDb: -8),
      SoundNote(400, 'G#4', 800, pan: 0.55, gainDb: -12),
      SoundNote(1200, 'B2', 1800, gainDb: -6, attackMs: 60),
      SoundNote(1200, 'B3', 1800, pan: 0.35, gainDb: -9, attackMs: 60),
      SoundNote(1200, 'F#4', 1800, pan: -0.45, gainDb: -12, attackMs: 60),
      SoundNote(1200, 'B4', 1800, pan: 0.55, gainDb: -18, attackMs: 60),
      SoundNote(3000, 'C#3', 400),
      SoundNote(3000, 'C#4', 400, pan: -0.4, gainDb: -3),
      SoundNote(3000, 'G#4', 400, pan: 0.4, gainDb: -6),
      SoundNote(3000, 'C#5', 400, pan: -0.55, gainDb: -12),
      SoundNote(3400, 'C#3', 400),
      SoundNote(3400, 'C#4', 400, pan: -0.4, gainDb: -3),
      SoundNote(3400, 'G#4', 400, pan: 0.4, gainDb: -6),
      SoundNote(3400, 'C#5', 400, pan: -0.55, gainDb: -12),
      SoundNote(3800, 'B2', 800, gainDb: -6, attackMs: 60),
      SoundNote(3800, 'B3', 800, pan: 0.35, gainDb: -9, attackMs: 60),
      SoundNote(3800, 'F#4', 800, pan: -0.45, gainDb: -12, attackMs: 60),
      SoundNote(3800, 'B4', 800, pan: 0.55, gainDb: -18, attackMs: 60),
      SoundNote(4600, 'E2', 1400, gainDb: -6, attackMs: 60),
      SoundNote(4600, 'E3', 1400, pan: -0.35, gainDb: -9, attackMs: 60),
      SoundNote(4600, 'B3', 1400, pan: 0.35, gainDb: -11, attackMs: 60),
      SoundNote(4600, 'E4', 1400, pan: -0.55, gainDb: -14, attackMs: 60),
      SoundNote(4600, 'G#4', 1400, pan: 0.55, gainDb: -18, attackMs: 60),
      SoundNote(0, 'G#4', 400, pan: 0.1, decayMs: 600, attackMs: 30),
      SoundNote(400, 'B4', 400, pan: 0.1, decayMs: 600, attackMs: 30),
      SoundNote(800, 'E5', 400, pan: 0.1, gainDb: -6, decayMs: 600, attackMs: 50),
      SoundNote(1200, 'C#5', 1000, pan: 0.1, gainDb: -5, decayMs: 600, attackMs: 60),
      SoundNote(3000, 'C#5', 400, pan: 0.1, decayMs: 600, attackMs: 30),
      SoundNote(3400, 'B4', 400, pan: 0.1, decayMs: 600, attackMs: 30),
      SoundNote(3800, 'G#4', 400, pan: 0.1, gainDb: -6, decayMs: 600, attackMs: 50),
      SoundNote(4200, 'F#4', 400, pan: 0.1, gainDb: -6, decayMs: 600, attackMs: 50),
      SoundNote(4600, 'E4', 1000, pan: 0.1, gainDb: -5, decayMs: 600, attackMs: 60),
    ],
  ),
  FeedbackSound.signature: SoundSpec(
    decayMs: 600,
    gainDb: -18.14,
    room: SoundRoom.hall,
    attackMs: 120,
    notes: [
      SoundNote(0, 'E2', 900, gainDb: -2),
      SoundNote(0, 'E3', 900, pan: -0.3, gainDb: -3),
      SoundNote(120, 'B3', 780, pan: 0.4, gainDb: -3),
      SoundNote(120, 'E4', 780, pan: -0.5, gainDb: -2),
      SoundNote(240, 'G#4', 660, pan: 0.6, gainDb: -4),
      SoundNote(240, 'B4', 660, pan: -0.7, gainDb: -5),
      SoundNote(360, 'E5', 540, pan: 0.75, gainDb: -7),
      SoundNote(360, 'F#5', 540, pan: -0.75, gainDb: -9),
      SoundNote(480, 'G#5', 420, pan: 0.3, gainDb: -10),
    ],
  ),
};
