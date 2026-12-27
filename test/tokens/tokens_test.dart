import 'dart:ui' show Brightness;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart' show designVersion;

import 'ir.dart';
import 'members.g.dart';

/// The tokens for each combination of the contexts.
final List<MonoTokens> _combinations = [
  for (final brightness in Brightness.values)
    for (final density in MonoDensity.values)
      for (final moreContrast in [false, true])
        MonoTokens(brightness: brightness, density: density, moreContrast: moreContrast),
];

String _label(MonoTokens t) =>
    '${t.brightness.name}, ${t.density.name}, ${t.moreContrast ? 'more contrast' : 'usual contrast'}';

/// The value of the token [path] in the IR for the contexts of [t].
Object? _source(String path, MonoTokens t) {
  final entry = canonical[path] as Json;
  final axes = (entry['axes'] as List?) ?? const [];
  if (axes.isEmpty) return entry['value'];
  final context = switch (axes.single as String) {
    'theme' => 'theme=${t.brightness.name}',
    'density' => 'density=${t.density.name}',
    final axis => fail('$path has the axis $axis'),
  };
  return (entry['values'] as Json)[context];
}

double _px(Object? value) {
  final dimension = value as Json;
  expect(dimension['unit'], 'px');
  return (dimension['value'] as num).toDouble();
}

Color _color(Object? value) {
  final c = value as Json;
  final rgb = int.parse((c['hex'] as String).substring(1), radix: 16);
  final alpha = (c['alpha'] as num).toDouble();
  if (alpha == 1) return Color(0xFF000000 | rgb);
  return Color.from(
    alpha: alpha,
    red: (rgb >> 16 & 0xFF) / 255,
    green: (rgb >> 8 & 0xFF) / 255,
    blue: (rgb & 0xFF) / 255,
  );
}

/// Compares the member of a token with its value in the IR.
void _expectValue(String path, String type, Object? source, Object member) {
  switch (type) {
    case 'color':
      expect(member, _color(source), reason: path);
    case 'dimension':
      expect(member, _px(source), reason: path);
    case 'number':
      expect(member, isA<double>(), reason: path);
      expect(member, source, reason: path);
    case 'duration':
      final duration = source as Json;
      expect(duration['unit'], 'ms', reason: path);
      expect(member, Duration(milliseconds: duration['value'] as int), reason: path);
    case 'cubicBezier':
      final curve = member as Cubic;
      expect([curve.a, curve.b, curve.c, curve.d], source, reason: path);
    case 'transition':
      final entry = canonical[path] as Json;
      final extension = (entry['extensions'] as Json)['dev.monorithm'] as Json;
      final spring = member as SpringDescription;
      expect(
        {'stiffness': spring.stiffness, 'damping': spring.damping, 'mass': spring.mass},
        extension['spring'],
        reason: path,
      );
    case 'fontWeight':
      expect((member as FontWeight).value, source, reason: path);
    case 'fontFamily':
      expect(member, (source as List).first, reason: path);
    case 'shadow':
      // The first shadow of the source is on top. Flutter paints the last shadow on top.
      final layers = (source is List ? source : [source]).reversed.toList();
      final shadows = member as List<BoxShadow>;
      expect(shadows, hasLength(layers.length), reason: path);
      for (final (i, layer) in layers.cast<Json>().indexed) {
        final shadow = shadows[i];
        expect(shadow.color, _color(layer['color']), reason: path);
        expect(shadow.offset, Offset(_px(layer['offsetX']), _px(layer['offsetY'])), reason: path);
        expect(shadow.spreadRadius, _px(layer['spread']), reason: path);
        // The sigma of a CSS blur is one half of the blur.
        expect(shadow.blurSigma, closeTo(_px(layer['blur']) / 2, 0.001), reason: path);
      }
    default:
      fail('$path has the type $type');
  }
}

