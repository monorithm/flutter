import 'dart:math' as math;

import 'emit_ir.dart';
import 'emit_names.dart';

/// The library of each Dart name that the values of the tokens use.
const _libraries = {
  'Brightness': 'dart:ui',
  'Color': 'dart:ui',
  'FontWeight': 'dart:ui',
  'Offset': 'dart:ui',
  'Cubic': 'package:flutter/animation.dart',
  'BoxShadow': 'package:flutter/painting.dart',
  'SpringDescription': 'package:flutter/physics.dart',
};

/// A note for the class of a group, where the value in Dart is not the value of the source.
const _notes = {
  'font-family': 'The name is the first family of the token. The other families are for the web.',
  'letter-spacing': 'Each value is a multiple of the font size. The class `TextStyle` needs logical pixels: multiply it by the font size.',
  'shadow': 'The source has the blur of CSS. Here, the blur is the one that gives the same look in Flutter. The last shadow of a list is on top. Flutter also paints a shadow below the box, thus the box needs an opaque fill.',
  'spring': 'Use them with the class `SpringSimulation`.',
};

/// The part of the group color with the colors for a user who asks the system for more contrast. Each one replaces the
/// color of the role with the same name.
const _contrast = 'color.contrast.';

/// True if the token [path] is a color for more contrast.
bool isContrast(String path) => path.startsWith(_contrast);

/// The group of a token: the first part of its path, for example font-size.
String groupOf(String path) => path.split('.').first;

/// The name of the class of a group: font-size gives MonoFontSize.
String groupClass(String group) => 'Mono${pascal(wordsOf(group))}';

/// The name of the getter of a group in MonoTokens: font-size gives fontSize.
String groupGetter(String group) => camel(wordsOf(group));

/// The name of a token in its group, in camelCase: size.control-md gives controlMd. In the group color, the colors of
/// the roles have no prefix: color.role.accent-fg gives accentFg. A name that starts with a digit gets the prefix x:
/// space.4 gives x4.
///
/// A word of Dart cannot be a name, thus such a name gets a prefix. In the group easing, the prefix is ease, and the
/// other names with a direction have the same prefix: easing.in gives easeIn, easing.out gives easeOut, and
/// easing.in-out gives easeInOut. In each other group, the prefix is the name of the group.
String memberName(String path) {
  final group = groupOf(path);
  var words = wordsOf(path.substring(group.length + 1));
  if (group == 'color' && words.first == 'role') words = words.sublist(1);
  if (group == 'easing' && const {'in', 'out'}.contains(words.first)) {
    words = ['ease', ...words];
  }
  final name = camel(words);
  if (isReserved(name)) return camel([...wordsOf(group), ...words]);
  return RegExp('^[0-9]').hasMatch(name) ? 'x$name' : name;
}

/// The getter of a token on an instance of MonoTokens: size.control-unit gives size.controlUnit.
String tokenGetter(String path) => '${groupGetter(groupOf(path))}.${memberName(path)}';

/// The blur radius of Flutter that has the look of the CSS blur [blur].
///
/// The sigma of CSS is blur / 2. The sigma of Flutter is radius * 0.57735 + 0.5, and 0 for the radius 0.
double blurRadius(num blur) => blur == 0 ? 0 : math.max(0, (blur / 2 - 0.5) / 0.57735);

double _dimension(String path, Object? value) {
  final d = value as Json;
  if (d['unit'] != 'px') {
    throw StateError('$path: the emitter knows only px, not ${d['unit']}');
  }
  return (d['value'] as num).toDouble();
}

String _duration(String path, Object? value) {
  final d = value as Json;
  if (d['unit'] != 'ms' || d['value'] is! int) {
    throw StateError('$path: the emitter knows only whole ms, not ${d['value']} ${d['unit']}');
  }
  return 'Duration(milliseconds: ${d['value']})';
}

/// A color of the IR as a Dart constant.
String _color(Json c) {
  final hex = (c['hex'] as String).substring(1).toUpperCase();
  final alpha = (c['alpha'] as num).toDouble();
  if (alpha == 1) return 'Color(0xFF$hex)';
  String channel(int i) => (int.parse(hex.substring(i, i + 2), radix: 16) / 255).toString();
  return 'Color.from(alpha: $alpha, red: ${channel(0)}, green: ${channel(2)}, blue: ${channel(4)})';
}

