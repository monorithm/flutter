import 'package:flutter/widgets.dart';

/// Tells the content of an area that it has a tint below it, for example a selected row.
///
/// The soft fill of a badge is transparent. On an area with a tint, the badge puts the surface color below its fill, thus the
/// contrast of its label stays.
class TintedArea extends InheritedWidget {
  /// Sets the tint of the area of [child].
  const TintedArea({super.key, this.tinted = true, required super.child});

  /// True while the area has a tint. A row changes it, and does not take the widget out of the tree.
  final bool tinted;

  /// True when the nearest area has a tint.
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TintedArea>()?.tinted ?? false;

  @override
  bool updateShouldNotify(TintedArea oldWidget) => tinted != oldWidget.tinted;
}
