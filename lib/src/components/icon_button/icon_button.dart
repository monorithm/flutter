import 'package:flutter/widgets.dart';

import '../../base/cross_fade.dart';
import '../../base/focus_ring.dart';
import '../../base/media_area.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/spoken.dart';
import '../../base/tinted_area.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../button/button.dart';
import '../button/button_look.dart';

/// The look of an icon button.
enum MonoIconButtonVariant {
  /// The default, for a toolbar.
  ghost,

  /// With a border.
  outline,

  /// With a fill and a border.
  secondary,

  /// Round, only for search and for the account.
  round,

  /// Round, for the main action of a row that has no space for a label, for example Send.
  primary,

  /// For an action that removes data.
  destructive,
}

/// Starts an action that has only an icon.
///
/// With a mouse, a trackpad, or a keyboard, the button shows its name in a tooltip. A phone shows none: if the icon is not
/// clear, use a `MonoButton` with a label there.
///
/// ```dart
/// MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: search)
/// ```
class MonoIconButton extends StatelessWidget {
  /// Makes an icon button. A null [onPressed] disables it.
  const MonoIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.pressed,
    this.pressedIcon,
    this.expanded,
    this.variant = MonoIconButtonVariant.ghost,
    this.size = MonoButtonSize.md,
    this.badge,
    this.disabledReason,
    this.tooltip = true,
    this.focusNode,
    this.autofocus = false,
  });

  /// The name for a screen reader and for the tooltip: the action as a verb.
  final String label;

  /// The icon.
  final Widget icon;

  /// The action. The moment comes first.
  final VoidCallback? onPressed;

  /// The state of an action with two states, for example Save. Null: an action with one state. Keep the same [label] in the
  /// two states.
  final bool? pressed;

  /// The icon while [pressed] is true.
  final Widget? pressedIcon;

  /// The state of a part of the screen that the button shows and hides, for example a sidebar. Null: the button has no such
  /// part.
  final bool? expanded;

  /// The look.
  final MonoIconButtonVariant variant;

  /// The size of the density.
  final MonoButtonSize size;

  /// A dot for new items. The text goes into the name, for example "New items".
  final String? badge;

  /// The cause of the disabled state, for a screen reader and for the tooltip.
  final String? disabledReason;

  /// False shows no tooltip, because the label is on the screen next to the button. The text of the tooltip is always the
  /// [label] or the [disabledReason]. For a different text, for example with a key, put a `MonoTooltip` around the button.
  final bool tooltip;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  /// The picture behind the button shows through it.
  bool _isOnPicture(BuildContext context) =>
      (variant == MonoIconButtonVariant.ghost || variant == MonoIconButtonVariant.outline) && MediaArea.of(context);

  bool get _isRound => variant == MonoIconButtonVariant.round || variant == MonoIconButtonVariant.primary;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = IconButtonGeometry(mono);
    final side = buttonHeight(mono, size);
    final radius = _isRound ? side / 2 : mono.radius.md;
    final isOn = pressed ?? false;
    final reason = onPressed == null ? disabledReason : null;
    assert(label.trim().isNotEmpty, 'A MonoIconButton needs a label, because it shows only an icon');
    final name = joinSpoken(context, [label, badge]) ?? label;
    final words = MonoLocalizations.of(context);
    return Pressable(
      source: 'icon-button',
      label: name,
      hint: reason,
      // Not `toggled`: a phone then reads a switch. A phone reads no state for a button that is off, thus words tell it.
      selected: pressed,
      value: switch (pressed) {
        null => expanded == null ? null : spokenOpen(context, open: expanded!),
        true => words.commonOn,
        false => words.commonOff,
      },
      expanded: expanded,
      tip: tooltip ? reason ?? name : null,
      onPressed: onPressed,
      moment: pressed == null ? MonoMoment.press : MonoMoment.toggle,
      momentVariant: pressed == null ? null : (isOn ? 'off' : 'on'),
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, state) {
        final look = _look(context, state);
        final shown = isOn ? pressedIcon ?? icon : icon;
        return PressScale(
          pressed: state.pressed,
          scale: mono.scale.pressIcon,
          child: SmoothOpacity(
            opacity: state.enabled ? 1 : mono.opacity.disabled,
            child: FocusRing(
              show: state.ring,
              radius: radius,
              form: _isOnPicture(context) ? FocusRingForm.media : FocusRingForm.outside,
              child: SmoothBox(
                decoration: BoxDecoration(
                  color: look.fill,
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(color: look.border, width: geometry.border),
                ),
                child: SizedBox.square(
                  dimension: side,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Smooth<Color>(
                        value: look.label,
                        lerp: mixColor,
                        builder: (context, color, child) => DefaultTextStyle.merge(
                          style: TextStyle(color: color),
                          child: child!,
                        ),
                        child: IconSize(
                          size: IconSize.maybeOf(context) ?? mono.size.icon,
                          child: IconSwap(
                            id: isOn,
                            pop: shown is MonoIcon && shown.icon == MonoIcons.saveFilled,
                            icon: shown,
                          ),
                        ),
                      ),
                      if (badge != null)
                        PositionedDirectional(
                          top: geometry.badgeInset,
                          end: geometry.badgeInset,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: mono.color.accent,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: mono.color.bg, spreadRadius: geometry.badgeRing)],
                            ),
                            child: SizedBox.square(dimension: geometry.badgeSize),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  ({Color fill, Color border, Color label}) _look(BuildContext context, PressState state) {
    final mono = context.mono;
    if (variant == MonoIconButtonVariant.round) {
      return (
        fill: state.pressed
            ? mono.color.pressed
            : state.hovered
            ? mono.color.selected
            : mono.color.raised,
        border: mono.color.line.withValues(alpha: 0),
        label: mono.color.fg2,
      );
    }
    final look = ButtonLook.of(
      mono,
      switch (variant) {
        MonoIconButtonVariant.outline => MonoButtonVariant.outline,
        MonoIconButtonVariant.secondary => MonoButtonVariant.secondary,
        MonoIconButtonVariant.primary => MonoButtonVariant.primary,
        MonoIconButtonVariant.destructive => MonoButtonVariant.destructive,
        _ => MonoButtonVariant.ghost,
      },
      state,
      isIcon: true,
    );
    if (_isOnPicture(context)) {
      return (
        fill: state.pressed
            ? mono.color.mediaSelected
            : state.hovered
            ? mono.color.mediaHover
            : look.fill,
        border: look.border,
        label: mono.color.mediaFg,
      );
    }
    // On an area with a tint, the usual fill of the hover does not show.
    final isActive = (state.hovered || state.pressed) && variant == MonoIconButtonVariant.ghost;
    final fill = isActive && TintedArea.of(context) ? mono.color.hoverOnFill : look.fill;
    return (fill: fill, border: look.border, label: look.label);
  }
}
