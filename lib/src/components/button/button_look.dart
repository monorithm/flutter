import 'package:flutter/widgets.dart';

import '../../base/pressable.dart';
import '../../tokens/tokens.g.dart';
import 'button.dart';

/// The size of a button.
enum MonoButtonSize {
  /// Small, for a table and a dense toolbar.
  sm,

  /// Medium, for most actions.
  md,

  /// Large, for a primary action on its own.
  lg,
}

/// The fill, the border, and the label color of a button and of an icon button in one state.
@immutable
final class ButtonLook {
  const ButtonLook._(this.fill, this.border, this.label);

  /// The look of [variant] in [state].
  ///
  /// The label of a destructive button gets the strong text color at hover and pressed, because the danger text has a low
  /// contrast on the stronger fill. An icon needs less contrast, thus an icon button keeps the danger color ([isIcon]).
  factory ButtonLook.of(MonoTokens mono, MonoButtonVariant variant, PressState state, {bool isIcon = false}) {
    final color = mono.color;
    final hovered = state.hovered;
    final pressed = state.pressed;
    final none = color.fg.withValues(alpha: 0);
    return switch (variant) {
      MonoButtonVariant.primary => ButtonLook._(
        hovered || pressed ? color.primaryHover : color.primary,
        none,
        color.primaryFg,
      ),
      MonoButtonVariant.secondary => ButtonLook._(
        hovered || pressed ? color.pressed : color.selected,
        hovered ? color.lineStrong : color.line,
        color.fg,
      ),
      MonoButtonVariant.outline => ButtonLook._(
        pressed
            ? color.pressed
            : hovered
            ? color.selected
            : none,
        hovered ? color.lineStrong : color.line,
        color.fg,
      ),
      MonoButtonVariant.ghost => ButtonLook._(
        pressed
            ? color.pressed
            : hovered
            ? color.selected
            : none,
        none,
        color.fg,
      ),
      MonoButtonVariant.destructive => ButtonLook._(
        hovered || pressed ? color.dangerSoftStrong : color.dangerSoft,
        none,
        (hovered || pressed) && !isIcon ? color.fgStrong : color.dangerText,
      ),
      // With the opacity of the pressed state, the accent text has a low contrast, and the strong text color has not.
      MonoButtonVariant.link => ButtonLook._(none, none, pressed ? color.fgStrong : color.accentText),
    };
  }

  /// The fill.
  final Color fill;

  /// The border.
  final Color border;

  /// The color of the label and of the icons.
  final Color label;
}

/// The height of [size], which is a minimum: a button grows with the text size of the user.
double buttonHeight(MonoTokens mono, MonoButtonSize size) => switch (size) {
  MonoButtonSize.sm => mono.size.controlSm,
  MonoButtonSize.md => mono.size.controlMd,
  MonoButtonSize.lg => mono.size.controlLg,
};

/// The text color and the icon size for the content of a control.
class ButtonContent extends StatelessWidget {
  /// Gives [style] to the texts and the icons in [child].
  const ButtonContent({super.key, required this.style, required this.child});

  /// The style of the label.
  final TextStyle style;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(style: style, textAlign: TextAlign.center, child: child);
}

/// The strong weight of the primary variant and of the destructive variant.
FontWeight buttonWeight(MonoTokens mono, MonoButtonVariant variant) => switch (variant) {
  MonoButtonVariant.primary || MonoButtonVariant.destructive => mono.fontWeight.strong,
  _ => mono.fontWeight.regular,
};