String _shadow(String path, Object? value) {
  final layer = value as Json;
  final unknown = layer.keys.toSet().difference(const {
    'color', 'offsetX', 'offsetY', 'blur', 'spread', //
  });
  if (unknown.isNotEmpty) {
    throw StateError('$path: the emitter does not know ${unknown.join(', ')}');
  }
  String px(String key) => number(_dimension(path, layer[key]));
  final blur = blurRadius(_dimension(path, layer['blur']));
  return 'BoxShadow(color: ${_color(layer['color'] as Json)}, offset: Offset(${px('offsetX')}, ${px('offsetY')}), '
      'blurRadius: ${number(double.parse(blur.toStringAsFixed(3)))}, spreadRadius: ${px('spread')})';
}

/// The Dart type and the Dart constant of one value of the token [path]. A type that is not in this list is an error.
({String type, String code}) _value(String path, Json entry, Object? value) {
  final type = entry['type'] as String;
  switch (type) {
    case 'color':
      return (type: 'Color', code: _color(value as Json));
    case 'dimension':
      return (type: 'double', code: '${_dimension(path, value)}');
    case 'duration':
      return (type: 'Duration', code: _duration(path, value));
    case 'number':
      return (type: 'double', code: '${(value as num).toDouble()}');
    case 'cubicBezier':
      final points = (value as List).cast<num>();
      if (points.length != 4) {
        throw StateError('$path: a curve has 4 numbers, not ${points.length}');
      }
      return (type: 'Cubic', code: 'Cubic(${points.map(number).join(', ')})');
    case 'transition':
      // The value is a fallback for a platform with no springs. The spring is in the extension.
      final extension = (entry['extensions'] as Json?)?['dev.monorithm'];
      final spring = (extension as Json?)?['spring'] as Json?;
      if (spring == null) {
        throw StateError('$path: the emitter knows only a transition with a spring');
      }
      String part(String key) => number(spring[key] as num);
      return (
        type: 'SpringDescription',
        code: 'SpringDescription(mass: ${part('mass')}, stiffness: ${part('stiffness')}, damping: ${part('damping')})',
      );
    case 'shadow':
      // The first shadow of CSS is on top. Flutter paints the shadows in the order of the list, thus its last shadow is
      // on top.
      final layers = value is List ? value : [value];
      return (
        type: 'List<BoxShadow>',
        code: '[\n${layers.reversed.map((l) => '      ${_shadow(path, l)},\n').join()}    ]',
      );
    case 'fontWeight':
      final weight = value as int;
      if (weight % 100 != 0 || weight < 100 || weight > 900) {
        throw StateError('$path: Flutter has no weight $weight');
      }
      return (type: 'FontWeight', code: 'FontWeight.w$weight');
    case 'fontFamily':
      return (type: 'String', code: text((value as List).first as String));
  }
  throw StateError('$path: the emitter does not know the type $type');
}

/// An axis in Dart: the type, the field of MonoTokens, and the Dart value of a context.
typedef _Axis = ({
  List<String> contexts,
  String fallback,
  String type,
  String field,
  String Function(String context) value,
});

_Axis _axis(String axis, Json source) {
  final contexts = (source['contexts'] as List).cast<String>();
  final fallback = source['default'] as String;
  switch (axis) {
    case 'theme':
      if (!contexts.every({'dark', 'light'}.contains)) {
        throw StateError('Brightness has no context ${contexts.join(', ')}');
      }
      return (
        contexts: contexts,
        fallback: fallback,
        type: 'Brightness',
        field: 'brightness',
        value: (c) => 'Brightness.$c',
      );
    case 'density':
      return (
        contexts: contexts,
        fallback: fallback,
        type: 'MonoDensity',
        field: 'density',
        value: (c) => 'MonoDensity.$c',
      );
  }
  throw StateError('The emitter does not know the axis $axis');
}

/// One token of a group. A token with no axis has one value, with the key ''. Each other key is a context.
typedef _Token = ({
  String path,
  String name,
  String type,
  String? description,
  String? axis,
  Map<String, String> values,
});

