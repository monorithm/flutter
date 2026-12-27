import 'package:flutter/widgets.dart';

import 'address_format.dart';
import 'address_value.dart';

/// Why the device gives no location.
enum MonoAddressFieldLocationProblem {
  /// The user or the system does not permit it now. The app can ask again.
  refused,

  /// The user does not permit it for ever. Only the settings of the device can change this.
  blocked,

  /// The device has no location now, for example with no signal.
  notAvailable,
}

/// The problem of [MonoAddressFieldLocationSpec.locate]. A different error is [MonoAddressFieldLocationProblem.notAvailable].
class MonoAddressFieldLocationException implements Exception {
  /// Tells [problem].
  const MonoAddressFieldLocationException(this.problem);

  /// The problem.
  final MonoAddressFieldLocationProblem problem;

  @override
  String toString() => 'MonoAddressFieldLocationException: ${problem.name}';
}

/// The location that an address needs, when a person must find the place: an area or a pin.
@immutable
final class MonoAddressFieldLocationSpec {
  /// Describes the location.
  const MonoAddressFieldLocationSpec({
    required this.label,
    this.isRequired = false,
    this.areas,
    this.pin,
    this.pinHelp,
    this.mapBuilder,
    this.locate,
    this.onOpenSettings,
  }) : assert(
         areas != null || locate != null || mapBuilder != null,
         'A location has areas, a map, or the function locate.',
       );

  /// The name, for example "Location for the courier".
  final String label;

  /// True: the address is not complete with no location.
  final bool isRequired;

  /// The areas, for example the delivery zones of the region. It gets the texts of the address. With no areas, only a pin is
  /// possible. A saved area that is not in the list stays.
  final List<MonoAddressFieldOption> Function(MonoAddressFieldTexts values)? areas;

  /// True: a pin is possible. The default is true with no areas. With false, a region with no areas has no location.
  final bool? pin;

  /// Who sees the pin. It shows before the user selects the location button.
  final String? pinHelp;

  /// The map of the app with the pin. A press on the map can move the pin with `setPin`. After a different address of the app,
  /// `setPin` does nothing.
  final Widget Function(BuildContext context, MonoAddressFieldPin? pin, ValueChanged<MonoAddressFieldPin> setPin)?
  mapBuilder;

  /// Reads the location of the device. The field calls it only after a press on the location button, thus this function can ask the
  /// user for the permission. It throws a [MonoAddressFieldLocationException] when there is no location.
  ///
  /// The package has no function for the location of its own: the app connects its library. Null: the field has no location button.
  final Future<MonoAddressFieldPin> Function()? locate;

  /// Opens the settings of the device after [MonoAddressFieldLocationProblem.blocked]. Null: only the text shows.
  final VoidCallback? onOpenSettings;
}
