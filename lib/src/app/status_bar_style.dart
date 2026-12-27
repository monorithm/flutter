import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The signs of the status bar of a phone above a page in [theme]: light signs in the dark theme, and dark signs in the light
/// theme.
SystemUiOverlayStyle statusBarStyle(Brightness theme) => SystemUiOverlayStyle(
  statusBarColor: const Color(0x00000000), // ignore-rule: no color, thus the page shows below the status bar
  statusBarBrightness: theme,
  statusBarIconBrightness: theme == Brightness.dark ? Brightness.light : Brightness.dark,
);

/// Gives the pages of an app the signs of the status bar for [theme]. A page or an app bar below it can give different ones.
class PageStatusBar extends AnnotatedRegion<SystemUiOverlayStyle> {
  /// Applies the signs to [child].
  PageStatusBar({super.key, required this.theme, required super.child}) : super(value: statusBarStyle(theme));

  /// The theme of the pages.
  final Brightness theme;
}
