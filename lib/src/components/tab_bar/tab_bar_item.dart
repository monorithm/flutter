import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/count.dart';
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
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// One destination of a tab bar: the icon above the label, and a count or a dot at the icon.
class TabBarItem extends StatelessWidget {
  /// Makes the item.
  const TabBarItem({
    super.key,
    required this.destination,
    required this.current,
    required this.position,
    required this.count,
    required this.maxCount,
    required this.textScaler,
    required this.onPressed,
  });

  /// The destination.
  final MonoDestination destination;

  /// True for the current destination.
  final bool current;

  /// The place in the bar, from 1.
  final int position;

  /// The number of the destinations in the bar.
  final int count;

  /// The largest number that shows.
  final int maxCount;

  /// The scaler of the label, the same one for each destination.
  final TextScaler textScaler;

  /// The action.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    return DestinationControl(
      source: 'tab-bar',
      destination: destination,
      current: current,
      value: words.commonPosition(formats.number(position), formats.number(count)),
      onPressed: onPressed,
      builder: _look,
    );
  }

  Widget _look(BuildContext context, PressState state) {
    final mono = context.mono;
    final geometry = TabBarGeometry(mono);
    final items = destination.count ?? 0;
    final icon = SizedBox.square(
      dimension: mono.size.iconNav,
      child: destination.isPrimary
          ? _PrimaryMark(icon: destination.icon)
          : IconSize(size: mono.size.iconNav, child: destination.icon),
    );
    Widget label(FontWeight weight, Color color) => DirectedText(
      destination.label,
      align: TextAlign.center,
      textScaler: textScaler,
      style: textStyleOf(context, MonoTextSize.tabLabel, weight: weight, color: color),
    );
    // The space above the icon in a bar with one line of text. In a higher bar it stays, thus all the icons are on one line.
    final style = shownStyleOf(context, textStyleOf(context, MonoTextSize.tabLabel));
    final line = textScaler.scale(style.fontSize!) * style.height!;
    final space = math.max(
      0.0,
      (mono.size.tabBar - geometry.barLine - mono.size.iconNav - geometry.destinationGap - line) / 2,
    );
    return FocusRing(
      show: state.ring,
      form: FocusRingForm.inside,
      child: PressScale(
        pressed: state.pressed,
        child: SmoothOpacity(
          opacity: state.enabled ? 1 : mono.opacity.disabled,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: space),
                child: Smooth<Color>(
                  // A finger has no hover, thus a press has the same color.
                  value: current || state.hovered || state.pressed ? mono.color.fgStrong : mono.color.fg2,
                  lerp: Color.lerp,
                  builder: (context, color, icon) => Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: geometry.destinationGap,
                    children: [
                      DefaultTextStyle.merge(
                        style: TextStyle(color: color),
                        child: icon!,
                      ),
                      // The space of the strong weight stays, thus the label does not move.
                      HeldSize(
                        others: [label(mono.fontWeight.strong, color)],
                        child: Smooth<FontWeight>(
                          value: current ? mono.fontWeight.strong : mono.fontWeight.regular,
                          lerp: FontWeight.lerp,
                          builder: (context, weight, _) => label(weight, color),
                        ),
                      ),
                    ],
                  ),
                  child: icon,
                ),
              ),
              if (items > 0 || destination.hasDot)
                Positioned.fill(
                  child: CustomSingleChildLayout(
                    delegate: _BadgePlace(
                      top: geometry.countOffsetTop,
                      fromCenter: geometry.countOffsetInline,
                      end: geometry.countRing,
                      direction: Directionality.of(context),
                    ),
                    child: items > 0 ? _Count(countText(context, items, max: maxCount)) : const _Dot(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The primary fill behind the icon. It is larger than the place of the icon, thus the labels stay on one line.
class _PrimaryMark extends StatelessWidget {
  const _PrimaryMark({required this.icon});

  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabBarGeometry(mono);
    return OverflowBox(
      maxWidth: geometry.primaryMarkWidth,
      maxHeight: geometry.primaryMarkHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.primary, borderRadius: BorderRadius.circular(mono.radius.md)),
        child: SizedBox(
          width: geometry.primaryMarkWidth,
          height: geometry.primaryMarkHeight,
          child: Center(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: mono.color.primaryFg),
              child: IconSize(size: mono.size.icon, child: icon),
            ),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabBarGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mono.color.accent,
        borderRadius: BorderRadius.circular(mono.radius.full),
        boxShadow: [BoxShadow(color: mono.color.bg, spreadRadius: geometry.countRing)],
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: geometry.countMinWidth, minHeight: geometry.countMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.countPaddingInline),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              textScaler: barScalerOf(context),
              style: textStyleOf(
                context,
                MonoTextSize.tabLabel,
                color: mono.color.accentFg,
                weight: mono.fontWeight.strong,
                tabular: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TabBarGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mono.color.accent,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: mono.color.bg, spreadRadius: geometry.dotRing)],
      ),
      child: SizedBox.square(dimension: geometry.dotSize),
    );
  }
}

/// Puts a count on the end side of the center. A count that is too wide goes to the start side, thus it stays in its
/// destination.
class _BadgePlace extends SingleChildLayoutDelegate {
  const _BadgePlace({required this.top, required this.fromCenter, required this.end, required this.direction});

  final double top;
  final double fromCenter;
  final double end;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => const BoxConstraints();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final start = math.min(size.width / 2 + fromCenter, size.width - end - childSize.width);
    return Offset(direction == TextDirection.ltr ? start : size.width - start - childSize.width, top);
  }

  @override
  bool shouldRelayout(_BadgePlace oldDelegate) =>
      top != oldDelegate.top ||
      fromCenter != oldDelegate.fromCenter ||
      end != oldDelegate.end ||
      direction != oldDelegate.direction;
}
