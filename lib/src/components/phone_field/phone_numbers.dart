import 'dart:math' as math;
import 'dart:ui' show Locale, PlatformDispatcher;

// The parser of the package guesses a country code with no plus sign. The field must not guess, thus it uses only the data
// and the groups.
import 'package:phone_numbers_parser/metadata.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart' show IsoCode, PhoneNumberFormat, PhoneNumberFormatter;

import '../../l10n/digits.dart';

/// The maximum number of digits in E.164, with the country code.
const int _maxDigits = 15;

/// The minimum number of digits after the country code.
const int _minDigits = 2;

/// The country codes of no country, for example for a satellite phone, with the possible numbers of digits after them.
const Map<String, List<int>> _worldCodes = {
  '800': [8],
  '808': [8],
  '870': [9, 12],
  '878': [10, 12],
  '881': [9, 10],
  '882': [7, 8, 9, 10, 11, 12],
  '883': [8, 9, 10, 11, 12],
  '888': [11],
  '979': [9],
};

final Map<String, IsoCode> _isoCodes = {for (final iso in metadataByIsoCode.keys) iso.name: iso};

/// The region codes of all countries and areas with a country code.
Iterable<String> get allPhoneCountries => _isoCodes.keys;

/// True for a region that has a country code.
bool isPhoneCountry(String? region) => _isoCodes.containsKey(region);

/// The country code of [region], for example "49" for "DE".
String callingCodeOf(String region) => metadataByIsoCode[_isoCodes[region]]?.countryCode ?? '';

/// The main region of a country code: "US" for "1".
String? mainCountryOf(String code) => countryCodeToIsoCode[code]?.first.name;

/// A number whose number of digits is correct for its country.
typedef PhoneDigits = ({
  /// The country code.
  String code,

  /// The number after the country code.
  String national,
});

/// A text that starts with a country code.
typedef PhoneStart = ({
  /// The country code.
  String code,

  /// The region that the digits after the code give. Null: they do not tell the region.
  String? region,

  /// The text after the code. A complete number has the groups of its country.
  String national,
});

/// The text with the digits 0 to 9, and with no sign that does not show. A copy from a list of contacts or from a
/// right-to-left page can have signs for the direction.
String latinPhone(String text) =>
    toLatinDigits(text).replaceAll(_hidden, '').replaceAll('\uff0b', '+').replaceFirst(_scheme, '').trim();

final RegExp _hidden = RegExp(r'\p{Cf}', unicode: true);
final RegExp _scheme = RegExp('^tel:', caseSensitive: false);
final RegExp _other = RegExp('[^0-9]');

/// The signs of a phone number: spaces, hyphens, brackets, periods, and slashes.
final RegExp _phoneText = RegExp(
  r'^[\s(\uff08\[]*\+?[\d\s().\-/\[\]~\u2010-\u2015\u2212\uff08\uff09\uff0d\u30fc\u3000]*$',
);

/// The digits after the sign for a different country: the plus sign, or the prefix of [region] for it, for example 00. Null:
/// the text has no such sign.
String? _afterPlus(String latin, String? region) {
  final digits = latin.replaceAll(_other, '');
  if (RegExp(r'^[\s(\[]*\+').hasMatch(latin)) return digits;
  final prefix = metadataByIsoCode[_isoCodes[region]]?.internationalPrefix;
  if (prefix == null) return null;
  final match = RegExp(prefix).matchAsPrefix(digits);
  // No country code starts with 0.
  if (match == null || digits.startsWith('0', match.end)) return null;
  final rest = digits.substring(match.end);
  return _codeOf(rest) == null ? null : rest;
}

/// The country code at the start of [digits].
String? _codeOf(String digits) {
  for (var length = 1; length <= math.min(3, digits.length); length++) {
    final code = digits.substring(0, length);
    if (countryCodeToIsoCode.containsKey(code) || _worldCodes.containsKey(code)) return code;
  }
  return null;
}

