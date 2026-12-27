// The synthesis of the sounds: it calculates the samples of a sound from its parameters. There are no random values: the
// same parameters and the same rate give the same samples, on each device.
import 'dart:math' as math;
import 'dart:typed_data';

import 'feedback.g.dart';

// The functions of dart:math can be different in the last bit between two platforms, and the samples must be the same on all
// of them. Thus exp, cos, and sin use only the four operations and a round.
const _tau = 6.283185307179586;

/// The nearest whole number. A half goes up, also below 0.
double _round(double x) {
  final floor = x.floorToDouble();
  return x - floor >= 0.5 ? floor + 1 : floor;
}

double _exp(double x) {
  final k = _round(x / math.ln2);
  final r = x - k * math.ln2;
  var term = 1.0;
  var sum = 1.0;
  var power = 1.0;
  for (var i = 1; i < 20; i++) {
    term *= r / i;
    sum += term;
  }
  for (var i = 0; i < k.abs(); i++) {
    power *= k < 0 ? 0.5 : 2;
  }
  return sum * power;
}

double _cos(double x) {
  final t = x - _tau * _round(x / _tau);
  final t2 = t * t;
  var term = 1.0;
  var sum = 1.0;
  for (var k = 1; k < 15; k++) {
    term *= -t2 / ((2 * k - 1) * (2 * k));
    sum += term;
  }
  return sum;
}

double _sin(double x) => _cos(x - _tau / 4);
double _pow2(double y) => _exp(y * math.ln2);
double _pow10(double y) => _exp(y * math.ln10);

const _semitones = {'C': -9, 'D': -7, 'E': -5, 'F': -4, 'G': -2, 'A': 0, 'B': 2};

/// The frequency of a pitch, for example `C#4`.
double frequencyOf(String pitch) {
  final parts = RegExp(r'^([A-G])(#|b)?(\d)$').firstMatch(pitch);
  if (parts == null) throw ArgumentError.value(pitch, 'pitch', 'is not the name of a pitch');
  final accidental = switch (parts[2]) {
    '#' => 1,
    'b' => -1,
    _ => 0,
  };
  return SoundVoice.a4 * _pow2((_semitones[parts[1]]! + accidental + (int.parse(parts[3]!) - 4) * 12) / 12);
}

/// The samples of the left side and of the right side.
typedef SoundSamples = (Float32List left, Float32List right);

typedef _Sides = (Float64List left, Float64List right);

/// The number of samples in [ms].
int _samples(double ms, int rate) => _round(ms * rate / 1000).toInt();

double _msOf(Duration time) => time.inMicroseconds / Duration.microsecondsPerMillisecond;

/// The number of samples in one step of [SoundWork].
const _stepSize = 4096;

/// The parts of [total] samples: the first one of each part, and the one after its end.
Iterable<(int from, int to)> _parts(int total) sync* {
  for (var from = 0; from < total; from += _stepSize) {
    yield (from, math.min(from + _stepSize, total));
  }
}

/// The samples of [sound] at [rate] samples in one second.
///
/// The end of a loop goes on into its start: the reverb of the last cycle is in the first one.
SoundSamples renderSound(FeedbackSound sound, {int rate = 48000}) {
  final work = SoundWork(sound, rate: rate);
  for (final _ in work._render()) {}
  return work._samplesOfSides;
}

/// The synthesis of [sound] in short steps. A program with one thread, as a page in a browser, can draw between two steps.
class SoundWork {
  /// Makes the work. Nothing starts before [steps].
  SoundWork(this.sound, {this.rate = 48000});

  /// The sound.
  final FeedbackSound sound;

  /// The number of samples in one second.
  final int rate;

  late final SoundSamples _samplesOfSides;

  /// The file: WAV, two sides, 16 bits. It is there after the last step.
  late final Uint8List file;

  /// Does the work. Each step is short.
  Iterable<void> steps() sync* {
    yield* _render();
    yield* _write();
  }

