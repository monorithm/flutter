import 'dart:ui' show TextDirection;

/// The first and the last code point of each run of characters that have the direction from right to left (the classes R and AL of
/// Unicode).
const List<int> _rightToLeft = [
  ...[0x05be, 0x05be, 0x05c0, 0x05c0, 0x05c3, 0x05c3, 0x05c6, 0x05c6],
  ...[0x05d0, 0x05f4, 0x0608, 0x0608, 0x060b, 0x060b, 0x060d, 0x060d],
  ...[0x061b, 0x064a, 0x066d, 0x066f, 0x0671, 0x06d5, 0x06e5, 0x06e6],
  ...[0x06ee, 0x06ef, 0x06fa, 0x0710, 0x0712, 0x072f, 0x074d, 0x07a5],
  ...[0x07b1, 0x07ea, 0x07f4, 0x07f5, 0x07fa, 0x07fa, 0x07fe, 0x0815],
  ...[0x081a, 0x081a, 0x0824, 0x0824, 0x0828, 0x0828, 0x0830, 0x0858],
  ...[0x085e, 0x088f, 0x08a0, 0x08c9, 0x200f, 0x200f, 0xfb1d, 0xfb1d],
  ...[0xfb1f, 0xfb28, 0xfb2a, 0xfd3d, 0xfd50, 0xfdfc, 0xfe70, 0xfefc],
  ...[0x10800, 0x1091b, 0x10920, 0x10a00, 0x10a10, 0x10a35, 0x10a40, 0x10ae4],
  ...[0x10aeb, 0x10b35, 0x10b40, 0x10d23, 0x10d40, 0x10d68, 0x10d6f, 0x10e5f],
  ...[0x10e80, 0x10ea9, 0x10ead, 0x10ef9, 0x10f00, 0x10f45, 0x10f51, 0x10f81],
  ...[0x10f86, 0x10ff6, 0x1e800, 0x1e8cf, 0x1e900, 0x1e943, 0x1e94b, 0x1eebb],
];

/// The characters that have the direction from left to right, when they are not in [_rightToLeft]: the letters, the vowel signs
/// with a width, and the digits of the scripts that are not Latin and not Arabic.
final RegExp _strong = RegExp(r'[\p{L}\p{Nl}\p{Mc}\p{Nd}]', unicode: true);

/// The first digits of the runs of ten digits that have no direction: Latin, Arabic, Persian, full-width, and the digits of mathematics.
bool _isWeakDigit(int rune) =>
    rune >= 0x30 && rune <= 0x39 ||
    rune >= 0x0660 && rune <= 0x0669 ||
    rune >= 0x06f0 && rune <= 0x06f9 ||
    rune >= 0xff10 && rune <= 0xff19 ||
    rune >= 0x10d30 && rune <= 0x10d39 ||
    rune >= 0x1d7ce && rune <= 0x1d7ff ||
    rune >= 0x1fbf0 && rune <= 0x1fbf9;

bool _isRightToLeft(int rune) {
  var low = 0;
  var high = _rightToLeft.length ~/ 2 - 1;
  while (low <= high) {
    final middle = (low + high) >> 1;
    if (rune < _rightToLeft[2 * middle]) {
      high = middle - 1;
    } else if (rune > _rightToLeft[2 * middle + 1]) {
      low = middle + 1;
    } else {
      return true;
    }
  }
  return false;
}

/// The direction of one character, or null for a digit, a space, a punctuation mark, and each other character with no direction.
TextDirection? _directionOfRune(int rune) {
  if (rune < 0x80) {
    final letter = rune | 0x20;
    return letter >= 0x61 && letter <= 0x7a ? TextDirection.ltr : null;
  }
  // The marks that a writer cannot see: from left to right, and the mark of Arabic. The mark U+200F is in the table.
  if (rune == 0x200e) return TextDirection.ltr;
  if (rune == 0x061c || _isRightToLeft(rune)) return TextDirection.rtl;
  if (_isWeakDigit(rune)) return null;
  return _strong.hasMatch(String.fromCharCode(rune)) ? TextDirection.ltr : null;
}

/// The direction of the first letter of [text], or null for a text with no letter, for example a number.
///
/// This is the rule of Unicode for a text whose direction is not known. A part that [isolate] made does not count, because it has
/// its own direction.
TextDirection? firstStrongDirection(String text) {
  var depth = 0;
  for (final rune in text.runes) {
    if (rune >= 0x2066 && rune <= 0x2068) {
      depth += 1;
    } else if (rune == 0x2069) {
      if (depth > 0) depth -= 1;
    } else if (depth == 0) {
      final direction = _directionOfRune(rune);
      if (direction != null) return direction;
    }
  }
  return null;
}

/// The direction of [text], or [fallback] for a text with no letter.
///
/// The default is left to right, as in a browser. Thus "024 555 0100", "100 %", and "5+" keep their sequence in a layout from
/// right to left. A field gives the direction of the layout, because an empty text has no sequence.
///
/// Use it for each text of a person: a message, a name, a comment. The text of the package has the direction of the locale.
TextDirection directionOf(String text, [TextDirection fallback = TextDirection.ltr]) =>
    firstStrongDirection(text) ?? fallback;

/// Puts [text] between the marks U+2068 and U+2069, for a name inside a different text.
///
/// Without the marks, a name in Hebrew or in Arabic changes the sequence of the words and of the numbers around it, and a name in
/// Latin does it in a text from right to left. An empty text stays empty.
String isolate(String text) {
  if (text.isEmpty) return text;
  // A mark in the text that has no second mark would end the part too soon, or it would not end.
  final inner = StringBuffer();
  var depth = 0;
  for (final rune in text.runes) {
    if (rune >= 0x2066 && rune <= 0x2068) depth += 1;
    if (rune == 0x2069) {
      if (depth == 0) continue;
      depth -= 1;
    }
    inner.writeCharCode(rune);
  }
  return '\u2068$inner${'\u2069' * (depth + 1)}';
}
