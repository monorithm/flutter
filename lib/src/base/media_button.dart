import 'package:flutter/widgets.dart';

import '../feedback/feedback.g.dart';
import '../icons/mono_icon.dart';
import '../theme/mono_theme.dart';
import 'focus_ring.dart';
import 'motion.dart';
import 'press_scale.dart';
import 'pressable.dart';

/// The fill of a [MediaButton].
enum MediaButtonLook {
  /// A dark circle below the icon, thus the icon shows on each picture.
  round,

  /// A control in a bar that has its own shade: no fill at rest, and the medium radius.
  flat,

  /// An icon with no fill at rest, and a round fill below the pointer. The parent gives the dark ground.
  bare,
}

/// A button with an icon on a photo or on a video. Its colors do not change with the theme, and its focus ring is white with
/// a dark gap.
class MediaButton extends StatelessWidget {
  /// Makes a button with the name [label].
  const MediaButton({
    super.key,
    required this.source,
    required this.label,
    required this.onPressed,
    this.look = MediaButtonLook.round,
    this.size,
    this.iconSize,
    this.toggled,
    this.disabledReason,
    this.focusNode,
    this.tooltip = true,
    this.moment = MonoMoment.press,
    required this.icon,
  });

  /// The id of the contract of the component.
  final String source;

  /// The name for a screen reader and for the tooltip.
  final String label;

  /// The action. Null disables the button.
  final VoidCallback? onPressed;

  /// The fill.
  final MediaButtonLook look;

  /// The size. The default is `size.controlMd`.
  final double? size;

  /// The size of the icon. The default is the icon size of the density.
  final double? iconSize;

  /// The state of an action with two states.
  final bool? toggled;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// False shows no tooltip, because the label is next to the button.
  final bool tooltip;

  /// The moment of a press. Null when the parent emits a different one.
  final MonoMoment? moment;

  /// The icon.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final side = size ?? mono.size.controlMd;
    final radius = look == MediaButtonLook.flat ? mono.radius.md : side / 2;
    Color fill(PressState state) => switch (look) {
      MediaButtonLook.round => state.hovered || state.pressed ? color.mediaShade : color.mediaScrim,
      _ when state.pressed || (toggled ?? false) => color.mediaSelected,
      _ when state.hovered => color.mediaHover,
      _ => color.mediaHover.withValues(alpha: 0),
    };
    return Pressable(
      source: source,
      label: label,
      hint: onPressed == null ? disabledReason : null,
      toggled: toggled,
      tip: tooltip ? (onPressed == null ? disabledReason ?? label : label) : null,
      onPressed: onPressed,
      moment: moment,
      focusNode: focusNode,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: radius,
        form: FocusRingForm.media,
        child: PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: Opacity(
            opacity: state.enabled ? 1 : mono.opacity.disabled,
            child: SmoothBox(
              decoration: BoxDecoration(color: fill(state), borderRadius: BorderRadius.circular(radius)),
              child: SizedBox.square(
                dimension: side,
                child: Center(
                  child: IconSize(
                    size: iconSize ?? mono.size.icon,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: color.mediaFg),
                      child: icon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