_Token _token(String path, Json entry) {
  final axes = (entry['axes'] as List?)?.cast<String>() ?? const [];
  if (axes.length > 1) {
    throw StateError('$path changes with ${axes.join(' and ')}: the emitter knows one axis for each token');
  }
  final values = {
    if (axes.isEmpty)
      '': _value(path, entry, entry['value'])
    else
      // A key of values is <axis>=<context>, for example theme=dark.
      for (final MapEntry(:key, :value) in (entry['values'] as Json).entries)
        key.split('=')[1]: _value(path, entry, value),
  };
  return (
    path: path,
    name: memberName(path),
    type: values.values.first.type,
    description: switch (entry['description']) {
      final String d => doc(d),
      _ => null,
    },
    axis: axes.firstOrNull,
    values: values.map((k, v) => MapEntry(k, v.code)),
  );
}

/// The groups of the tokens, in the order of the IR, with no color for more contrast.
Map<String, List<_Token>> _groups(Ir ir) {
  final groups = <String, List<_Token>>{};
  for (final MapEntry(key: path, value: entry) in ir.canonical.entries) {
    if (isContrast(path)) continue;
    (groups[groupOf(path)] ??= []).add(_token(path, entry as Json));
  }
  for (final MapEntry(key: group, value: tokens) in groups.entries) {
    final names = {for (final t in tokens) t.name};
    if (names.length != tokens.length) {
      throw StateError('Two tokens of the group $group have the same name');
    }
    final axes = {for (final t in tokens) ?t.axis};
    if (axes.length > 1) {
      throw StateError(
        'The group $group changes with ${axes.join(' and ')}: the emitter knows one axis for each group',
      );
    }
  }
  return groups;
}

/// The colors for more contrast, by the name of the color of the role that each one replaces.
Map<String, _Token> _contrasts(Ir ir, List<_Token> colors) {
  final contrasts = {
    for (final MapEntry(key: path, value: entry) in ir.canonical.entries)
      if (isContrast(path)) path.replaceFirst(_contrast, 'color.role.'): _token(path, entry as Json),
  };
  final roles = {for (final t in colors) t.path: t};
  for (final MapEntry(key: role, value: t) in contrasts.entries) {
    if (roles[role]?.axis != 'theme' || t.axis != 'theme') {
      throw StateError('${t.path} must have the axis theme, and it must have a color $role with the axis theme');
    }
  }
  return contrasts.map((role, t) => MapEntry(memberName(role), t));
}

/// The text of lib/src/tokens/tokens.g.dart.
String emitTokens(Ir ir) {
  final axes = {for (final MapEntry(:key, :value) in ir.axes.entries) key: _axis(key, value as Json)};
  final groups = _groups(ir);
  final contrasts = _contrasts(ir, groups['color']!);
  final body = StringBuffer()
    ..writeln('/// The design version of these tokens: the version of monorithm/design.')
    ..writeln("const String designVersion = '${ir.version}';")
    ..writeln()
    ..writeln('/// The contexts of the axis density. The fallback is ${axes['density']!.fallback}.')
    ..writeln('enum MonoDensity {')
    ..writeln(axes['density']!.contexts.map((c) => '  /// The context $c.\n  $c,').join('\n\n'))
    ..writeln('}');
  _writeTokens(body, axes, groups);
  _writeTextSizes(body, groups);
  for (final MapEntry(key: group, value: tokens) in groups.entries) {
    _writeGroup(body, group, tokens, axes, group == 'color' ? contrasts : const {});
  }

  final code = body.toString().replaceAll(RegExp(r'^ *///.*$', multiLine: true), '');
  final imports = <String, List<String>>{};
  for (final MapEntry(key: name, value: library) in _libraries.entries) {
    if (RegExp('\\b$name\\b').hasMatch(code)) {
      (imports[library] ??= []).add(name);
    }
  }
  String lines(bool Function(String library) test) => [
    for (final MapEntry(key: library, value: names) in imports.entries)
      if (test(library)) "import '$library' show ${(names..sort()).join(', ')};",
  ].join('\n');
  return '${header(ir.version)}\n\n'
      '${lines((l) => l.startsWith('dart:'))}\n\n'
      '${lines((l) => l.startsWith('package:'))}\n\n$body';
}

