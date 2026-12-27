// The synthesis of the sounds: it calculates the samples of a sound from its parameters. There are no random values: the
// same parameters and the same rate give the same samples, on each device.
import 'dart:math' as math;
import 'dart:typed_data';

import 'feedback.g.dart';
import 'sound_specs.dart';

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

/// The samples of [sound] at [rate] samples in one second.
///
/// The end of a loop goes on into its start: the reverb of the last cycle is in the first one.
SoundSamples renderSound(FeedbackSound sound, {int rate = 48000}) {
  final spec = soundSpecs[sound]!;
  final loops = sound.cycle != null;
  final length = _samples(_msOf(sound.cycle ?? sound.dry + (sound.tail ?? Duration.zero)), rate);
  final total = loops ? 3 * length : length;
  final dry = _renderNotes(spec, rate, total);
  final wet = _renderReverb(dry, total, spec.room, rate);
  final gain = _pow10(spec.gainDb / 20);
  final fade = loops ? 0 : _samples(SoundVoice.fadeOutMs, rate);

  Float32List finish(Float64List dry, Float64List wet) {
    for (var i = 0; i < total; i++) {
      dry[i] += wet[i];
    }
    _removeLow(dry, rate);
    final folded = Float64List(length);
    for (var i = 0; i < total; i++) {
      folded[i % length] += dry[i];
    }
    final out = Float32List(length);
    for (var i = 0; i < length; i++) {
      out[i] = folded[i] * gain * (i >= length - fade ? 0.5 - 0.5 * _cos(math.pi * (length - 1 - i) / fade) : 1);
    }
    return out;
  }

  return (finish(dry.$1, wet.$1), finish(dry.$2, wet.$2));
}

/// The notes with no reverb. Each note is a sum of harmonic partials, and each partial has three oscillators with a small
/// difference in frequency. A higher partial starts later and decays first. The start phase of an oscillator comes only from
/// its frequency, thus the equal partials of a chord add.
_Sides _renderNotes(SoundSpec sound, int rate, int total) {
  final left = Float64List(total);
  final right = Float64List(total);
  final soundAttack = (sound.attackMs ?? SoundVoice.attackMs) * rate / 1000;
  final release = (sound.releaseMs ?? SoundVoice.releaseMs) * rate / 1000;
  const cents = SoundVoice.unisonCents;
  final detunes = [_pow2(-cents / 1200), 1.0, _pow2(cents / 1200)];
  assert(SoundVoice.unisonVoices == detunes.length, 'The voice has a different number of oscillators.');
  for (final note in sound.notes) {
    final attack = note.attackMs == null ? soundAttack : note.attackMs! * rate / 1000;
    final pitch = frequencyOf(note.pitch);
    final start = _samples(note.startMs, rate);
    final length = math.min(_samples(note.lengthMs, rate), total - start);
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
        final w = (2 * math.pi * pitch * ratio * detune) / rate;
        final q = (pitch * ratio) / 55;
        final phase = (math.pi * q * q) / 64;
        final c = _cos(w);
        final s = _sin(w);
        var x = _cos(phase);
        var y = _sin(phase);
        var envelope = 1.0;
        for (var i = 0; i < length; i++) {
          var e = envelope;
          if (i < partialAttack) e *= 0.5 - 0.5 * _cos((math.pi * i) / partialAttack);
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
    }
  }
  return (left, right);
}

// The reverb: a network with eight delay lines that go into each other, and one low-pass filter in each line, thus a high
// partial decays first. Two allpass filters make the input diffuse.
const _linesMs = [23.3, 28.9, 33.7, 38.1, 42.7, 47.9, 53.1, 59.3];
const _linesIn = [1.0, -1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0];
const _linesOut = [1.0, 1.0, 1.0, 1.0, -1.0, -1.0, -1.0, -1.0];
const _diffusionMs = [4.7, 1.6];
const _diffusionGain = 0.6;
const _sideMs = [7.1, 11.3, 17.9];

