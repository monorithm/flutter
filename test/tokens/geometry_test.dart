import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import 'ir.dart';
import 'members.g.dart';

void main() {
  test('geometry/count: each entry of each contract has one member', () {
    expect(contracts, hasLength(67));
    expect(geometryMembers.keys.toSet(), contracts.keys.toSet());
    for (final MapEntry(key: id, value: contract) in contracts.entries) {
      expect(contract['id'], id);
      expect(geometryMembers[id]!.keys, orderedEquals((contract['geometry'] as Json).keys), reason: id);
    }
  });

  for (final density in MonoDensity.values) {
    test('geometry/ir: each entry has the value of its contract: ${density.name}', () {
      final t = MonoTokens(density: density);
      for (final MapEntry(key: id, value: contract) in contracts.entries) {
        for (final MapEntry(:key, :value) in (contract['geometry'] as Json).entries) {
          final entry = value as Json;
          final number = entry['value'] as num;
          final path = entry['of'] as String?;
          expect(entry['unit'], path == null ? 'px' : isNull);
          expect(
            geometryMembers[id]![key]!(t),
            path == null ? number : number * (tokenMembers[path]!(t) as double),
            reason: '$id $key',
          );
        }
      }
    });
  }

  test('geometry/names: the parts of the key are in the name', () {
    const pointer = MonoTokens();
    const touch = MonoTokens(brightness: Brightness.light, density: MonoDensity.touch);
    expect(const ButtonGeometry(pointer).smPadding, 10);
    expect(const IconButtonGeometry(pointer).badgeInset, 6);
    expect(const TextFieldGeometry(pointer).multiLineMinHeight, 96);
    expect(const ChartGeometry(pointer).barOutline, 1.5);
    expect(const AvatarGeometry(pointer).xsInitialsMaxSize, 0.45 * 24);
    // A multiple of a token follows the density.
    expect(const SwitchGeometry(pointer).trackWidth, 36);
    expect(const SwitchGeometry(touch).trackWidth, 45);
    expect(const AccordionGeometry(pointer).focusOffset, -2);
  });
}
