import 'dart:math' as math;

import 'emit_ir.dart';
import 'emit_names.dart';

/// The text of lib/src/feedback/feedback.g.dart.
String emitFeedback(Ir ir) {
  final source = ir.files['feedback.json']!;
  final moments = source['moments'] as Json;
  final ring = source['ring'] as Json;
  final haptics = source['haptics'] as Json;
  final patterns = haptics['patterns'] as Json;
  final sounds = source['sounds'] as Json;
  final sound = sounds['sounds'] as Json;
  final levels = {for (final s in sound.values) (s as Json)['level'] as String};
  final ios = {for (final p in patterns.values) ..._iosForms(p as Json)};
  final android = {for (final p in patterns.values) ..._androidForms(p as Json)};

  String pattern(Object? id) => _reference('HapticPattern', patterns, id);
  String outputs(Json moment) {
    final haptic = moment['haptic'];
    return [
      if (haptic is String) 'haptic: ${pattern(haptic)}',
      if (haptic is Json) ...['haptic: ${pattern(haptic['on'])}', 'hapticOff: ${pattern(haptic['off'])}'],
      if (moment['sound'] != null) 'sound: ${_reference('FeedbackSound', sound, moment['sound'])}',
    ].join(', ');
  }

  String sentence(Json moment) {
    final haptic = moment['haptic'];
    final pattern = switch (haptic) {
      null => 'none',
      final Json h => '${h['on']} for on, ${h['off']} for off',
      _ => '$haptic',
    };
    return 'Haptic: $pattern. Sound: ${moment['sound'] ?? 'none'}.';
  }

  return '''
${header(ir.version)}

/// The moments of the design. A component emits a moment. It never starts a haptic or a sound itself.
enum MonoMoment {
${moments.entries.map((e) => '  /// The moment ${e.key}. ${sentence(e.value as Json)}\n  ${_member(e.key)},').join('\n\n')}
}

/// The haptic and the sound of one moment.
final class MomentOutput {
  /// The output of a moment. With no value, the moment has no haptic and no sound.
  const MomentOutput({this.haptic, this.hapticOff, this.sound});

  /// The haptic pattern. For a moment with a state, this is the pattern for on.
  final HapticPattern? haptic;

  /// The haptic pattern for off. If it is null, the moment has no state, and [haptic] always applies.
  final HapticPattern? hapticOff;

  /// The sound.
  final FeedbackSound? sound;
}

/// The haptic and the sound of each moment.
const Map<MonoMoment, MomentOutput> momentOutputs = {
${moments.entries.map((e) => '  MonoMoment.${_member(e.key)}: MomentOutput(${outputs(e.value as Json)}),').join('\n')}
};

/// In this time after a haptic pattern, only a pattern with a higher priority plays.
const Duration hapticMinGap = ${_ms(haptics['minGapMs'])};

/// The haptics of iOS that the design uses: the generator with its style or its type.
enum IosHaptic {
${ios.map((f) => '  /// The haptic $f.\n  ${camel(wordsOf(f.replaceAll(' ', '-')))},').join('\n\n')}
}

/// The haptics of Android that the design uses: the constants of the system.
enum AndroidHaptic {
${android.map((f) => '  /// The constant $f.\n  ${_constant(f)},').join('\n\n')}
}

/// The haptic patterns of the design.
enum HapticPattern {
${patterns.entries.map((e) => _pattern(e.key, e.value as Json)).join(',\n\n')};

  const HapticPattern({required this.priority, required this.gap, required this.ios, required this.android});

  /// A pattern with a higher number is more important.
  final int priority;

  /// The same pattern does not play again in this time.
  final Duration gap;

  /// The haptic of iOS, and then the one for a system or a toolkit that does not have the first one.
  final List<IosHaptic> ios;

  /// The haptic of Android, and then the one for a system or a toolkit that does not have the first one. It is empty for a
  /// pattern that the app does not start.
  final List<AndroidHaptic> android;
}

/// The times of the moment ring. The haptic, the sound, and the motion have the same cycle.
abstract final class RingTimes {
  /// The time of one cycle.
  static const Duration cycle = ${_ms(ring['cycleMs'])};

  /// The times of the accents in one cycle.
  static const List<Duration> accents = [${(ring['accentsMs'] as List).map(_ms).join(', ')}];

  /// The time from the moment to the first accent.
  static const Duration lead = ${_ms(ring['leadMs'])};

  /// The ring stops after this time.
  static const Duration limit = ${_ms(ring['limitMs'])};
}

/// The fade of a sound that a different sound or the user stops.
const Duration soundFade = ${_ms(sounds['fadeMs'])};

/// The levels of the sounds. The level of a sound is the lowest level of the option of the app that plays the sound.
enum SoundLevel {
${levels.map((l) => '  /// The level $l.\n  ${_member(l)},').join('\n\n')}
}

/// The sounds of the design.
enum FeedbackSound {
${sound.entries.map((e) => _sound(e.key, e.value as Json)).join(',\n\n')};

  const FeedbackSound({
    required this.level,
    required this.priority,
    required this.gap,
    required this.dry,
    this.tail,
    this.cycle,
    this.once = false,
  });

  /// The lowest level of the option of the app that plays the sound.
  final SoundLevel level;

  /// A sound with a higher number is more important: it stops a sound with a lower number.
  final int priority;

  /// The same sound does not play again in this time.
  final Duration gap;

  /// The time from the start to the end of the last note, with no tail.
  final Duration dry;

  /// The time of the tail after the last note, or null for a sound that starts again after its [cycle].
  final Duration? tail;

  /// The time after which the sound starts again, or null for a sound that plays one time.
  final Duration? cycle;

  /// True if the sound plays only one time in each session of the app.
  final bool once;
}
${_synthesis(sounds)}''';
}