/// MonoTokens: the instances of the groups for one context of each axis.
void _writeTokens(StringBuffer out, Map<String, _Axis> axes, Map<String, List<_Token>> groups) {
  final fields = [for (final a in axes.values) a.field, 'moreContrast'];
  final parameters = [
    for (final a in axes.values) 'this.${a.field} = ${a.value(a.fallback)}',
    'this.moreContrast = false',
  ];
  out
    ..writeln()
    ..writeln('/// The tokens for one context of each axis: the theme ([brightness]) and the [density].')
    ..writeln('///')
    ..writeln('/// Get the tokens of a widget with `context.mono` or `MonoTheme.of(context)`.')
    ..writeln('final class MonoTokens {')
    ..writeln(
      '  /// The tokens for [brightness], [density], and [moreContrast]. The fallbacks are the fallbacks of the axes.',
    )
    ..writeln('  const MonoTokens({${parameters.join(', ')}});');
  for (final MapEntry(key: axis, value: a) in axes.entries) {
    out
      ..writeln()
      ..writeln('  /// The context of the axis $axis.')
      ..writeln('  final ${a.type} ${a.field};');
  }
  out
    ..writeln()
    ..writeln(
      '  /// True if the user asks the system for more contrast. Then some colors of the text and of the lines change.',
    )
    ..writeln('  final bool moreContrast;');
  for (final MapEntry(key: group, value: tokens) in groups.entries) {
    final type = groupClass(group);
    final axis = tokens.map((t) => t.axis).nonNulls.firstOrNull;
    out.writeln();
    if (axis == null) {
      out
        ..writeln('  /// The tokens $group.*. They do not change with an axis.')
        ..writeln('  $type get ${groupGetter(group)} => $type.tokens;');
      continue;
    }
    final a = axes[axis]!;
    String instance(String context) =>
        group == 'color' ? 'moreContrast ? $type.${context}MoreContrast : $type.$context' : '$type.$context';
    out
      ..writeln(
        '  /// The tokens $group.* for the context of the axis $axis${group == 'color' ? ' and for [moreContrast]' : ''}.',
      )
      ..writeln(
        '  $type get ${groupGetter(group)} => switch (${a.field}) {\n'
        '${a.contexts.map((c) => '    ${a.value(c)} => ${instance(c)},\n').join()}'
        '  };',
      );
  }
  final sizes = groups['font-size']!.map((t) => t.name);
  out
    ..writeln()
    ..writeln(
      '  /// The font size, the line height, and the letter spacing of the text size [size], for the [density].',
    )
    ..writeln('  MonoTextMetrics metrics(MonoTextSize size) => switch (size) {')
    ..writeln(
      sizes
          .map(
            (name) =>
                '    MonoTextSize.$name => MonoTextMetrics${arguments(['fontSize: fontSize.$name', 'lineHeight: lineHeight.$name', 'letterSpacing: letterSpacing.$name'], '    ')},',
          )
          .join('\n'),
    )
    ..writeln('  };')
    ..writeln()
    ..writeln('  @override')
    ..writeln(
      '  bool operator ==(Object other) => other is MonoTokens && ${fields.map((f) => 'other.$f == $f').join(' && ')};',
    )
    ..writeln()
    ..writeln('  @override')
    ..writeln('  int get hashCode => Object.hash(${fields.join(', ')});')
    ..writeln('}');
}

