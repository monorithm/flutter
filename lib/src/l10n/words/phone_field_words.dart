import '../country_names.dart';
import 'common_words.dart';

/// The words of the phone field. Its list has the words of the combobox.
mixin PhoneFieldWords on CommonWords {
  /// The name of the button of the country, with the name of the country and its code.
  /// English: `Country of the phone number: $name, $code. Change the country.`
  String phoneFieldCountry(String name, String code) =>
      'Country of the phone number: $name, $code. Change the country.';

  /// The name of the list of the countries.
  /// English: `Countries`.
  String get phoneFieldCountries => 'Countries';

  /// The name of the search field of the list.
  /// English: `Search for a country or a code`.
  String get phoneFieldSearch => 'Search for a country or a code';

  /// The number of the results.
  /// English: `No countries`, `$count country`, or `$count countries`.
  String phoneFieldCount(String count, int amount) => switch (amount) {
    0 => 'No countries',
    1 => '$count country',
    _ => '$count countries',
  };

  /// The text when no country matches.
  /// English: `No country matches. Search by the name or by the code, for example 49.`
  String get phoneFieldEmpty => 'No country matches. Search by the name or by the code, for example 49.';

  /// The help text, when the field has no help of its own.
  /// English: `Example for $country: $example. You can type spaces, hyphens, and brackets.`
  String phoneFieldExample(String country, String example) =>
      'Example for $country: $example. You can type spaces, hyphens, and brackets.';

  /// The error of a number with a wrong number of digits. [count] can have more than one number, for example "7, 9, or 10".
  /// [amount] is the last one, for the plural.
  /// English: `Enter $count digit after $code. For example, $example.` or `Enter $count digits after $code. For
  /// example, $example.`
  String phoneFieldIncomplete(String count, int amount, {required String code, required String example}) => amount == 1
      ? 'Enter $count digit after $code. For example, $example.'
      : 'Enter $count digits after $code. For example, $example.';

  /// The error of a number of a country that is not in the list.
  /// English: `This field does not accept a number of this country. Select a country in the list.`
  String get phoneFieldOtherCountry =>
      'This field does not accept a number of this country. Select a country in the list.';

  /// The name of a country or an area. [region] is its code, for example "DE". The address field also uses it.
  String phoneFieldCountryName(String region) => countryNames[region] ?? region;

  /// Other names that the search also finds, for example "UK" and "Turkey". They do not show.
  List<String> phoneFieldCountryOtherNames(String region) {
    final name = phoneFieldCountryName(region);
    final written = name.replaceAll('&', 'and').replaceAll('St.', 'Saint').replaceAll('.', '');
    return [if (written != name) written, ?countryShortNames[region], ...?countryUsualNames[region]];
  }
}
