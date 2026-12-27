import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../tokens/tokens.g.dart';
import 'platform_density.dart';
import 'theme_defaults.dart';

/// Gives the tokens of the design to the widgets below it.
///
/// A null value keeps the value of the [MonoTheme] above. With no [MonoTheme] above, the settings of the platform apply:
/// the brightness, the density (touch on Android and iOS, and pointer on a computer), the option for more contrast, and the
/// option for reduced motion.
///
/// The colors, the sizes, and the other tokens come only from the design. An app cannot set them, thus each combination has
/// sufficient contrast.
class MonoTheme extends StatefulWidget {
  /// Applies the values to [child].
  const MonoTheme({
    super.key,
    this.brightness,
    this.density,
    this.moreContrast,
    this.reducedMotion,
    required this.child,
  });

  /// The dark theme or the light theme.
  final Brightness? brightness;

  /// Touch for a phone and a tablet, pointer for a computer.
  final MonoDensity? density;

  /// True gives text and lines with more contrast. macOS and Windows do not tell this option, thus an app can set it.
  final bool? moreContrast;

  /// True removes all movement. Fades and changes of color stay. macOS and Windows do not tell this option, thus an app
  /// can set it.
  final bool? reducedMotion;

  /// The widgets that get the tokens.
  final Widget child;

  /// The tokens of [context].
  static MonoTokens of(BuildContext context) => ThemeValues.of(context).tokens;

  /// True when nothing must move. Fades and changes of color stay.
  static bool reducedMotionOf(BuildContext context) => ThemeValues.of(context).reducedMotion;

  @override
  State<MonoTheme> createState() => _MonoThemeState();
}

class _MonoThemeState extends State<MonoTheme> {
  /// It has no `dispose`: a surface can stay open after the end of this theme, and a new surface that opens from it also listens.
  late final ValueNotifier<ThemeValues> _live;
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    final above = ThemeValues.of(context);
    final values = ThemeValues(
      tokens: MonoTokens(
        brightness: widget.brightness ?? above.tokens.brightness,
        density: widget.density ?? above.tokens.density,
        moreContrast: widget.moreContrast ?? above.tokens.moreContrast,
      ),
      reducedMotion: widget.reducedMotion ?? above.reducedMotion,
      textDirection: Directionality.maybeOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    if (!_started) {
      _started = true;
      _live = ValueNotifier(values);
    } else if (_live.value != values) {
      // A surface that listens is in a different part of the tree. It must not rebuild during this build.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _live.value = values;
      });
    }
    return ThemeScope(
      values: values,
      live: _live,
      // A part with a different theme does not keep the color of the text around it.
      child: ThemeDefaults(applies: values.tokens != above.tokens, child: widget.child),
    );
  }
}

/// What a widget reads from its place in the tree: the tokens, the motion, the direction, and the language.
@immutable
final class ThemeValues {
  /// Makes the values.
  const ThemeValues({required this.tokens, required this.reducedMotion, this.textDirection, this.locale});

  /// The tokens for the theme, the density, and the contrast.
  final MonoTokens tokens;

  /// True when nothing must move.
  final bool reducedMotion;

  /// The direction of the layout at the place of the [MonoTheme].
  final TextDirection? textDirection;

  /// The language at the place of the [MonoTheme].
  final Locale? locale;

  /// The values of the nearest [MonoTheme], or the settings of the platform.
  static ThemeValues of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    if (scope != null) return scope.values;
    return ThemeValues(
      tokens: MonoTokens(
        brightness: MediaQuery.maybePlatformBrightnessOf(context) ?? const MonoTokens().brightness,
        density: platformDensity(defaultTargetPlatform),
        moreContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
      ),
      reducedMotion:
          (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || (MediaQuery.maybeReduceMotionOf(context) ?? false),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThemeValues &&
      other.tokens == tokens &&
      other.reducedMotion == reducedMotion &&
      other.textDirection == textDirection &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(tokens, reducedMotion, textDirection, locale);
}

/// The inherited values. It is an [InheritedTheme]: the handles and the menu of a text are in the root overlay, and the
/// widgets layer takes only an [InheritedTheme] to that place.
class ThemeScope extends InheritedTheme {
  /// Gives [values] to [child].
  const ThemeScope({super.key, required this.values, this.live, required super.child});

  /// The values for the widgets below.
  final ThemeValues values;

  /// The same values for a surface that is not below this widget, for example a route.
  final ValueListenable<ThemeValues>? live;

  @override
  Widget wrap(BuildContext context, Widget child) => ThemeScope(values: values, live: live, child: child);

  @override
  bool updateShouldNotify(ThemeScope oldWidget) => values != oldWidget.values || live != oldWidget.live;
}

/// The tokens of the design for a [BuildContext].
extension MonoContext on BuildContext {
  /// The tokens for this context, for example `context.mono.color.accent`. The same as [MonoTheme.of].
  MonoTokens get mono => MonoTheme.of(this);
}
