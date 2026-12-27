import 'package:flutter/foundation.dart';

/// Tells if a surface of the package is open or closes at this time, for example a dialog, a sheet, a menu, or a popover.
///
/// While a surface is open, a change of the page shows immediately below it (clause app-shell/page-motion-cover). A tooltip
/// and a toast are not in this list.
final class OpenSurfaces extends ChangeNotifier {
  OpenSurfaces._();

  /// The one instance.
  static final OpenSurfaces instance = OpenSurfaces._();

  final Set<Object> _owners = {};

  /// True from the start of the entrance of a surface to the end of its exit.
  static bool get any => instance._owners.isNotEmpty;

  /// Adds the surface of [owner], at the start of its entrance.
  void add(Object owner) {
    if (_owners.add(owner)) notifyListeners();
  }

  /// Removes the surface of [owner], at the end of its exit or in its dispose.
  void remove(Object owner) {
    if (_owners.remove(owner)) notifyListeners();
  }
}
