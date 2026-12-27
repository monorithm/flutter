import 'dart:math' as math;

import 'emit_ir.dart';
import 'emit_names.dart';

/// The text of lib/src/feedback/feedback.g.dart. The notes and the voice of the sounds are not in it.
String emitFeedback(Ir ir) {
  final source = ir.files['feedback.json']!;
  final moments = source['moments'] as Json;
  final ring = source['ring'] as Json;
  final haptics = source['haptics'] as Json;
  final patterns = haptics['patterns'] as Json;
  final sounds = source['sounds'] as Json;
  final sound = sounds['sounds'] as Json;
  final levels = {for (final s in sound.values) (s as Json)['level'] as String};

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

/// The haptic patterns of the design.
enum HapticPattern {
${patterns.entries.map((e) => _pattern(e.key, e.value as Json)).join(',\n\n')};

  const HapticPattern({required this.priority, required this.gap});

  /// A pattern with a higher number is more important.
  final int priority;

  /// The same pattern does not play again in this time.
  final Duration gap;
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
''';
}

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
    '  ${_member(id)}(priority: ${p['priority'] as int}, gap: ${_ms(p['gapMs'])})';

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