void main() {
  final contrasts = {
    for (final path in canonical.keys)
      if (path.startsWith('color.contrast.')) path.replaceFirst('color.contrast.', 'color.role.'): path,
  };

  test('tokens/count: each token of the pinned IR has one member', () {
    expect(designVersion, version);
    expect(canonical.length, greaterThan(250));
    expect(contrasts, hasLength(6));
    expect(tokenMembers.keys.toSet(), {
      for (final path in canonical.keys)
        if (!contrasts.containsValue(path)) path,
    });
    expect(tokenMembers.length + contrasts.length, canonical.length);
  });

  for (final t in _combinations) {
    test('tokens/ir: each token has the value of the pinned IR: ${_label(t)}', () {
      for (final MapEntry(key: path, value: member) in tokenMembers.entries) {
        final from = t.moreContrast ? contrasts[path] ?? path : path;
        final type = (canonical[path] as Json)['type'] as String;
        _expectValue(from, type, _source(from, t), member(t));
      }
    });
  }

  test('tokens/names: the names of the groups that have a rule of their own', () {
    const t = MonoTokens();
    // A name that starts with a digit gets the prefix x.
    expect([t.space.x05, t.space.x4], [2, 16]);
    // A word of Dart gets a prefix, and the other directions get the same prefix.
    expect(t.easing.easeIn, isA<Cubic>());
    expect(t.easing.easeOut, isA<Cubic>());
    expect(t.easing.easeInOut, isA<Cubic>());
    expect(t.easing.standard, isA<Cubic>());
    expect(t.easing.linear.transform(0.25), closeTo(0.25, 0.001));
    expect(t.easing.pop.transform(0.7), greaterThan(1));
    expect(t.spring.control, isA<SpringDescription>());
    expect(t.fontFamily.text, 'Inter');
    expect(t.fontFamily.code, 'JetBrains Mono');
    expect(
      [t.fontWeight.regular, t.fontWeight.strong, t.fontWeight.bold],
      [FontWeight.w400, FontWeight.w500, FontWeight.w600],
    );
  });

  test('tokens/axes: MonoTokens selects the instances of each context', () {
    const tokens = MonoTokens(brightness: Brightness.light, density: MonoDensity.touch);
    expect(tokens.color, same(MonoColor.light));
    expect(tokens.shadow, same(MonoShadow.light));
    expect(tokens.size, same(MonoSize.touch));
    expect(tokens.duration, same(MonoDuration.tokens));

    // The fallbacks of the axes of the IR: dark and pointer.
    final axes = irFile('axes.json');
    expect((axes['theme'] as Json)['default'], 'dark');
    expect((axes['density'] as Json)['default'], 'pointer');
    expect(const MonoTokens().color, same(MonoColor.dark));
    expect(const MonoTokens().size, same(MonoSize.pointer));
    expect(const MonoTokens().moreContrast, isFalse);
  });

  test('tokens/contrast: more contrast changes only the six colors', () {
    const dark = MonoTokens(moreContrast: true);
    const light = MonoTokens(brightness: Brightness.light, moreContrast: true);
    expect(dark.color, same(MonoColor.darkMoreContrast));
    expect(light.color, same(MonoColor.lightMoreContrast));
    for (final t in [dark, light]) {
      final usual = MonoTokens(brightness: t.brightness);
      final changed = {
        for (final MapEntry(key: path, value: member) in tokenMembers.entries)
          if (member(t) != member(usual)) path,
      };
      expect(changed, {
        'color.role.fg-2',
        'color.role.fg-muted',
        'color.role.line-subtle',
        'color.role.line',
        'color.role.line-strong',
        'color.role.field-line',
      });
    }
    expect(MonoColor.darkMoreContrast.fg2, _color(_source('color.contrast.fg-2', dark)));
    expect(MonoColor.lightMoreContrast.fieldLine, _color(_source('color.contrast.field-line', light)));
  });

  test('tokens/equal: two objects with the same contexts are equal', () {
    for (final t in _combinations) {
      final same = MonoTokens(brightness: t.brightness, density: t.density, moreContrast: t.moreContrast);
      expect(same, t);
      expect(same.hashCode, t.hashCode);
    }
    expect(_combinations.toSet(), hasLength(8));
  });

  test('tokens/metrics: each text size has the three numbers of the IR', () {
    final sizes = [
      for (final path in canonical.keys)
        if (path.startsWith('font-size.')) path.substring('font-size.'.length),
    ];
    expect(MonoTextSize.values, hasLength(sizes.length));
    for (final (i, size) in sizes.indexed) {
      final value = MonoTextSize.values[i];
      expect(value.name.toLowerCase(), size.replaceAll('-', '').toLowerCase());
      for (final density in MonoDensity.values) {
        final t = MonoTokens(density: density);
        final metrics = t.metrics(value);
        expect(metrics.fontSize, _px(_source('font-size.$size', t)));
        expect(metrics.lineHeight, _px(_source('line-height.$size', t)));
        expect(metrics.letterSpacing, _source('letter-spacing.$size', t));
        expect(metrics, t.metrics(value));
        expect(metrics.hashCode, t.metrics(value).hashCode);
      }
    }
    // The label of a tab does not change with the density.
    expect(
      const MonoTokens().metrics(MonoTextSize.tabLabel),
      const MonoTokens(density: MonoDensity.touch).metrics(MonoTextSize.tabLabel),
    );
  });
}