Float64List _renderNetwork(Float64List input, SoundRoom room, int rate) {
  final count = _linesMs.length;
  final decay = room.rt60Ms * rate / 1000;
  final sizes = [for (final ms in _linesMs) _samples(ms, rate)];
  final gains = Float64List.fromList([for (final size in sizes) _pow10(-3 * size / decay)]);
  final damping = Float64List.fromList([
    for (final size in sizes) (math.ln10 / 4) * (-3 * size / decay) * (1 - 1 / (room.hfRatio * room.hfRatio)),
  ]);
  final lines = [for (final size in sizes) Float64List(size)];
  final positions = List.filled(count, 0);
  final filters = Float64List(count);
  final diffusion = [for (final ms in _diffusionMs) Float64List(_samples(ms, rate))];
  final diffusionPositions = List.filled(diffusion.length, 0);
  final out = Float64List(input.length);
  final h = Float64List(count);
  final norm = 1 / math.sqrt(count);
  for (var t = 0; t < input.length; t++) {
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
  return out;
}

/// Three allpass filters, one after the other: the same energy at each frequency, and a different phase.
Float64List _allpass(Float64List input, int rate) {
  final y = Float64List.fromList(input);
  for (final ms in _sideMs) {
    final line = Float64List(_samples(ms, rate));
    var p = 0;
    for (var i = 0; i < y.length; i++) {
      final d = line[p];
      final v = y[i] + 0.5 * d;
      y[i] = -0.5 * v + d;
      line[p] = v;
      p = p + 1 == line.length ? 0 : p + 1;
    }
  }
  return y;
}

/// The reverb of the two sides. Left is the middle plus the side, and right is the middle minus the side, thus one loudspeaker
/// plays the full middle. The gain divides by the energy of the room, thus its level is relative to the notes.
_Sides _renderReverb(_Sides dry, int total, SoundRoom room, int rate) {
  final before = _samples(room.preDelayMs, rate);
  final input = Float64List(total);
  for (var i = before; i < total; i++) {
    input[i] = (dry.$1[i - before] + dry.$2[i - before]) / 2;
  }
  final middle = _renderNetwork(input, room, rate);
  final side = _allpass(middle, rate);
  final response = _renderNetwork(Float64List(_samples(room.rt60Ms, rate))..[0] = 1, room, rate);
  var energy = 0.0;
  for (final value in response) {
    energy += value * value;
  }
  final gain = _pow10(room.wetDb / 20) / math.sqrt(energy);
  final left = Float64List(total);
  final right = Float64List(total);
  for (var i = 0; i < total; i++) {
    left[i] = gain * (middle[i] + room.width * side[i]);
    right[i] = gain * (middle[i] - room.width * side[i]);
  }
  return (left, right);
}

/// Removes the low part that no loudspeaker plays: a Butterworth high-pass of the fourth order.
void _removeLow(Float64List x, int rate) {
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
    for (var i = 0; i < x.length; i++) {
      final y = b0 * x[i] + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2;
      x2 = x1;
      x1 = x[i];
      y2 = y1;
      y1 = y;
      x[i] = y;
    }
  }
}

/// The file of [sound]: WAV, two sides, 16 bits, 48,000 samples in one second.
Uint8List renderSoundFile(FeedbackSound sound) {
  const rate = 48000;
  const header = 44;
  const frame = 4;
  final (left, right) = renderSound(sound, rate: rate);
  final size = left.length * frame;
  final file = ByteData(header + size);
  void text(int at, String value) {
    for (var i = 0; i < value.length; i++) {
      file.setUint8(at + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  file.setUint32(4, header - 8 + size, Endian.little);
  text(8, 'WAVEfmt ');
  file
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 2, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * frame, Endian.little)
    ..setUint16(32, frame, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  file.setUint32(40, size, Endian.little);
  int sample(double value) => (value * 32767).round().clamp(-32768, 32767);
  for (var i = 0; i < left.length; i++) {
    file
      ..setInt16(header + i * frame, sample(left[i]), Endian.little)
      ..setInt16(header + i * frame + 2, sample(right[i]), Endian.little);
  }
  return file.buffer.asUint8List();
}
