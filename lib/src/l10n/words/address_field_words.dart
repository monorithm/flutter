import 'common_words.dart';

/// The words of the address field.
mixin AddressFieldWords on CommonWords {
  /// The label of the country.
  /// English: `Country or region`.
  String get addressFieldCountry => 'Country or region';

  /// The error of an empty text that is necessary.
  /// English: `Type a value.`
  String get addressFieldMissingText => 'Type a value.';

  /// The error of an empty choice that is necessary.
  /// English: `Select an option.`
  String get addressFieldMissingOption => 'Select an option.';

  /// The title of the summary: the number of the fields to correct.
  /// English: `Correct $count field to continue.` or `Correct $count fields to continue.`
  String addressFieldSummary(String count, int amount) =>
      amount == 1 ? 'Correct $count field to continue.' : 'Correct $count fields to continue.';

  /// The type of location that is an area.
  /// English: `Area`.
  String get addressFieldArea => 'Area';

  /// The type of location that is a pin on the map.
  /// English: `Map pin`.
  String get addressFieldPin => 'Map pin';

  /// The name of the list of the areas.
  /// English: `Areas`.
  String get addressFieldAreas => 'Areas';

  /// The help text of the areas.
  /// English: `An area is approximate. It does not use the location of the device.`
  String get addressFieldAreaHelp => 'An area is approximate. It does not use the location of the device.';

  /// The action that sets the pin at the location of the device.
  /// English: `Use the current location`.
  String get addressFieldLocate => 'Use the current location';

  /// The activity while the device finds its location.
  /// English: `Waiting for the location`.
  String get addressFieldLocating => 'Waiting for the location';

  /// The state with no pin.
  /// English: `No pin`.
  String get addressFieldNoPin => 'No pin';

  /// The state with a pin.
  /// English: `The pin is set.`
  String get addressFieldPinSet => 'The pin is set.';

  /// The state with a pin and its accuracy in meters.
  /// English: `The pin is set. Accuracy: $meters m.`
  String addressFieldPinSetWithAccuracy(String meters) => 'The pin is set. Accuracy: $meters m.';

  /// The user refused the location.
  /// English: `No permission for the location. Continue with the address, or try again.`
  String get addressFieldRefused => 'No permission for the location. Continue with the address, or try again.';

  /// The user refused the location for ever. Only the settings of the device can change this.
  /// English: `The location is blocked. Allow it in the settings of the device, or continue with the address.`
  String get addressFieldBlocked =>
      'The location is blocked. Allow it in the settings of the device, or continue with the address.';

  /// The action that opens the settings of the device.
  /// The same as [commonOpenSettings].
  String get addressFieldOpenSettings => commonOpenSettings;

  /// The device gave no location.
  /// English: `The location is not available. Continue with the address, or try again.`
  String get addressFieldNotAvailable => 'The location is not available. Continue with the address, or try again.';

  /// The error of a location that is necessary.
  /// English: `Select a location.`
  String get addressFieldMissingLocation => 'Select a location.';
}
