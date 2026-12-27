import 'package:flutter/widgets.dart';

import '../../base/cross_fade.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// Tells the actions if they are on the picture or next to it.
class FeedActionLook extends InheritedWidget {
  /// Gives the look to the actions in [child].
  const FeedActionLook({super.key, required this.isOnPicture, required super.child});

  /// True: the colors on media. False: the colors of the page.
  final bool isOnPicture;

  @override
  bool updateShouldNotify(FeedActionLook oldWidget) => oldWidget.isOnPicture != isOnPicture;
}

/// An action of a post, for example Save or Comments, with its number.
///
/// ```dart
/// MonoFeedAction(
///   label: 'Save, 1,204 saves',
///   icon: const MonoIcon(MonoIcons.save),
///   pressedIcon: const MonoIcon(MonoIcons.saveFilled),
///   count: '1.2K',
///   pressed: isSaved,
///   onPressed: save,
/// )
/// ```
class MonoFeedAction extends StatelessWidget {
  /// Makes the action [label].
  const MonoFeedAction({
    super.key,
    required this.label,
    required this.icon,
    this.pressedIcon,
    this.count,
    this.pressed,
    this.disabledReason,
    this.focusNode,
    required this.onPressed,
  });

  /// The name for a screen reader, with the complete number, for example "Save, 1,204 saves".
  final String label;

  /// The icon.
  final Widget icon;

  /// The icon when [pressed] is true, for example the filled icon.
  final Widget? pressedIcon;

  /// The short number below the icon, for example "1.2K".
  final String? count;

  /// For an action with two states: true when it is on. Null: the action has one state.
  final bool? pressed;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// The focus of the action.
  final FocusNode? focusNode;

  /// The action. Null disables it.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FeedVideoGeometry(mono);
    final isOnPicture = context.dependOnInheritedWidgetOfExactType<FeedActionLook>()?.isOnPicture ?? false;
    final isOn = pressed ?? false;
    final shown = isOn ? pressedIcon ?? icon : icon;
    final text = isOnPicture ? color.mediaFg : color.fg;
    final side = geometry.controlSize;
    final radius = count == null ? side / 2 : mono.radius.lg;
    Color fill(PressState state) => switch (isOnPicture) {
      _ when state.pressed => isOnPicture ? color.mediaSelected : color.pressed,
      _ when state.hovered => isOnPicture ? color.mediaHover : color.hover,
      true => color.mediaHover.withValues(alpha: 0),
      false => color.hover.withValues(alpha: 0),
    };
    return Pressable(
      source: 'feed-video',
      label: label,
      hint: onPressed == null ? disabledReason : null,
      tip: onPressed == null ? disabledReason ?? label : label,
      toggled: pressed,
      moment: pressed == null ? MonoMoment.press : MonoMoment.toggle,
      momentVariant: pressed == null
          ? null
          : isOn
          ? 'off'
          : 'on',
      focusNode: focusNode,
      onPressed: onPressed,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: radius,
        form: isOnPicture ? FocusRingForm.media : FocusRingForm.outside,
        child: PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: Opacity(
            opacity: state.enabled ? 1 : mono.opacity.disabled,
            child: SmoothBox(
              decoration: BoxDecoration(color: fill(state), borderRadius: BorderRadius.circular(radius)),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: side,
                  minHeight: side,
                  // The information of the post keeps this space free. A long count becomes smaller.
                  maxWidth: isOnPicture ? geometry.informationPaddingEnd - geometry.actionsInset : double.infinity,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: count == null ? side : side - geometry.actionCountOverlap,
                      child: OverflowBox(
                        maxHeight: side,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          height: side,
                          child: Center(
                            child: DefaultTextStyle.merge(
                              style: TextStyle(color: text),
                              child: IconSize(
                                size: geometry.actionIcon,
                                child: IconSwap(
                                  id: isOn && pressedIcon != null,
                                  pop: shown is MonoIcon && shown.icon == MonoIcons.saveFilled,
                                  icon: shown,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (count case final count?)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          count,
                          softWrap: false,
                          style: textStyleOf(
                            context,
                            MonoTextSize.micro,
                            color: text,
                            weight: mono.fontWeight.strong,
                            tabular: true,
                          ),
                        ),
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
