import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../theme/theme_defaults.dart';

/// The place that opened a surface: its theme, its motion, its direction, its language, and its inherited themes.
///
/// A route is not below the widget that opened it. Thus the route keeps this link, and [FollowOpener] gives the values to
/// its content. A change of the theme while the surface is open goes to the surface.
final class OpenerLink {
  OpenerLink._(this._values, this._live, this._themes);

  /// Reads the place of [opener]. [to] is the context of the navigator or the overlay that shows the surface.
  factory OpenerLink.of(BuildContext opener, {required BuildContext to}) {
    final scope = opener.getInheritedWidgetOfExactType<ThemeScope>();
    final values = ThemeValues.of(opener);
    return OpenerLink._(
      ThemeValues(
        tokens: values.tokens,
        reducedMotion: values.reducedMotion,
        textDirection: Directionality.maybeOf(opener) ?? values.textDirection,
        locale: Localizations.maybeLocaleOf(opener) ?? values.locale,
      ),
      scope?.live,
      InheritedTheme.capture(from: opener, to: to),
    );
  }

  final ThemeValues _values;
  final ValueListenable<ThemeValues>? _live;
  final CapturedThemes _themes;

  /// The values now. The direction and the language of the opener win when they are different from those of its theme.
  ThemeValues _now(ThemeValues start) {
    final live = _live?.value;
    if (live == null) return _values;
    return ThemeValues(
      tokens: live.tokens,
      reducedMotion: live.reducedMotion,
      textDirection: _values.textDirection == start.textDirection ? live.textDirection : _values.textDirection,
      locale: _values.locale == start.locale ? live.locale : _values.locale,
    );
  }
}

/// Gives the values of the place that opened a surface to the content of the surface.
class FollowOpener extends StatefulWidget {
  /// Applies [link] to [child].
  const FollowOpener({super.key, required this.link, required this.child});

  /// The place that opened the surface.
  final OpenerLink link;

  /// The content of the surface.
  final Widget child;

  @override
  State<FollowOpener> createState() => _FollowOpenerState();
}

class _FollowOpenerState extends State<FollowOpener> {
  late final ThemeValues _start = widget.link._live?.value ?? widget.link._values;

  @override
  void initState() {
    super.initState();
    _start;
    widget.link._live?.addListener(_changed);
  }

  @override
  void dispose() {
    widget.link._live?.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final values = widget.link._now(_start);
    Widget child = ThemeScope(
      values: values,
      live: widget.link._live,
      // The text around the opener can have one line or a different size.
      child: ThemeDefaults(child: widget.child),
    );
    if (values.locale case final locale? when locale != Localizations.maybeLocaleOf(context)) {
      child = Localizations.override(context: context, locale: locale, child: child);
    }
    if (values.textDirection case final direction?) child = Directionality(textDirection: direction, child: child);
    return widget.link._themes.wrap(child);
  }
}
