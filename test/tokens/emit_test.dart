import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/emit.dart' show outputs;
import '../../tool/src/emit_geometry.dart';
import '../../tool/src/emit_icons.dart';
import '../../tool/src/emit_ir.dart';
import '../../tool/src/emit_names.dart';
import '../../tool/src/emit_path.dart';
import '../../tool/src/emit_tokens.dart';

void main() {
  final ir = Ir.read();

  /// The IR with one more token.
  Ir withToken(String path, Json entry) => Ir(ir.version, {
    ...ir.files,
    'canonical.json': {...ir.canonical, path: entry},
  });

  /// The IR with one more entry in the geometry of the button.
  Ir withEntry(String key, Json entry) {
    final button = ir.files['contracts/button.json']!;
    return Ir(ir.version, {
      ...ir.files,
      'contracts/button.json': {
        ...button,
        'geometry': {...button['geometry'] as Json, key: entry},
      },
    });
  }

  Matcher stops(String text) => throwsA(isA<StateError>().having((e) => e.message, 'message', contains(text)));

  test('emit/drift: each file is the output of the emitter', () {
    for (final MapEntry(key: path, value: emit) in outputs.entries) {
      final text = File(path).readAsStringSync();
      expect(text == emit(ir), isTrue, reason: path);
      final isAscii = text.codeUnits.every((c) => c == 10 || c >= 32 && c < 127);
      expect(isAscii, isTrue, reason: path);
    }
  });

  test('emit/unknown: data that the emitter does not know is an error', () {
    expect(
      () => emitTokens(withToken('size.new', {'type': 'gradient', 'value': 1})),
      stops('size.new: the emitter does not know the type gradient'),
    );
    expect(
      () => emitTokens(
        withToken('size.new', {
          'type': 'dimension',
          'value': {'value': 1, 'unit': 'rem'},
        }),
      ),
      stops('knows only px, not rem'),
    );
    expect(
      () => emitTokens(
        withToken('size.new', {
          'type': 'dimension',
          'axes': ['platform'],
          'values': {
            'platform=tv': {'value': 1, 'unit': 'px'},
          },
        }),
      ),
      throwsStateError,
    );
    expect(
      () => emitTokens(
        withToken('color.contrast.new', {
          'type': 'color',
          'value': {'hex': '#ffffff', 'alpha': 1},
        }),
      ),
      stops('color.role.new'),
    );
    // A text size with no line height.
    expect(
      () => emitTokens(
        withToken('font-size.new', {
          'type': 'dimension',
          'value': {'value': 1, 'unit': 'px'},
        }),
      ),
      stops('do not have the same names'),
    );
  });

  test('emit/geometry: a multiple of a token must be a dimension', () {
    expect(
      () => emitGeometry(withEntry('new.size', {'value': 2, 'of': 'layer.toast'})),
      stops('layer.toast is not a token with a dimension'),
    );
    expect(() => emitGeometry(withEntry('new.size', {'value': 2, 'of': 'size.no'})), throwsStateError);
    expect(() => emitGeometry(withEntry('sm-padding', {'value': 2, 'unit': 'px'})), stops('is not free'));
    final text = emitGeometry(withEntry('new.size', {'value': 1.75, 'of': 'size.control-unit'}));
    expect(text, contains('double get newSize => 1.75 * tokens.size.controlUnit;'));
  });

  test('emit/names: a word of Dart gets a prefix or a suffix', () {
    expect(memberName('size.control-md'), 'controlMd');
    expect(memberName('color.role.accent-fg'), 'accentFg');
    expect(memberName('space.0-5'), 'x05');
    expect(memberName('easing.in'), 'easeIn');
    expect(memberName('easing.out'), 'easeOut');
    expect(memberName('easing.in-out'), 'easeInOut');
    expect(memberName('font-size.default'), 'fontSizeDefault');
    expect(iconName('chevron-right'), 'chevronRight');
    expect(iconName('switch'), 'switchIcon');
    // No icon of the design has such a name now. The names export and external are correct names of a member.
    final icons = (ir.files['icons.json']!['icons'] as List).cast<Json>();
    expect(icons.map((i) => camel(wordsOf(i['name'] as String))).where(isReserved), isEmpty);
  });

  test('emit/blur: a CSS blur becomes the radius with the same look', () {
    expect(blurRadius(0), 0);
    expect(blurRadius(1), 0);
    expect(blurRadius(2), closeTo(0.866, 0.001));
    expect(blurRadius(3), closeTo(1.732, 0.001));
    expect(blurRadius(4), closeTo(2.598, 0.001));
    expect(blurRadius(32), closeTo(26.847, 0.001));
  });

  test('emit/path: the commands of a path become absolute commands', () {
    // A move with more points draws lines, and a command stays for the numbers after it.
    expect(pathOps('M1 2 3 4'), [0, 1, 2, 1, 3, 4]);
    expect(pathOps('m1 2 3 4h1v-2H0V0'), [
      ...[0, 1, 2, 1, 4, 6],
      ...[1, 5, 6, 1, 5, 4, 1, 0, 4, 1, 0, 0],
    ]);
    expect(pathOps('M1,2l.5-.5.5.5'), [0, 1, 2, 1, 1.5, 1.5, 1, 2, 2]);
    expect(pathOps('M1e1 2E-1'), [0, 10, 0.2]);
    // After a close, a command starts at the start of the line.
    expect(pathOps('M1 1h2v2zh-1'), [
      ...[0, 1, 1, 1, 3, 1, 1, 3, 3, 3],
      ...[0, 1, 1, 1, 0, 1],
    ]);
    // The mirror of the last control point. With no curve before it, the control point is the current point.
    expect(pathOps('M0 0C0 1 1 2 2 2S4 3 4 4'), [
      ...[0, 0, 0, 2, 0, 1, 1, 2, 2, 2],
      ...[2, 3, 2, 4, 3, 4, 4],
    ]);
    expect(pathOps('M1 1s1 0 1 1'), [0, 1, 1, 2, 1, 1, 2, 1, 2, 2]);
    // A quadratic curve.
    expect(pathOps('M0 0Q3 0 3 3T6 6'), [
      ...[0, 0, 0, 2, 2, 0, 3, 1, 3, 3],
      ...[2, 3, 5, 4, 6, 6, 6],
    ]);
  });

  test('emit/arc: an arc becomes cubic curves of 90 degrees or less', () {
    // One quarter of a circle, with the handle 0.5523 times the radius. The flags can have no space after them.
    expect(pathOps('M0 0A10 10 0 0110 10'), [
      ...[0, 0, 0],
      ...[2, 5.523, 0, 10, 4.477, 10, 10],
    ]);
    // One half of a circle has two curves, and the large part has three.
    expect(pathOps('M0 0a5 5 0 0 1 10 0').where((n) => n == 2), hasLength(2));
    expect(pathOps('M0 0a5 5 0 1 0 5 5'), hasLength(3 + 3 * 7));
    // A radius that is too small becomes larger, and a radius of 0 gives a line.
    expect(pathOps('M0 0a1 1 0 0 1 10 0'), pathOps('M0 0a5 5 0 0 1 10 0'));
    expect(pathOps('M0 0a0 5 0 0 1 10 0'), [0, 0, 0, 1, 10, 0]);
    expect(pathOps('M4 4a5 5 0 0 1 0 0'), [0, 4, 4]);
  });

  test('emit/path-error: path data with an error stops the emitter', () {
    for (final data in ['L1 1', '1 1', 'M1', 'M1 1b2', 'M1 1a1 1 0 2 0 1 1']) {
      expect(() => pathOps(data), throwsFormatException, reason: data);
    }
  });
}
