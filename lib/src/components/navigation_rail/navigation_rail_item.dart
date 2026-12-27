import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/destination.dart';
import '../../base/destination_control.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';

/// One destination of a navigation rail: the icon in its mark, the label below it, and a count or a dot at the icon.
class NavigationRailItem extends StatelessWidget {
  /// Makes the item.
  const NavigationRailItem({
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
    source: 'navigation-rail',
    destination: destination,
    current: current,
    scrolls: true,
    onPressed: onPressed,
    builder: _look,
  );

  Widget _look(BuildContext context, PressState state) {
    final mono = context.mono;
    final geometry = NavigationRailGeometry(mono);
    final items = destination.count ?? 0;
    final isPrimary = destination.isPrimary;
    // A finger has no hover: the same colors show the press, also with reduced motion.
    final isActive = state.hovered || state.pressed;
    // The current destination and the one with more weight keep their fill.
    final fill = isPrimary
        ? mono.color.primary
        : current
        ? mono.color.selected
        : isActive
        ? mono.color.hover
        : mono.color.hover.withValues(alpha: 0);
    Widget label(FontWeight weight, Color color) => DirectedText(
      destination.label,
      align: TextAlign.center,
      style: textStyleOf(context, MonoTextSize.tabLabel, weight: weight, color: color),
    );
    return FocusRing(
      show: state.ring,
      radius: geometry.destinationRadius,
      child: PressScale(
        pressed: state.pressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: geometry.destinationWidth,
            maxWidth: geometry.destinationWidth,
            minHeight: mono.size.targetMin,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: geometry.destinationPadding),
            child: SmoothOpacity(
              opacity: state.enabled ? 1 : mono.opacity.disabled,
              child: Smooth<Color>(
                value: current || isActive ? mono.color.fgStrong : mono.color.fg2,
                lerp: Color.lerp,
                builder: (context, color, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: geometry.destinationGap,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        SmoothBox(
                          decoration: BoxDecoration(
                            color: fill,
                            borderRadius: BorderRadius.circular(geometry.markHeight / 2),
                          ),
                          child: SizedBox(width: geometry.markWidth, height: geometry.markHeight),
                        ),
                        DefaultTextStyle.merge(
                          style: TextStyle(color: isPrimary ? mono.color.primaryFg : color),
                          child: IconSize(size: mono.size.iconNav, child: destination.icon),
                        ),
                        if (items > 0 || destination.hasDot)
                          Positioned.fill(
                            child: CustomSingleChildLayout(
                              delegate: _BadgePlace(
                                top: geometry.countOffsetTop,
                                fromCenter: geometry.countOffsetStart,
                                // The ring of the count ends at the line of the rail.
                                over: (mono.size.rail - geometry.line - geometry.markWidth) / 2 - geometry.countRing,
                                direction: Directionality.of(context),
                              ),
                              child: _Ringed(
                                ring: geometry.countRing,
                                child: items > 0
                                    ? MonoBadgeCount(
                                        items,
                                        max: maxCount,
                                        variant: MonoBadgeCountVariant.accent,
                                        decorative: true,
                                      )
                                    : DecoratedBox(
                                        decoration: BoxDecoration(color: mono.color.accent, shape: BoxShape.circle),
                                        child: SizedBox.square(dimension: geometry.dotSize),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    // The space of the strong weight stays, thus the label does not move.
                    HeldSize(
                      others: [label(mono.fontWeight.strong, color)],
                      child: label(current ? mono.fontWeight.strong : mono.fontWeight.regular, color),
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

/// The ring in the background color divides the count from the icon.
class _Ringed extends StatelessWidget {
  const _Ringed({required this.ring, required this.child});

  final double ring;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(context.mono.radius.full),
      boxShadow: [BoxShadow(color: context.mono.color.bg, spreadRadius: ring)],
    ),
    child: child,
  );
}

/// Puts a count on the end side of the center of the mark. A count that is too wide goes to the start side.
class _BadgePlace extends SingleChildLayoutDelegate {
  const _BadgePlace({required this.top, required this.fromCenter, required this.over, required this.direction});

  final double top;
  final double fromCenter;

  /// How far the count can go out of the mark at the end side.
  final double over;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final start = math.min(size.width / 2 + fromCenter, size.width + over - childSize.width);
    return Offset(direction == TextDirection.ltr ? start : size.width - start - childSize.width, top);
  }

  @override
  bool shouldRelayout(_BadgePlace oldDelegate) =>
      top != oldDelegate.top ||
      fromCenter != oldDelegate.fromCenter ||
      over != oldDelegate.over ||
      direction != oldDelegate.direction;
}