/// MonoTextSize and MonoTextMetrics. Each text size must have a font size, a line height, and a letter spacing.
void _writeTextSizes(StringBuffer out, Map<String, List<_Token>> groups) {
  final sizes = groups['font-size']!;
  for (final group in const ['line-height', 'letter-spacing']) {
    final names = {for (final t in groups[group]!) t.name};
    if (names.length != sizes.length || !sizes.every((t) => names.contains(t.name))) {
      throw StateError('The groups font-size and $group do not have the same names');
    }
  }
  out
    ..writeln()
    ..writeln('/// The text sizes of the design. Get the numbers of a text size with [MonoTokens.metrics].')
    ..writeln('enum MonoTextSize {')
    ..writeln(sizes.map((t) => '  /// ${t.description ?? 'The text size ${t.path}.'}\n  ${t.name},').join('\n\n'))
    ..writeln('}')
    ..writeln()
    ..writeln('/// The numbers of one [MonoTextSize] for one [MonoDensity].')
    ..writeln('final class MonoTextMetrics {')
    ..writeln('  /// The numbers of a text size.')
    ..writeln(
      '  const MonoTextMetrics({required this.fontSize, required this.lineHeight, required this.letterSpacing});',
    )
    ..writeln()
    ..writeln('  /// The font size in logical pixels, for the usual text size.')
    ..writeln('  final double fontSize;')
    ..writeln()
    ..writeln(
      '  /// The height of one line in logical pixels, for the usual text size. The script of the text can change it.',
    )
    ..writeln('  final double lineHeight;')
    ..writeln()
    ..writeln(
      '  /// The letter spacing as a multiple of the font size. It applies only to a script with letter spacing.',
    )
    ..writeln('  final double letterSpacing;')
    ..writeln()
    ..writeln('  @override')
    ..writeln(
      '  bool operator ==(Object other) =>\n'
      '      other is MonoTextMetrics &&\n'
      '      other.fontSize == fontSize &&\n'
      '      other.lineHeight == lineHeight &&\n'
      '      other.letterSpacing == letterSpacing;',
    )
    ..writeln()
    ..writeln('  @override')
    ..writeln('  int get hashCode => Object.hash(fontSize, lineHeight, letterSpacing);')
    ..writeln('}');
}

/// The class of a group, with one const instance for each context of its axis. The class of the colors also has one for
/// each context with more contrast.
void _writeGroup(
  StringBuffer out,
  String group,
  List<_Token> tokens,
  Map<String, _Axis> axes,
  Map<String, _Token> contrasts,
) {
  final type = groupClass(group);
  final axis = tokens.map((t) => t.axis).nonNulls.firstOrNull;
  if (axis == null && tokens.any((t) => t.name == 'tokens') ||
      axis != null && tokens.any((t) => axes[axis]!.contexts.contains(t.name))) {
    throw StateError('A token of the group $group has the name of an instance');
  }
  out
    ..writeln()
    ..writeln(
      axis == null
          ? '/// The tokens $group.*. They do not change with an axis.'
          : '/// The tokens $group.*, with one instance for each context of the axis $axis.',
    );
  if (_notes[group] case final note?) {
    out
      ..writeln('///')
      ..writeln('/// $note');
  }
  out
    ..writeln('final class $type {')
    ..writeln('  const $type._({\n${tokens.map((t) => '    required this.${t.name},\n').join()}  });');
  void instance(String name, String description, String Function(_Token t) value) => out
    ..writeln()
    ..writeln('  /// $description')
    ..writeln('  static const $type $name = $type._${arguments(tokens.map((t) => '${t.name}: ${value(t)}'), '  ')};');
  String of(_Token t, String context) => t.values[t.axis == null ? '' : context]!;
  if (axis == null) {
    instance('tokens', 'The values of the tokens.', (t) => of(t, ''));
  } else {
    for (final c in axes[axis]!.contexts) {
      instance(c, 'The values for the context $c of the axis $axis.', (t) => of(t, c));
    }
    if (contrasts.isNotEmpty) {
      for (final c in axes[axis]!.contexts) {
        instance(
          '${c}MoreContrast',
          'The values for the context $c of the axis $axis, for a user who asks the system for more contrast.',
          (t) => of(contrasts[t.name] ?? t, c),
        );
      }
    }
  }
  for (final t in tokens) {
    out
      ..writeln()
      ..writeln(t.description == null ? '  /// The token ${t.path}.' : '  /// ${t.path}: ${t.description}');
    if (contrasts[t.name] case final contrast?) {
      out
        ..writeln('  ///')
        ..writeln('  /// With more contrast, this is ${contrast.path}.');
    }
    out.writeln('  final ${t.type} ${t.name};');
  }
  out.writeln('}');
}
