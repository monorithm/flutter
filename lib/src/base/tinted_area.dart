import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// Tells the content of an area that it has a tint below it, for example a selected row.
class TintedArea extends StatelessWidget {
  /// Sets the tint of the area of [child].
  const TintedArea({super.key, this.tinted = true, required this.child});

  /// True while the area has a tint. A row changes it, and does not take the widget out of the tree.
  final bool tinted;

  /// The content.
  final Widget child;

  /// True when the nearest area has a tint.
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Tint>()?.tinted ?? false;

  /// The transparent [fill] of a badge. On an area with a tint, the surface color is below it, thus the contrast of the label
  /// stays.
  static Color fillOf(BuildContext context, Color fill) {
    final ground = context.dependOnInheritedWidgetOfExactType<_Ground>()?.opacity ?? 0;
    return ground == 0 ? fill : Color.alphaBlend(fill, context.mono.color.surface.withValues(alpha: ground));
  }

  @override
  Widget build(BuildContext context) => _Tint(
    tinted: tinted,
    // The ground of a badge comes at once. It goes away at the end of the time in which the fill of a row goes away, or the
    // fill shows through the badge for some frames.
    child: Smooth<double>(
      value: tinted ? 1 : 0,
      lerp: lerpDouble,
      builder: (context, tint, child) => _Ground(opacity: tinted ? 1 : math.min(1, tint * 4), child: child!),
      child: child,
    ),
  );
}

class _Tint extends InheritedWidget {
  const _Tint({required this.tinted, required super.child});

  final bool tinted;

  @override
  bool updateShouldNotify(_Tint oldWidget) => tinted != oldWidget.tinted;
}

class _Ground extends InheritedWidget {
  const _Ground({required this.opacity, required super.child});

  final double opacity;

  @override
  bool updateShouldNotify(_Ground oldWidget) => opacity != oldWidget.opacity;
}