/// The number of [text], if the number of its digits is correct. Null: it is not a number, or it is not complete. A text with
/// no country code is a number of [region].
PhoneDigits? parsePhone(String text, [String? region]) {
  final latin = latinPhone(text);
  if (!_phoneText.hasMatch(latin)) return null;
  final international = _afterPlus(latin, region);
  if (international != null) {
    final code = _codeOf(international);
    if (code == null) return null;
    final digits = international.substring(code.length);
    if (_worldCodes[code] case final lengths?) {
      return lengths.contains(digits.length) ? (code: code, national: digits) : null;
    }
    // The main country has the lengths and the prefix of all the regions with the same code.
    return _numberOf(code, digits, countryCodeToIsoCode[code]!.first);
  }
  final iso = _isoCodes[region];
  if (iso == null || latin.contains('+')) return null;
  return _numberOf(callingCodeOf(region!), latin.replaceAll(_other, ''), iso);
}

PhoneDigits? _numberOf(String code, String digits, IsoCode iso) {
  final national = _withoutPrefix(digits, iso);
  final isPossible =
      national.length >= _minDigits &&
      national.length + code.length <= _maxDigits &&
      _lengthsOf(iso).contains(national.length);
  return isPossible ? (code: code, national: national) : null;
}

/// The possible numbers of digits after the country code.
Set<int> _lengthsOf(IsoCode iso) {
  final lengths = metadataLengthsByIsoCode[iso]!;
  // The list with the name "general" is empty in the data.
  return {
    ...lengths.fixedLine,
    ...lengths.mobile,
    ...lengths.tollFree,
    ...lengths.premiumRate,
    ...lengths.sharedCost,
    ...lengths.personalNumber,
    ...lengths.voip,
    ...lengths.uan,
    ...lengths.pager,
    ...lengths.voiceMail,
  };
}

/// The number with no national prefix, for example the 0 at the start.
String _withoutPrefix(String digits, IsoCode iso) {
  final patterns = metadataPatternsByIsoCode[iso]!;
  final prefix = patterns.nationalPrefixForParsing ?? metadataByIsoCode[iso]!.nationalPrefix;
  if (prefix == null || prefix.isEmpty) return digits;
  final match = RegExp(prefix).matchAsPrefix(digits);
  if (match == null || match.end == 0) return digits;
  final rule = patterns.nationalPrefixTransformRule;
  final group = match.groupCount > 0 ? match.group(match.groupCount) : null;
  final rest = digits.substring(match.end);
  final String result;
  if (rule == null || group == null) {
    // The group can be a part of the number, for example the area code.
    result = rest;
  } else {
    var start = rule;
    for (var index = match.groupCount; index > 0; index--) {
      start = start.replaceAll('\$$index', match.group(index) ?? '');
    }
    result = start + rest;
  }
  // The first digits can also be a part of a correct number.
  final general = RegExp('^(?:${patterns.general})\$');
  return general.hasMatch(digits) && !general.hasMatch(result) ? digits : result;
}

/// The region of [number], from its digits. Null: the digits do not tell the region.
///
/// Some regions have the same country code, and a number can have the form of more than one of them. [selected] then comes first,
/// after it the regions that [accepts] permits, and then the others. In each group, the main region of the code is the first one.
String? regionOf(PhoneDigits number, {String? selected, bool Function(String region)? accepts}) {
  final regions = [for (final iso in countryCodeToIsoCode[number.code] ?? const <IsoCode>[]) iso.name];
  if (regions.length < 2) return regions.firstOrNull;
  final possible = [
    ?selected,
    ...regions,
  ].where((region) => regions.contains(region) && _fits(number.national, region));
  return possible.where(accepts ?? (_) => true).firstOrNull ?? possible.firstOrNull;
}

/// True: the digits after the country code can be a number of [region].
bool _fits(String national, String region) {
  final iso = _isoCodes[region]!;
  if (_startsLike(national, iso)) return true;
  final patterns = metadataPatternsByIsoCode[iso]!;
  final types = [
    patterns.fixedLine,
    patterns.mobile,
    patterns.tollFree,
    patterns.premiumRate,
    patterns.sharedCost,
    patterns.personalNumber,
    patterns.voip,
    patterns.uan,
    patterns.pager,
    patterns.voiceMail,
  ];
  return types.any((type) => type.isNotEmpty && RegExp('^(?:$type)\$').hasMatch(national));
}

