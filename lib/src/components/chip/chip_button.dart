import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icon_data.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The time of a change of the colors of a chip. With reduced motion, the colors change at once.
Duration chipColorTime(BuildContext context) => reducedMotionOf(context) ? Duration.zero : context.mono.duration.fast;

/// The button that the filter chip and the menu chip share.
class ChipButton extends StatelessWidget {
  /// Makes the button.
  const ChipButton({
    super.key,
    required this.text,
    required this.name,
    this.count,
    required this.isOn,
    this.expanded,
    this.startIcon,
    this.endIcon,
    required this.state,
    this.reason,
    this.moment,
    this.momentVariant,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  /// The text on the screen.
  final String text;

  /// The name for a screen reader.
  final String name;

  /// The number of results after the text.
  final String? count;

  /// True for the look of a filter that applies.
  final bool isOn;

  /// The state of the menu, or null for a filter.
  final bool? expanded;

  /// The check.
  final MonoIconData? startIcon;

  /// The chevron.
  final MonoIconData? endIcon;

  /// The state in words.
  final String state;

  /// The cause of the disabled state.
  final String? reason;

  /// The moment of a press, or null.
  final MonoMoment? moment;

  /// The variant of [moment].
  final String? momentVariant;

  /// The action, or null for a disabled chip.
  final VoidCallback? onPressed;

  /// The focus of the app.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = ChipGeometry(mono);
    final time = chipColorTime(context);
    return Pressable(
      source: 'chip',
      onPressed: onPressed,
      moment: moment,
      momentVariant: momentVariant,
      focusNode: focusNode,
      autofocus: autofocus,
      label: name,
      value: state,
      hint: reason,
      selected: isOn,
      expanded: expanded,
      builder: (context, press) {
        final none = color.fg.withValues(alpha: 0);
        final isRaised = press.hovered || (expanded ?? false);
        return PressScale(
          pressed: press.pressed,
          child: SmoothOpacity(
            duration: time,
            opacity: press.enabled ? 1 : mono.opacity.disabled,
            child: FocusRing(
              show: press.ring,
              radius: mono.radius.full,
              child: SmoothBox(
                duration: time,
                decoration: BoxDecoration(
                  color: isOn
                      ? color.accentSoft
                      : press.hovered
                      ? color.hover
                      : none,
                  borderRadius: BorderRadius.circular(mono.radius.full),
                  border: Border.all(color: isOn ? none : color.line, width: geometry.border),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: mono.size.controlMd),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: geometry.containerPaddingInline + geometry.border,
                      vertical: mono.space.x05 + geometry.border,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Smooth<Color>(
                        value: isOn
                            ? color.accentText
                            : isRaised
                            ? color.fg
                            : color.fg2,
                        lerp: Color.lerp,
                        duration: time,
                        builder: (context, label, _) => _content(context, geometry, label),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _content(BuildContext context, ChipGeometry geometry, Color color) {
    final mono = context.mono;
    MonoIcon icon(MonoIconData data) => MonoIcon(data, size: mono.size.icon, color: color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: geometry.iconGap,
      children: [
        if (startIcon case final data?) icon(data),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            // The count is a part of the text, thus only the space of a word is before it.
            spacing: mono.space.x1,
            children: [
              Flexible(
                child: DirectedText(
                  text,
                  style: textStyleOf(
                    context,
                    MonoTextSize.small,
                    color: color,
                    weight: isOn ? mono.fontWeight.strong : mono.fontWeight.regular,
                  ),
                ),
              ),
              if (count case final count?)
                Text(
                  count,
                  maxLines: 1,
                  style: textStyleOf(
                    context,
                    MonoTextSize.caption,
                    color: isOn ? color : mono.color.fgMuted,
                    tabular: true,
                  ),
                ),
            ],
          ),
        ),
        if (endIcon case final data?) icon(data),
      ],
    );
  }
}