/// The parameters of the synthesis: the voice, the rooms, and the notes.
String _synthesis(Json sounds) {
  final voice = sounds['voice'] as Json;
  final rooms = sounds['rooms'] as Json;
  final fields = {
    for (final MapEntry(:key, :value) in voice.entries)
      if (value is num) key: value,
  };
  final room = (rooms.values.first as Json).keys;
  if (rooms.values.any((r) => (r as Json).keys.join() != room.join())) throw StateError('A room has different values');
  return '''

/// The voice of all sounds: the harmonic partials of a note, and its envelope. A name with Ms is a time in ms.
abstract final class SoundVoice {
${fields.entries.map((e) => '  /// The value ${e.key} of the design.\n  static const double ${e.key} = ${e.value};').join('\n\n')}

  /// The ratio of each partial to the pitch, and its level.
  static const List<(double ratio, double level)> partials = [${(voice['partials'] as List).map((p) => '(${(p as List).join(', ')})').join(', ')}];
}

/// The rooms of the reverb. A name with Ms is a time in ms, and a name with Db is a level in dB.
enum SoundRoom {
${rooms.entries.map((e) => '  /// The room ${e.key}.\n  ${_member(e.key)}(${(e.value as Json).entries.map((v) => '${v.key}: ${v.value}').join(', ')})').join(',\n\n')};

  const SoundRoom({${room.map((k) => 'required this.$k').join(', ')}});

${room.map((k) => '  /// The value $k of the design.\n  final double $k;').join('\n\n')}
}

/// One note of a sound.
final class SoundNote {
  /// A note that starts [t] ms after the start of the sound, and has a length of [d] ms.
  const SoundNote(this.t, this.pitch, this.d, {this.pan = 0, this.gainDb = 0, this.decayMs, this.attackMs});

  /// The time from the start of the sound, in ms.
  final double t;

  /// The name of the pitch, for example `C#4`.
  final String pitch;

  /// The length, in ms.
  final double d;

  /// The place, from -1 (left) to 1 (right).
  final double pan;

  /// The level relative to the sound, in dB.
  final double gainDb;

  /// The time of the decay, in ms, or null for the one of the sound.
  final double? decayMs;

  /// The time to the full level, in ms, or null for the one of the sound.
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

  /// The time of the decay of a note, in ms.
  final double decayMs;

  /// The level of the sound, in dB.
  final double gainDb;

  /// The room.
  final SoundRoom room;

  /// The time to the full level of a note, in ms, or null for the one of the voice.
  final double? attackMs;

  /// The time to silence at the end of a note, in ms, or null for the one of the voice.
  final double? releaseMs;

  /// The notes.
  final List<SoundNote> notes;
}

/// The parameters of each sound.
const Map<FeedbackSound, SoundSpec> soundSpecs = {
${(sounds['sounds'] as Json).entries.map((e) => _spec(e.key, e.value as Json)).join('\n')}
};
''';
}

