/// The sign first, before a number or before a short name: "-5", "-US$5", "-F CFA 5", "-%5". Not "-" alone.
final RegExp _signFirst = RegExp(r'^([\p{Cf}\s]*)-(?!\s+\p{L})(?=[^\p{Nd}-]{0,10}\p{Nd})', unicode: true);

/// The currency or the unit first, as in Dutch and in the formats of Switzerland: "\u20ac -5", "$-5", "CHF-5". With no space
/// and no sign of a currency, only the codes that these formats often have: a text such as "TOP-10" is not an amount, and TOP is also
/// the code of a currency.
final RegExp _nameFirst = RegExp(
  r'^([^\p{Nd}-]{0,10}(?:\s|\p{Sc}\p{L}{0,2}|CHF|Fr\.|EUR|USD|GBP))-(?=\p{Nd})',
  unicode: true,
);

/// The sign last, as in Frisian: "\u20ac 5,00-". In "\u20ac 5,-" the hyphen tells that there are no cents.
final RegExp _signLast = RegExp(r'^([^\p{Nd}-]{0,3}\p{Sc}\s*\p{Nd}(?:[\p{Nd}.,]*\p{Nd})?)-$', unicode: true);

/// The sign of a number after the first one, directly before the number or its currency: "-5 (-3%)", "-US$5 to -US$3",
/// "-R$ 5 (-R$ 3)", "CHF-5 (CHF-3)".
final RegExp _signLater = RegExp(
  r'(?<![\p{L}\p{Nd}-](?<!CHF|EUR|USD|GBP))-(?=(?:%|\p{L}*\p{Sc}\s?|\p{L}[\p{L}.\s]{0,8}\s)?\p{Nd})',
  unicode: true,
);

/// The true minus sign of a number, before the number or directly after it. Not the sign of a subtraction.
final RegExp _trueMinus = RegExp(
  r'(?<!\p{Nd}\s*)\u2212(?=[^\p{Nd}\u2212]{0,10}\p{Nd})|(?<=\p{Nd})\u2212$',
  unicode: true,
);

/// A number that the app wrote as a text, with the true minus sign U+2212. A different text stays, for example a code or a date.
///
/// When the first number has the sign, each negative number after it gets the same sign. The numbers of `MonoFormats` already have it.
String withTrueMinus(String text) {
  // Most texts have no hyphen.
  if (!text.contains('-')) return text;
  final first = [
    _signFirst,
    _nameFirst,
    _signLast,
  ].fold(text, (now, sign) => now.replaceFirstMapped(sign, (match) => '${match[1]}\u2212'));
  return first.contains('\u2212') ? first.replaceAll(_signLater, '\u2212') : first;
}

/// The sign of a negative number with a currency before it, and the text from the sign to the number: "$\u22125",
/// "\u2212\u20ac 5", "\u2212F CFA 5".
final RegExp _signs = RegExp(r'\p{Sc}?\u2212[^\p{Nd}\u2212]{0,10}(?=\p{Nd})', unicode: true);

/// The places next to the sign where a line can end with no space.
final RegExp _besideSign = RegExp(r'(?<=\p{Sc})(?=\u2212)|(?<=\u2212)(?=[^\p{L}\p{Nd}\s])', unicode: true);

/// The same text with no line break between the sign of a negative number and the number. Without it, a line can end after the
/// minus sign, and the next line then shows a positive number. An app can write a normal space after the currency.
String keptTogether(String text) => text.contains('\u2212')
    ? text.replaceAllMapped(_signs, (match) => match[0]!.replaceAll(' ', '\u00a0').replaceAll(_besideSign, '\u2060'))
    : text;

/// The marks for the direction and for the line break, which a copy does not have.
final RegExp _marks = RegExp(
  r'[\u2060\u2066-\u2069]|[\u200e\u200f\u061c](?=[^\p{L}\p{Nd}]*\p{Nd})|(?<=\p{Nd}[^\p{L}\p{Nd}]*)[\u200e\u200f\u061c]',
  unicode: true,
);

/// The spaces that do not break a line. They are between the groups of a number, and between a number and its unit.
final RegExp _fixedSpaces = RegExp('[\u00a0\u202f]');

/// The text for a copy: the hyphen for the true minus sign of each number, and a normal space for each space that does not break a
/// line. A spreadsheet and many other programs do not read the special signs in a number. The invisible marks go away, because a
/// spreadsheet then reads a word.
String withPlainMinus(String text) {
  final plain = text.replaceAll(_marks, '').replaceAll(_fixedSpaces, ' ');
  return plain.contains('\u2212') ? plain.replaceAll(_trueMinus, '-') : plain;
}