  Iterable<void> _render() sync* {
    final spec = soundSpecs[sound]!;
    final loops = sound.cycle != null;
    final length = _samples(_msOf(sound.cycle ?? sound.dry + (sound.tail ?? Duration.zero)), rate);
    final total = loops ? 3 * length : length;
    final dry = (Float64List(total), Float64List(total));
    yield* _renderNotes(dry, spec, rate, total);
    final wet = (Float64List(total), Float64List(total));
    yield* _renderReverb(dry, wet, total, spec.room, rate);
    final gain = _pow10(spec.gainDb / 20);
    final fade = loops ? 0 : _samples(SoundVoice.fadeOutMs, rate);
    final sides = <Float32List>[];
    for (final (dry, wet) in [(dry.$1, wet.$1), (dry.$2, wet.$2)]) {
      for (final (from, to) in _parts(total)) {
        for (var i = from; i < to; i++) {
          dry[i] += wet[i];
        }
        yield null;
      }
      yield* _removeLow(dry, rate);
      final folded = Float64List(length);
      for (final (from, to) in _parts(total)) {
        for (var i = from; i < to; i++) {
          folded[i % length] += dry[i];
        }
        yield null;
      }
      final out = Float32List(length);
      for (final (from, to) in _parts(length)) {
        for (var i = from; i < to; i++) {
          out[i] = folded[i] * gain * (i >= length - fade ? 0.5 - 0.5 * _cos(math.pi * (length - 1 - i) / fade) : 1);
        }
        yield null;
      }
      sides.add(out);
    }
    _samplesOfSides = (sides.first, sides.last);
  }

  Iterable<void> _write() sync* {
    const header = 44;
    const frame = 4;
    final (left, right) = _samplesOfSides;
    final size = left.length * frame;
    final data = ByteData(header + size);
    void text(int at, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(at + i, value.codeUnitAt(i));
      }
    }

    text(0, 'RIFF');
    data.setUint32(4, header - 8 + size, Endian.little);
    text(8, 'WAVEfmt ');
    data
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 2, Endian.little)
      ..setUint32(24, rate, Endian.little)
      ..setUint32(28, rate * frame, Endian.little)
      ..setUint16(32, frame, Endian.little)
      ..setUint16(34, 16, Endian.little);
    text(36, 'data');
    data.setUint32(40, size, Endian.little);
    int sample(double value) => (value * 32767).round().clamp(-32768, 32767);
    for (final (from, to) in _parts(left.length)) {
      for (var i = from; i < to; i++) {
        data
          ..setInt16(header + i * frame, sample(left[i]), Endian.little)
          ..setInt16(header + i * frame + 2, sample(right[i]), Endian.little);
      }
      yield null;
    }
    file = data.buffer.asUint8List();
  }
}

/// The notes with no reverb. Each note is a sum of harmonic partials, and each partial has three oscillators with a small
/// difference in frequency. A higher partial starts later and decays first. The start phase of an oscillator comes only from
/// its frequency, thus the equal partials of a chord add.
Iterable<void> _renderNotes(_Sides out, SoundSpec sound, int rate, int total) sync* {
  final soundAttack = (sound.attackMs ?? SoundVoice.attackMs) * rate / 1000;
  final release = (sound.releaseMs ?? SoundVoice.releaseMs) * rate / 1000;
  const cents = SoundVoice.unisonCents;
  final detunes = [_pow2(-cents / 1200), 1.0, _pow2(cents / 1200)];
  assert(SoundVoice.unisonVoices == detunes.length, 'The voice has a different number of oscillators.');
  for (final note in sound.notes) {
    final attack = note.attackMs == null ? soundAttack : note.attackMs! * rate / 1000;
    final pitch = frequencyOf(note.pitch);
    final start = _samples(note.t, rate);
    final length = math.min(_samples(note.d, rate), total - start);
    final tau = (note.decayMs ?? sound.decayMs) * rate / 1000;
    final amplitude = _pow10(note.gainDb / 20) / detunes.length;
    // The two sides have the same phase, thus one loudspeaker plays the full sound.
    final angle = (note.pan + 1) * math.pi / 4;
    final panLeft = _cos(angle);
    final panRight = _sin(angle);
    for (final (ratio, partialLevel) in SoundVoice.partials) {
      if (pitch * ratio * detunes.last > 0.45 * rate) continue;
      final frequency = pitch * ratio;
      final tilt = 1 / math.sqrt(1 + (frequency / SoundVoice.tiltHz) * (frequency / SoundVoice.tiltHz));
      final level = partialLevel * amplitude * tilt;
      final partialAttack = attack * (1 + (SoundVoice.bloom * (ratio - 1)) / (SoundVoice.partials.length - 1));
      final decay = _exp(-(1 + SoundVoice.partialDamping * (ratio - 1)) / tau);
      for (final detune in detunes) {
        final q = (pitch * ratio) / 55;
        _addOscillator(
          out,
          start: start,
          length: length,
          step: (2 * math.pi * pitch * ratio * detune) / rate,
          phase: (math.pi * q * q) / 64,
          level: level,
          panLeft: panLeft,
          panRight: panRight,
          attack: partialAttack,
          release: release,
          decay: decay,
        );
        yield null;
      }
    }
  }
}

