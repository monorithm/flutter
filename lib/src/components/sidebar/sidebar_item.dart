import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';

/// One destination of a sidebar: the icon, the label, and a count or a dot at the end side.
class SidebarItem extends StatelessWidget {
  /// Makes the item.
  const SidebarItem({
    super.key,
    required this.destination,
    required this.current,
    required this.maxCount,
    required this.onPressed,
  });

  /// The destination.
  final MonoDestination destination;

  /// True for the current destination.
  final bool current;

  /// The largest number that shows.
  final int maxCount;

  /// The action.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DestinationControl(
    source: 'sidebar',
    destination: destination,
    current: current,
    scrolls: true,
    onPressed: onPressed,
    builder: _look,
  );

  Widget _look(BuildContext context, PressState state) {
    final mono = context.mono;
    final geometry = SidebarGeometry(mono);
    final items = destination.count ?? 0;
    final fill = current
        ? mono.color.selected
        : state.pressed
        ? mono.color.pressed
        : state.hovered
        ? mono.color.hover
        : mono.color.hover.withValues(alpha: 0);
    final style = textStyleOf(
      context,
      MonoTextSize.body,
      weight: current ? mono.fontWeight.strong : mono.fontWeight.regular,
    );
    // A script such as Arabic has higher lines, and the row of one line has the same height. The space above and below
    // a larger text does not change, thus this line has the usual text size.
    final line = lineHeightOf(context, style, textScaler: TextScaler.noScaling);
    return FocusRing(
      show: state.ring,
      radius: mono.radius.md,
      child: SmoothBox(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(mono.radius.md)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: mono.size.navItem),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: geometry.destinationPadding,
              // The same space above and below a label with one line and with two lines.
              vertical: math.max(0, (mono.size.navItem - line) / 2),
            ),
            // The fill of the current destination and the focus ring stay strong.
            child: SmoothOpacity(
              opacity: state.enabled ? 1 : mono.opacity.disabled,
              child: Smooth<Color>(
                value: current || state.hovered || state.pressed ? mono.color.fg : mono.color.fg2,
                lerp: Color.lerp,
                builder: (context, color, _) => Row(
                  spacing: geometry.iconGap,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(color: color),
                      child: SizedBox.square(
                        dimension: mono.size.icon,
                        child: IconSize(size: mono.size.icon, child: destination.icon),
                      ),
                    ),
                    Expanded(
                      child: DirectedText(destination.label, style: style.copyWith(color: color)),
                    ),
                    if (items > 0)
                      MonoBadgeCount(items, max: maxCount, variant: MonoBadgeCountVariant.accent, decorative: true)
                    else if (destination.hasDot)
                      DecoratedBox(
                        decoration: BoxDecoration(color: mono.color.accent, shape: BoxShape.circle),
                        child: SizedBox.square(dimension: geometry.dotSize),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
