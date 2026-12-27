import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import '../../l10n/scripts.dart';
import '../../l10n/text_script.dart';
import '../phone_field/phone_numbers.dart';

/// The part of the width of the form that a field of an address has. In a narrow form, each field has its own row.
enum MonoAddressFieldWidth {
  /// The full width.
  full(1),

  /// Two thirds.
  twoThirds(2 / 3),

  /// One half.
  half(1 / 2),

  /// One third.
  third(1 / 3);

  const MonoAddressFieldWidth(this.share);

  /// The part of the width, 1 for the full width.
  final double share;
}

/// One option of a part with a list, for example a state, or one area of a location.
@immutable
final class MonoAddressFieldOption {
  /// Makes an option.
  const MonoAddressFieldOption({required this.value, required this.label});

  /// The value in the address.
  final String value;

  /// The name for the user.
  final String label;
}

/// The texts of an address: one text for each part.
typedef MonoAddressFieldTexts = Map<String, String>;

/// One part of the format of a country: one field of the address.
@immutable
final class MonoAddressFieldPart {
  /// Describes a field.
  const MonoAddressFieldPart({
    required this.part,
    required this.label,
    this.optional = false,
    this.width = MonoAddressFieldWidth.full,
    this.options,
    this.suggestions,
    this.clears = const [],
    this.missing,
    this.validator,
    this.fill,
    this.help,
    this.placeholder,
    this.isMultiline,
    this.autofillHints,
    this.keyboardType,
    this.textCapitalization,
  });

  /// The key of the text in the address.
  ///
  /// These keys have an autofill and a keyboard: name, phone, address, line1, line2, line3, city, region, postalCode, and
  /// instructions. Each other key is permitted, but not `country` and `location`: these are the names of the field itself.
  final String part;

  /// The label of the country, for example "ZIP code".
  final String label;

  /// True: the address is complete with no value of this part.
  final bool optional;

  /// The part of the width.
  final MonoAddressFieldWidth width;

  /// The options of a list, for example the states. It gets the texts of the address. Null: the part is a text.
  final List<MonoAddressFieldOption> Function(MonoAddressFieldTexts values)? options;

  /// Texts that fill the part, for example the cities of the region. The part accepts each other text.
  final List<String> Function(MonoAddressFieldTexts values)? suggestions;

  /// The parts that lose their text when this part changes: the region removes the city. A part that goes away also removes the
  /// parts of its own list.
  final List<String> clears;

  /// The error of an empty part, for example "Type the city or the town."
  final String? missing;

  /// The error of a text that is not correct, or null. The text has no space at its start and at its end.
  final String? Function(String value, MonoAddressFieldTexts values)? validator;

  /// Finds the texts of other parts from a correct text, for example the city of a postal code. A part that is not in the answer
  /// keeps its text, and an empty text removes the text of its part. Null, or an error: the user types the texts.
  final Future<MonoAddressFieldTexts?> Function(String value)? fill;

  /// The help text.
  final String? help;

  /// The text of the empty field.
  final String? placeholder;

  /// True for a text with more than one line. The default is true for the part `address`.
  final bool? isMultiline;

  /// The data for the autofill of the system. The usual parts have a default.
  final Iterable<String>? autofillHints;

  /// The keyboard. The usual parts have a default. For a postal code with only digits, use [TextInputType.number].
  final TextInputType? keyboardType;

  /// The capital letters of the keyboard. The usual parts have a default.
  final TextCapitalization? textCapitalization;
}

/// One line of an address, with its language and its direction.
@immutable
final class MonoAddressFieldLine {
  /// Makes a line.
  const MonoAddressFieldLine(this.text, {this.locale, required this.textDirection});

  /// The text.
  final String text;

  /// The language of the text. Null: the language of the page, for example for the name of the country.
  final Locale? locale;

  /// The direction of the text.
  final TextDirection textDirection;

  @override
  bool operator ==(Object other) =>
      other is MonoAddressFieldLine &&
      other.text == text &&
      other.locale == locale &&
      other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(text, locale, textDirection);

  // The text is not in it: an address does not go into a log.
  @override
  String toString() =>
      'MonoAddressFieldLine(${text.length} characters, ${locale?.toLanguageTag()}, ${textDirection.name})';
}

/// The format of the addresses of a country. The package has no countries and no address data: the app gives them.
///
/// ```dart
/// MonoAddressFieldFormat(
///   country: 'DE',
///   parts: [
///     const MonoAddressFieldPart(part: 'name', label: 'Full name'),
///     const MonoAddressFieldPart(part: 'line1', label: 'Street and house number'),
///     MonoAddressFieldPart(
///       part: 'postalCode',
///       label: 'Postal code',
///       width: MonoAddressFieldWidth.third,
///       keyboardType: TextInputType.number,
///       validator: (value, _) => value.length == 5 ? null : 'Type 5 digits, for example 10115.',
///     ),
///     const MonoAddressFieldPart(part: 'city', label: 'City', width: MonoAddressFieldWidth.twoThirds),
///   ],
///   lines: const ['{name}', '{line1}', '{postalCode} {city}'],
/// )
/// ```
@immutable
final class MonoAddressFieldFormat {
  /// Describes the addresses of [country].
  const MonoAddressFieldFormat({
    required this.country,
    this.name,
    this.locale,
    this.note,
    required this.parts,
    required this.lines,
  });

  /// The region code, for example "DE".
  final String country;

  /// The name of the country. The default comes from the language of the app.
  final String? name;