void _addOscillator(
  _Sides out, {
  required int start,
  required int length,
  required double step,
  required double phase,
  required double level,
  required double panLeft,
  required double panRight,
  required double attack,
  required double release,
  required double decay,
}) {
  final (left, right) = out;
  final c = _cos(step);
  final s = _sin(step);
  var x = _cos(phase);
  var y = _sin(phase);
  var envelope = 1.0;
  for (var i = 0; i < length; i++) {
    var e = envelope;
    if (i < attack) e *= 0.5 - 0.5 * _cos((math.pi * i) / attack);
    if (i > length - release) e *= 0.5 - 0.5 * _cos((math.pi * (length - i)) / release);
    final value = level * e * y;
    left[start + i] += value * panLeft;
    right[start + i] += value * panRight;
    final next = x * c - y * s;
    y = x * s + y * c;
    x = next;
    envelope *= decay;
  }
}

// The reverb: a network with eight delay lines that go into each other, and one low-pass filter in each line, thus a high
// partial decays first. Two allpass filters make the input diffuse.
const _linesMs = [23.3, 28.9, 33.7, 38.1, 42.7, 47.9, 53.1, 59.3];
const _linesIn = [1.0, -1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0];
const _linesOut = [1.0, 1.0, 1.0, 1.0, -1.0, -1.0, -1.0, -1.0];
const _diffusionMs = [4.7, 1.6];
const _diffusionGain = 0.6;
const _sideMs = [7.1, 11.3, 17.9];

class _Network {
  _Network(SoundRoom room, int rate) : _sizes = [for (final ms in _linesMs) _samples(ms, rate)] {
    final decay = room.rt60Ms * rate / 1000;
    for (final (i, size) in _sizes.indexed) {
      _gains[i] = _pow10(-3 * size / decay);
      _damping[i] = (math.ln10 / 4) * (-3 * size / decay) * (1 - 1 / (room.hfRatio * room.hfRatio));
    }
    _lines = [for (final size in _sizes) Float64List(size)];
    _diffusion = [for (final ms in _diffusionMs) Float64List(_samples(ms, rate))];
  }

  static final int _count = _linesMs.length;

  final List<int> _sizes;
  final Float64List _gains = Float64List(_count);
  final Float64List _damping = Float64List(_count);
  final Float64List _filters = Float64List(_count);
  final Float64List _h = Float64List(_count);
  final List<int> _positions = List.filled(_count, 0);
  final List<int> _diffusionPositions = List.filled(_diffusionMs.length, 0);
  late final List<Float64List> _lines;
  late final List<Float64List> _diffusion;

  /// Fills [out] from [input], one step for each part.
  Iterable<void> steps(Float64List input, Float64List out) sync* {
    for (final (from, to) in _parts(input.length)) {
      _run(input, out, from, to);
      yield null;
    }
  }

  void _run(Float64List input, Float64List out, int from, int to) {
    final count = _count;
    final sizes = _sizes, gains = _gains, damping = _damping, filters = _filters, h = _h;
    final lines = _lines, positions = _positions, diffusion = _diffusion, diffusionPositions = _diffusionPositions;
    final norm = 1 / math.sqrt(count);
    for (var t = from; t < to; t++) {
      var x = input[t];
      for (var a = 0; a < diffusion.length; a++) {
        final line = diffusion[a];
        final p = diffusionPositions[a];
        final d = line[p];
        final v = x + _diffusionGain * d;
        x = -_diffusionGain * v + d;
        line[p] = v;
        diffusionPositions[a] = p + 1 == line.length ? 0 : p + 1;
      }
      var sum = 0.0;
      for (var i = 0; i < count; i++) {
        final o = lines[i][positions[i]];
        h[i] = filters[i] = gains[i] * (1 - damping[i]) * o + damping[i] * filters[i];
        sum += _linesOut[i] * o;
      }
      for (var size = 1; size < count; size *= 2) {
        for (var j = 0; j < count; j += 2 * size) {
          for (var k = j; k < j + size; k++) {
            final a = h[k];
            final b = h[k + size];
            h[k] = a + b;
            h[k + size] = a - b;
          }
        }
      }
      for (var i = 0; i < count; i++) {
        final p = positions[i];
        lines[i][p] = x * _linesIn[i] * norm + h[i] * norm;
        positions[i] = p + 1 == sizes[i] ? 0 : p + 1;
      }
      out[t] = sum * norm;
    }
  }
}

