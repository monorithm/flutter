import 'dart:ui' show Locale;

import 'number_signs.dart';

/// The code point of the digit zero of each script with decimal digits. The nine digits after it come next.
const List<int> _zeros = [
  ...[0x0030, 0x0660, 0x06f0, 0x07c0, 0x0966, 0x09e6, 0x0a66, 0x0ae6, 0x0b66],
  ...[0x0be6, 0x0c66, 0x0ce6, 0x0d66, 0x0de6, 0x0e50, 0x0ed0, 0x0f20, 0x1040],
  ...[0x1090, 0x17e0, 0x1810, 0x1946, 0x19d0, 0x1a80, 0x1a90, 0x1b50, 0x1bb0],
  ...[0x1c40, 0x1c50, 0xa620, 0xa8d0, 0xa900, 0xa9d0, 0xa9f0, 0xaa50, 0xabf0],
  ...[0xff10, 0x104a0, 0x10d30, 0x10d40, 0x11066, 0x110f0, 0x11136, 0x111d0],
  ...[0x112f0, 0x11450, 0x114d0, 0x11650, 0x116c0, 0x116d0, 0x116da, 0x11730],
  ...[0x118e0, 0x11950, 0x11bf0, 0x11c50, 0x11d50, 0x11da0, 0x11de0, 0x11f50],
  ...[0x16130, 0x16a60, 0x16ac0, 0x16b50, 0x16d70, 0x1ccf0, 0x1d7ce, 0x1d7d8],
  ...[0x1d7e2, 0x1d7ec, 0x1d7f6, 0x1e140, 0x1e2f0, 0x1e4f0, 0x1e5f1, 0x1e950],
  0x1fbf0,
];

/// The value of a decimal digit of each script, from 0 to 9, for example 5 for U+0665. Null for a different character.
int? digitValue(int codePoint) {
  if (codePoint < 0x80) {
    return codePoint >= 0x30 && codePoint <= 0x39 ? codePoint - 0x30 : null;
  }
  var low = 0;
  var high = _zeros.length - 1;
  while (low < high) {
    final middle = (low + high + 1) >> 1;
    if (_zeros[middle] <= codePoint) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  final value = codePoint - _zeros[low];
  return value < 10 ? value : null;
}

/// [text] with a Latin digit for each decimal digit of a different script. The other characters stay.
///
/// A field that accepts the digits of each script gives its text to this function, before it stores the text or examines it.
String toLatinDigits(String text) => _withZero(text, 0x30);

/// [text] with the digits of [locale] for all its decimal digits. The other characters stay, thus the function is also
/// for a code or a phone number. For a number, use `MonoFormats`: it also writes the signs of the locale.
String toLocaleDigits(String text, Locale locale) => _withZero(text, NumberSigns.of(locale).zero);

String _withZero(String text, int zero) {
  // Most texts have no digit to change, and they stay the same object.
  StringBuffer? result;
  var at = 0;
  for (final rune in text.runes) {
    final value = digitValue(rune);
    if (value != null && zero + value != rune) {
      result ??= StringBuffer(text.substring(0, at));
      result.writeCharCode(zero + value);
    } else {
      result?.writeCharCode(rune);
    }
    at += rune > 0xffff ? 2 : 1;
  }
  return result?.toString() ?? text;
}