  /// The language that people write the address in, if it is not the language of the page, for example Japanese.
  ///
  /// Each text with a letter of its script then has this language and its direction, in its field and in [linesOf]. The other texts
  /// keep the language of the page, for example a postal code.
  final Locale? locale;

  /// One line of help below the country.
  final String? note;

  /// The parts in the sequence of the country.
  final List<MonoAddressFieldPart> parts;

  /// The lines of the address, with the parts in braces: `['{name}', '{line1}', '{postalCode} {city}']`.
  final List<String> lines;

  /// The part with the key [part], or null.
  MonoAddressFieldPart? partOf(String part) => parts.where((one) => one.part == part).firstOrNull;

  /// The lines of the address [values] in the format of the country, for the language and the region of [context].
  ///
  /// An empty part leaves no empty line, no sign, and no brackets. The name of the country is the last line for a reader in a
  /// different country. Give the language and the direction of each line to its text:
  ///
  /// ```dart
  /// for (final line in format.linesOf(context, address.values))
  ///   Text(line.text, locale: line.locale, textDirection: line.textDirection)
  /// ```
  List<MonoAddressFieldLine> linesOf(BuildContext context, MonoAddressFieldTexts values, {Locale? locale}) =>
      addressLines(
        this,
        values,
        home: localeCountry(locale ?? Localizations.maybeLocaleOf(context)),
        countryName: name ?? MonoLocalizations.of(context).phoneFieldCountryName(country),
      );
}

/// The autofill and the keyboard of a usual part.
typedef UsualPart = ({Iterable<String> hints, TextInputType? keyboard, TextCapitalization capitals});

const UsualPart _otherPart = (hints: [], keyboard: null, capitals: TextCapitalization.sentences);

const Map<String, UsualPart> _usualParts = {
  'name': (hints: [AutofillHints.name], keyboard: TextInputType.name, capitals: TextCapitalization.words),
  'address': (hints: [AutofillHints.fullStreetAddress], keyboard: null, capitals: TextCapitalization.sentences),
  'line1': (
    hints: [AutofillHints.streetAddressLine1],
    keyboard: TextInputType.streetAddress,
    capitals: TextCapitalization.words,
  ),
  'line2': (
    hints: [AutofillHints.streetAddressLine2],
    keyboard: TextInputType.streetAddress,
    capitals: TextCapitalization.words,
  ),
  'line3': (
    hints: [AutofillHints.streetAddressLine3],
    keyboard: TextInputType.streetAddress,
    capitals: TextCapitalization.words,
  ),
  'city': (hints: [AutofillHints.addressCity], keyboard: null, capitals: TextCapitalization.words),
  'region': (hints: [AutofillHints.addressState], keyboard: null, capitals: TextCapitalization.words),
  'postalCode': (hints: [AutofillHints.postalCode], keyboard: null, capitals: TextCapitalization.characters),
  phonePart: (hints: [AutofillHints.telephoneNumber], keyboard: null, capitals: TextCapitalization.none),
};

/// The autofill and the keyboard of the part with the key [part].
UsualPart usualPartOf(String part) => _usualParts[part] ?? _otherPart;

/// The key of the part with the phone number.
const String phonePart = 'phone';

/// The key of the part that sets the areas and the suggestions.
const String regionPart = 'region';

/// The name of the country in the address. It is not a part of a format.
const String countryPart = 'country';

/// The name of the location in the address. It is not a part of a format.
const String locationPart = 'location';

/// True for a part that stays when the country changes.
bool isPersonal(String part) => const {'name', phonePart, 'instructions'}.contains(part);

/// A part in braces, or round or square brackets that have a part.
final RegExp _part = RegExp(
  r'[(\uff08\[][^()\uff08\uff09\[\]{}]*\{[^()\uff08\uff09\[\]]*[)\uff09\]]|\{[^{}]*\}',
  unicode: true,
);

/// Signs that only divide two parts, at the start of a text. A different sign belongs to its part, for example the postal mark of
/// Japan.
final RegExp _divider = RegExp(
  r'^[\s,;/|\u00b7\u060c\u061b\u2010-\u2015\u2022\u3001\u30fb\uff0c\uff0f\uff1b\uff5c\-]+',
  unicode: true,
);

/// The lines of an address, for a reader in the country [home].
List<MonoAddressFieldLine> addressLines(
  MonoAddressFieldFormat format,
  MonoAddressFieldTexts values, {
  required String home,
  required String countryName,
}) {
  String fill(String line) {
    var text = '';
    var end = 0;
    for (final match in _part.allMatches(line)) {
      final signs = line.substring(end, match.start);
      final piece = match[0]!;
      end = match.end;
      final content = piece.substring(1, piece.length - 1);
      final isPart = piece.startsWith('{');
      final inner = isPart ? (values[content] ?? '').trim() : fill(content);
      // An empty part takes the signs before it. At the start of the line, it takes the signs after it.
      if (inner.isEmpty) continue;
      text += text.isEmpty ? signs.replaceFirst(_divider, '') : signs;
      if (isPart) {
        text += content == phonePart ? formatPhone(inner, home: home) : inner;
      } else {
        text += '${piece[0]}$inner${piece[piece.length - 1]}';
      }
    }
    return text.isEmpty ? '' : text + line.substring(end);
  }

  final lines = [
    for (final line in format.lines)
      if (fill(line) case final text when text.isNotEmpty) (text, localeOfText(format.locale, text)),
    if (format.country != home) (countryName, null),
  ];
  return [
    for (final (text, locale) in lines)
      MonoAddressFieldLine(
        text,
        locale: locale,
        textDirection: locale == null ? directionOf(text) : localeDirection(locale),
      ),
  ];
}