/// Three allpass filters in [y], one after the other: the same energy at each frequency, and a different phase.
Iterable<void> _allpass(Float64List y, int rate) sync* {
  for (final ms in _sideMs) {
    final line = Float64List(_samples(ms, rate));
    for (final (from, to) in _parts(y.length)) {
      var p = from % line.length;
      for (var i = from; i < to; i++) {
        final d = line[p];
        final v = y[i] + 0.5 * d;
        y[i] = -0.5 * v + d;
        line[p] = v;
        p = p + 1 == line.length ? 0 : p + 1;
      }
      yield null;
    }
  }
}

/// The reverb of the two sides. Left is the middle plus the side, and right is the middle minus the side, thus one loudspeaker
/// plays the full middle. The gain divides by the energy of the room, thus its level is relative to the notes.
Iterable<void> _renderReverb(_Sides dry, _Sides wet, int total, SoundRoom room, int rate) sync* {
  final before = _samples(room.preDelayMs, rate);
  final input = Float64List(total);
  for (final (from, to) in _parts(total)) {
    for (var i = math.max(from, before); i < to; i++) {
      input[i] = (dry.$1[i - before] + dry.$2[i - before]) / 2;
    }
    yield null;
  }
  final middle = Float64List(total);
  yield* _Network(room, rate).steps(input, middle);
  final side = Float64List.fromList(middle);
  yield* _allpass(side, rate);
  final impulse = Float64List(_samples(room.rt60Ms, rate))..[0] = 1;
  final response = Float64List(impulse.length);
  yield* _Network(room, rate).steps(impulse, response);
  var energy = 0.0;
  for (final value in response) {
    energy += value * value;
  }
  yield null;
  final gain = _pow10(room.wetDb / 20) / math.sqrt(energy);
  final (left, right) = wet;
  for (final (from, to) in _parts(total)) {
    for (var i = from; i < to; i++) {
      left[i] = gain * (middle[i] + room.width * side[i]);
      right[i] = gain * (middle[i] - room.width * side[i]);
    }
    yield null;
  }
}

/// Removes the low part that no loudspeaker plays: a Butterworth high-pass of the fourth order.
Iterable<void> _removeLow(Float64List x, int rate) sync* {
  final w = (2 * math.pi * SoundVoice.lowCutHz) / rate;
  final cw = _cos(w);
  for (final q in const [0.5411961, 1.306563]) {
    final alpha = _sin(w) / (2 * q);
    final a0 = 1 + alpha;
    final b0 = (1 + cw) / 2 / a0;
    final b1 = -(1 + cw) / a0;
    final a1 = (-2 * cw) / a0;
    final a2 = (1 - alpha) / a0;
    var x1 = 0.0;
    var x2 = 0.0;
    var y1 = 0.0;
    var y2 = 0.0;
    for (final (from, to) in _parts(x.length)) {
      for (var i = from; i < to; i++) {
        final y = b0 * x[i] + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2;
        x2 = x1;
        x1 = x[i];
        y2 = y1;
        y1 = y;
        x[i] = y;
      }
      yield null;
    }
  }
}

/// The file of [sound]: WAV, two sides, 16 bits, 48,000 samples in one second.
Uint8List renderSoundFile(FeedbackSound sound) {
  final work = SoundWork(sound);
  for (final _ in work.steps()) {}
  return work.file;
}

/// The same file, on a thread that also draws: after each [budget] of work, it waits for [pause].
Future<Uint8List> renderSoundFileInParts(
  FeedbackSound sound, {
  required Duration budget,
  required Future<void> Function() pause,
}) async {
  final work = SoundWork(sound);
  final watch = Stopwatch()..start();
  for (final _ in work.steps()) {
    if (watch.elapsed < budget) continue;
    await pause();
    watch.reset();
  }
  return work.file;
}
