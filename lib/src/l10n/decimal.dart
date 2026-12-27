/// The method that removes the digits that do not show.
enum DecimalRounding {
  /// To the nearest number. A half goes away from zero, as people learn it in school.
  half,

  /// Away from zero.
  up,

  /// To zero.
  down,
}

/// A number as its decimal digits.
///
/// A `double` has a binary value, and its text has a decimal value. The package rounds the number that the reader sees: 1.005 with two
/// decimals is 1.01, although the binary value is less than 1.005. There is no `double` arithmetic after this class has the number.
class Decimal {
  const Decimal._(this._digits, this._point, {required this.isNegative});

  /// The shortest decimal number that `double` reads as [value]. [value] must be finite.
  factory Decimal.of(num value) {
    var text = value.toString();
    final isNegative = text.startsWith('-');
    if (isNegative) text = text.substring(1);
    var exponent = 0;
    final e = text.indexOf('e');
    if (e >= 0) {
      exponent = int.parse(text.substring(e + 1));
      text = text.substring(0, e);
    }
    final dot = text.indexOf('.');
    final whole = dot < 0 ? text : text.substring(0, dot);
    final fraction = dot < 0 ? '' : text.substring(dot + 1);
    return Decimal._plain(whole + fraction, whole.length + exponent, isNegative: isNegative);
  }

  /// The number that has [minor] as its digits, with [decimals] digits after the decimal sign: 2550 and 2 are 25.50.
  factory Decimal.minor(int minor, int decimals) => Decimal.of(minor).shift(-decimals);

  /// Removes the zeros at the start and at the end.
  factory Decimal._plain(String digits, int point, {required bool isNegative}) {
    var start = 0;
    var end = digits.length;
    while (start < end && digits.codeUnitAt(start) == 0x30) {
      start += 1;
    }
    while (end > start && digits.codeUnitAt(end - 1) == 0x30) {
      end -= 1;
    }
    return Decimal._(digits.substring(start, end), start == end ? 0 : point - start, isNegative: isNegative);
  }

  /// The digits, with no zero at the start and at the end. Zero has no digits.
  final String _digits;

  /// The count of digits before the decimal sign. It is negative for a number such as 0.001.
  final int _point;

  /// The number has a minus sign. Zero can also have it, for example after a round of -0.4: see [isZero].
  final bool isNegative;

  /// The number is zero.
  bool get isZero => _digits.isEmpty;

  /// The count of digits before the decimal sign. A number less than 1 has zero digits or less.
  int get magnitude => _point;

  /// The number times ten to the power [places].
  Decimal shift(int places) => isZero ? this : Decimal._(_digits, _point + places, isNegative: isNegative);

  /// The number with [decimals] digits or less after the decimal sign.
  Decimal round(int decimals, [DecimalRounding rounding = DecimalRounding.half]) {
    final end = _point + decimals;
    if (end >= _digits.length) return this;
    final kept = end > 0 ? _digits.substring(0, end) : '';
    final isUp = switch (rounding) {
      DecimalRounding.half => end >= 0 && _digits.codeUnitAt(end) >= 0x35,
      DecimalRounding.up => true,
      DecimalRounding.down => false,
    };
    if (!isUp) return Decimal._plain(kept, _point, isNegative: isNegative);
    // One more in the last place. Each 9 at the end becomes a zero, and a zero at the end does not stay in the digits.
    var last = kept.length - 1;
    while (last >= 0 && kept.codeUnitAt(last) == 0x39) {
      last -= 1;
    }
    if (last < 0) {
      return Decimal._('1', (end > 0 ? _point : -decimals) + 1, isNegative: isNegative);
    }
    final next = String.fromCharCode(kept.codeUnitAt(last) + 1);
    return Decimal._(kept.substring(0, last) + next, _point, isNegative: isNegative);
  }

  /// The digits before the decimal sign, "0" for a number less than 1.
  String get whole => _point <= 0 ? '0' : _digits.padRight(_point, '0').substring(0, _point);

  /// The digits after the decimal sign, with zeros up to [min] digits.
  String fraction(int min) {
    final digits = _point >= _digits.length
        ? ''
        : _point >= 0
        ? _digits.substring(_point)
        : '0' * -_point + _digits;
    return digits.padRight(min, '0');
  }
}
