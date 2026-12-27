import 'package:flutter/foundation.dart';

import 'address_format.dart';

/// The location of an address: a [MonoAddressFieldArea] or a [MonoAddressFieldPin].
@immutable
sealed class MonoAddressFieldLocation {
  const MonoAddressFieldLocation();

  /// The location in the data of a form: the area, or the latitude and the longitude.
  Map<String, Object> toMap();
}

/// An area is approximate, for example a delivery zone. It needs no permission.
final class MonoAddressFieldArea extends MonoAddressFieldLocation {
  /// Makes the location from the value of an option.
  const MonoAddressFieldArea(this.area);

  /// The value of the area.
  final String area;

  @override
  Map<String, Object> toMap() => {'area': area};

  @override
  bool operator ==(Object other) => other is MonoAddressFieldArea && other.area == area;

  @override
  int get hashCode => area.hashCode;
}

/// A pin is precise: a position of the device or of the map.
final class MonoAddressFieldPin extends MonoAddressFieldLocation {
  /// Makes the location from a position in degrees.
  const MonoAddressFieldPin({required this.latitude, required this.longitude, this.accuracy});

  /// The latitude in degrees.
  final double latitude;

  /// The longitude in degrees.
  final double longitude;

  /// The accuracy in meters. Null: it is not known, for example for a pin of the map.
  final double? accuracy;

  @override
  Map<String, Object> toMap() => {'latitude': latitude, 'longitude': longitude};

  @override
  bool operator ==(Object other) =>
      other is MonoAddressFieldPin &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracy == accuracy;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracy);
}

/// The value of an address: the country, the texts of its parts, and the location.
///
/// Two values are equal when they have the same content. An empty text is the same as no text. The text of a value for a log has no
/// data of the address.
@immutable
final class MonoAddressFieldValue {
  /// Makes a value.
  const MonoAddressFieldValue({this.country = '', this.values = const {}, this.location});

  /// The region code, for example "DE". An empty text is the region of the language of the app, or the first format.
  final String country;

  /// The texts by the key of their part. The phone number is in the format E.164.
  final MonoAddressFieldTexts values;

  /// The location. Null: the address has none.
  final MonoAddressFieldLocation? location;

  /// The text of the part [part]. It is empty for a part with no text.
  String textOf(String part) => values[part] ?? '';

  Map<String, String> get _texts => {
    for (final MapEntry(:key, :value) in values.entries)
      if (value.isNotEmpty) key: value,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonoAddressFieldValue &&
          other.country == country &&
          other.location == location &&
          mapEquals(other._texts, _texts);

  @override
  int get hashCode => Object.hash(
    country,
    location,
    Object.hashAllUnordered(_texts.entries.map((entry) => Object.hash(entry.key, entry.value))),
  );
}
