import '../country_names.dart';
import 'common_words.dart';

/// The words of the phone field. Its list has the words of the combobox.
mixin PhoneFieldWords on CommonWords {
  /// The name of the button of the country, with the name of the country and its code.
  String phoneFieldCountry(String name, String code) =>
      'Country of the phone number: $name, $code. Change the country.';

  /// The name of the list of the countries.
  String get phoneFieldCountries => 'Countries';

  /// The name of the search field of the list.
  String get phoneFieldSearch => 'Search for a country or a code';

  /// The number of the results.
  String phoneFieldCount(String count, int amount) => switch (amount) {
    0 => 'No countries',
    1 => '$count country',
    _ => '$count countries',
  };

  /// The text when no country matches.
  String get phoneFieldEmpty => 'No country matches. Search by the name or by the code, for example 49.';

  /// The help text, when the field has no help of its own.
  String phoneFieldExample(String country, String example) =>
      'Example for $country: $example. You can type spaces, hyphens, and brackets.';

  /// The error of a number with a wrong number of digits.
  String phoneFieldIncomplete(String count, int amount, {required String code, required String example}) => amount == 1
      ? 'Enter $count digit after $code. For example, $example.'
      : 'Enter $count digits after $code. For example, $example.';

  /// The same error for a country with numbers of different lengths.
  String phoneFieldIncompleteRange(String min, String max, {required String code, required String example}) =>
      'Enter $min to $max digits after $code. For example, $example.';

  /// The error of a number of a country that is not in the list.
  String get phoneFieldOtherCountry =>
      'This field does not accept a number of this country. Select a country in the list.';

  /// The name of a country or an area. [region] is its code, for example "DE". The address field also uses it.
  String phoneFieldCountryName(String region) => countryNames[region] ?? region;

  /// A shorter name that the search also finds, for example "UK". Null: there is no shorter name.
  String? phoneFieldCountryShortName(String region) => switch (region) {
    'US' => 'USA',
    'AE' => 'UAE',
    _ => countryShortNames[region],
  };
}
