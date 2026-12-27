import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'focus_ring.dart';
import 'press_scale.dart';
import 'pressable.dart';

/// A round button with an icon on a photo or on a video. Its colors do not change with the theme, and its focus ring is
/// white with a dark gap.
class MediaButton extends StatelessWidget {
  /// Makes a button with the name [label].
  const MediaButton({
    super.key,
    required this.source,
    required this.label,
    required this.onPressed,
    this.size,
    this.toggled,
    this.disabledReason,
    this.focusNode,
    this.tooltip = true,
    required this.icon,
  });

  /// The id of the contract of the component.
  final String source;

  /// The name for a screen reader and for the tooltip.
  final String label;

  /// The action. Null disables the button.
  final VoidCallback? onPressed;

  /// The size. The default is `size.controlMd`.
  final double? size;

  /// The state of an action with two states.
  final bool? toggled;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// False shows no tooltip, because the label is next to the button.
  final bool tooltip;

  /// The icon.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    // Media has the dark theme in each theme of the app.
    final dark = MonoTokens(density: mono.density, moreContrast: mono.moreContrast);
    final side = size ?? mono.size.controlMd;
    return Pressable(
      source: source,
      label: label,
      hint: onPressed == null ? disabledReason : null,
      toggled: toggled,
      tip: tooltip ? (onPressed == null ? disabledReason ?? label : label) : null,
      onPressed: onPressed,
      focusNode: focusNode,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: side / 2,
        form: FocusRingForm.media,
        child: PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: Opacity(
            opacity: state.enabled ? 1 : mono.opacity.disabled,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: dark.color.scrim.withValues(alpha: state.hovered || state.pressed ? 0.8 : 0.6),
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: side,
                child: Center(
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: dark.color.fgStrong),
                    child: icon,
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