/// True: the first digits are the ones of [iso]. The data does not have such digits for each region.
bool _startsLike(String national, IsoCode iso) {
  final leading = metadataByIsoCode[iso]!.leadingDigits;
  return leading != null && RegExp(leading).matchAsPrefix(national) != null;
}

/// The value in E.164.
String e164Of(PhoneDigits number) => '+${number.code}${number.national}';

/// The number after the country code, in the groups of its country and with no national prefix: "30 123456".
String nationalGroups(PhoneDigits number) {
  // The main region of a code gives the groups of all its regions.
  final iso = _isoCodes[mainCountryOf(number.code)];
  if (iso == null) return number.national.replaceAllMapped(_three, (match) => '${match[0]} ');
  final text = PhoneNumberFormatter.format(number.national, iso, PhoneNumberFormat.international);
  // The international format has only spaces between the groups.
  return text.substring(number.code.length + 1).replaceAll(_separators, ' ').trim();
}

final RegExp _separators = RegExp(r'[-\s()./~]+');

/// Three digits with other ones after them.
final RegExp _three = RegExp(r'\d{3}(?=\d)');

/// The number with its country code: "+49 30 123456".
String internationalGroups(PhoneDigits number) => '+${number.code} ${nationalGroups(number)}';

/// The parts of a text that starts with a plus sign or with the prefix for a different country. Null: not such a text, or the
/// country code is not complete. [selected] and [accepts] are the ones of [regionOf].
PhoneStart? readInternational(String text, String selected, {bool Function(String region)? accepts}) {
  final latin = latinPhone(text);
  if (!_phoneText.hasMatch(latin)) return null;
  final digits = _afterPlus(latin, selected);
  final code = digits == null ? null : _codeOf(digits);
  if (code == null) return null;
  final rest = digits!.substring(code.length);
  final number = parsePhone(latin, selected);
  if (number != null) {
    final region = regionOf(number, selected: selected, accepts: accepts);
    return (code: code, region: region, national: nationalGroups(number));
  }
  // The first digits of the main region tell nothing: a number of a different region can have them too.
  final others = countryCodeToIsoCode[code]?.skip(1) ?? const <IsoCode>[];
  return (code: code, region: others.where((iso) => _startsLike(rest, iso)).firstOrNull?.name, national: rest);
}

/// A sample number of [region] in its groups: "23 123 4567".
String exampleNumber(String region) {
  final samples = metadataExamplesByIsoCode[_isoCodes[region]];
  if (samples == null) return '';
  final digits = samples.mobile.isNotEmpty ? samples.mobile : samples.fixedLine;
  return digits.isEmpty ? '' : nationalGroups((code: callingCodeOf(region), national: digits));
}

/// The numbers of digits after the country code that an error tells, the smallest first. Three numbers are the maximum: for more
/// of them, it is only the one of the sample number.
List<int> digitCounts(String region) {
  final iso = _isoCodes[region];
  if (iso == null) return const [];
  final most = _maxDigits - callingCodeOf(region).length;
  final counts = [
    for (final length in _lengthsOf(iso))
      if (length >= _minDigits && length <= most) length,
  ]..sort();
  return counts.length > 3 ? [exampleNumber(region).replaceAll(_other, '').length] : counts;
}

/// The region of [locale]. When it has no region, the first locale of the device that has one gives it.
String localeCountry(Locale? locale) {
  final regions = [locale?.countryCode, for (final device in PlatformDispatcher.instance.locales) device.countryCode];
  return regions.map((region) => region?.toUpperCase()).where(isPhoneCountry).firstOrNull ?? 'US';
}

/// The text of an E.164 number for a reader: the national format in the country [home], and the international format in the
/// other countries. The spaces do not break. A text that is not a phone number comes back with no change.
String formatPhone(String value, {required String home}) {
  final number = parsePhone(value);
  if (number == null) return value;
  // A number of a shared code can have the form of the home country too. It is then a national number for the reader.
  final text = regionOf(number, selected: home) != home
      ? internationalGroups(number)
      : PhoneNumberFormatter.format(number.national, _isoCodes[home]!, PhoneNumberFormat.national);
  return text.replaceAll(' ', '\u00a0');
}