String _spec(String id, Json s) {
  String values(Json from, List<String> keys) => [
    for (final key in keys)
      if (from[key] != null) '$key: ${from[key]}',
  ].join(', ');
  final notes = [
    for (final n in (s['notes'] as List).cast<Json>())
      "SoundNote(${[
        n['t'],
        "'${n['pitch']}'",
        n['d'],
        values(n, const ['pan', 'gainDb', 'decayMs', 'attackMs']),
      ].where((v) => v != '').join(', ')})",
  ];
  return '  FeedbackSound.${_member(id)}: SoundSpec(${values(s, const ['decayMs', 'gainDb'])}, room: SoundRoom.${_member(s['room'] as String)}, '
      '${values(s, const ['attackMs', 'releaseMs'])}${s['attackMs'] == null && s['releaseMs'] == null ? '' : ', '}notes: [\n'
      '${notes.map((n) => '    $n,').join('\n')}\n  ]),';
}

/// The haptics of iOS for a pattern, for example `impact rigid` and then `impact medium`.
List<String> _iosForms(Json pattern) {
  final form = pattern['ios'] as Json?;
  if (form == null) return const [];
  final generator = form['generator'] as String;
  return [
    [generator, ?form['style'], ?form['type']].join(' '),
    if (form['fallback'] case final String other) '$generator $other',
  ];
}

/// The constants of Android for a pattern. A ring has a notification channel, and no constant.
List<String> _androidForms(Json pattern) {
  final form = pattern['android'] as Json?;
  return [?form?['constant'] as String?, ?form?['fallback'] as String?];
}

/// A constant of Android as a member of an enum, for example `segmentTick` for SEGMENT_TICK.
String _constant(String name) => camel(name.toLowerCase().split('_'));

/// The name of an id of the design as a member of an enum.
String _member(String id) {
  final name = camel(wordsOf(id));
  if (isReserved(name) || const {'index', 'values'}.contains(name)) {
    throw StateError('The name $name of $id is not free');
  }
  return name;
}

/// The member of the enum [type] for [id]. The id must be in [source].
String _reference(String type, Json source, Object? id) {
  if (!source.containsKey(id)) throw StateError('$type has no member $id');
  return '$type.${_member(id! as String)}';
}

String _ms(Object? value) => 'Duration(milliseconds: ${value! as int})';

String _pattern(String id, Json p) =>
    '  /// ${doc(p['meaning'] as String)}\n'
    '  ${_member(id)}(priority: ${p['priority'] as int}, gap: ${_ms(p['gapMs'])}, '
    'ios: [${_iosForms(p).map((f) => 'IosHaptic.${camel(wordsOf(f.replaceAll(' ', '-')))}').join(', ')}], '
    'android: [${_androidForms(p).map((f) => 'AndroidHaptic.${_constant(f)}').join(', ')}])';

String _sound(String id, Json s) {
  final notes = (s['notes'] as List).cast<Json>();
  final dry = notes.map((n) => (n['t'] as int) + (n['d'] as int)).reduce(math.max);
  final values = [
    'level: SoundLevel.${_member(s['level'] as String)}',
    'priority: ${s['priority'] as int}',
    'gap: ${_ms(s['gapMs'])}',
    'dry: ${_ms(dry)}',
    if (s['tailMs'] != null) 'tail: ${_ms(s['tailMs'])}',
    if (s['cycleMs'] != null) 'cycle: ${_ms(s['cycleMs'])}',
    if (s['once'] == true) 'once: true',
  ];
  return '  /// ${doc(s['meaning'] as String)}\n'
      '  ${_member(id)}${arguments(values, '  ')}';
}
