import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/l10n/decimal.dart';

String _text(Decimal value, [int minDecimals = 0]) {
  final fraction = value.fraction(minDecimals);
  return '${value.isNegative && !value.isZero ? '-' : ''}${value.whole}${fraction.isEmpty ? '' : '.$fraction'}';
}

void main() {
  test('reads each form that Dart writes for a number', () {
    const numbers = <(num, String)>[
      ...[(0, '0'), (-0.0, '0'), (1, '1'), (-120, '-120'), (0.5, '0.5'), (1234.5678, '1234.5678')],
      ...[(1e21, '1000000000000000000000'), (1.5e22, '15000000000000000000000'), (1e-7, '0.0000001')],
      ...[(-2.5e-10, '-0.00000000025'), (9007199254740991, '9007199254740991')],
    ];
    for (final (value, text) in numbers) {
      expect(_text(Decimal.of(value)), text);
    }
  });

  test('rounds the decimal digits that the reader sees, and a half goes away from zero', () {
    expect(_text(Decimal.of(1.005).round(2)), '1.01');
    expect(_text(Decimal.of(-1.005).round(2)), '-1.01');
    expect(_text(Decimal.of(2.5).round(0)), '3');
    expect(_text(Decimal.of(0.5).round(0)), '1');
    expect(_text(Decimal.of(0.49).round(0)), '0');
    expect(_text(Decimal.of(0.04).round(0)), '0');
    expect(_text(Decimal.of(999.96).round(1)), '1000');
    expect(_text(Decimal.of(0.0996).round(2)), '0.1');
    expect(_text(Decimal.of(12.34).round(5)), '12.34');
    expect(_text(Decimal.of(1.25).round(1, DecimalRounding.down)), '1.2');
    expect(_text(Decimal.of(1.21).round(1, DecimalRounding.up)), '1.3');
    expect(_text(Decimal.of(1.2).round(1, DecimalRounding.up)), '1.2');
    expect(_text(Decimal.of(0.001).round(1, DecimalRounding.up)), '0.1');
  });

  test('a number that is zero after its round tells it', () {
    final value = Decimal.of(-0.004).round(2);
    expect([value.isZero, value.isNegative, _text(value, 2)], [true, true, '0.00']);
  });

  test('moves the decimal sign with no error', () {
    expect(_text(Decimal.minor(2550, 2), 2), '25.50');
    expect(_text(Decimal.minor(5, 3), 3), '0.005');
    expect(_text(Decimal.minor(9007199254740991, 2), 2), '90071992547409.91');
    expect(_text(Decimal.of(0.07).shift(2)), '7');
    expect([Decimal.of(950).magnitude, Decimal.of(0.95).magnitude, Decimal.of(0.01).magnitude], [3, 0, -1]);
  });
}
