import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'focus_ring.dart';
import 'pressable.dart';
import 'spoken.dart';
import 'tinted_area.dart';

/// One option of a list, for example of a select or of a combobox.
///
/// The option does not take the focus of Flutter: it is in the list or in a text field, and [isActive] tells the option that
/// Enter selects. A screen reader reads [hasFocus].
class OptionRow extends StatelessWidget {
  /// Shows [child] as an option.
  const OptionRow({
    super.key,
    required this.source,
    required this.label,
    this.hint,
    required this.isActive,
    this.hasFocus,
    this.showsRing = false,
    required this.isSelected,
    required this.onPressed,
    this.onPointed,
    this.onFocus,
    required this.radius,
    this.border,
    required this.minHeight,
    required this.padding,
    required this.child,
  });

  /// The id of the contract.
  final String source;

  /// The text for a screen reader (see [voiced]).
  final AttributedString label;

  /// The description for a screen reader, for example the cause that the option is not available.
  final String? hint;

  /// True: the option has the selected fill.
  final bool isActive;

  /// True: the option has the focus for a screen reader. Null: the focus is in a text field.
  final bool? hasFocus;

  /// True shows the focus ring.
  final bool showsRing;

  /// The state for a screen reader.
  final bool isSelected;

  /// Selects the option. Null: the option is not available.
  final VoidCallback? onPressed;

  /// Called when a mouse moves on the option. A list that scrolls below a mouse at rest does not call it.
  final VoidCallback? onPointed;

  /// Called when a screen reader or a different assistive technology moves the focus to the option.
  final VoidCallback? onFocus;

  /// The radius of the fill.
  final double radius;

  /// The line of the active option.
  final BoxBorder? border;

  /// The minimum height.
  final double minHeight;

  /// The space around [child].
  final EdgeInsetsGeometry padding;

  /// The look of the option.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return SpokenButton(
      label: label,
      hint: hint,
      selected: isSelected,
      focused: hasFocus,
      onPressed: onPressed,
      onFocus: onFocus,
      child: MouseRegion(
        onHover: onPointed == null ? null : (_) => onPointed!(),
        child: Pressable(
          source: source,
          enabled: onPressed != null,
          onPressed: onPressed,
          moment: null,
          canRequestFocus: false,
          target: false,
          builder: (context, state) {
            final filled = isActive || state.pressed;
            return FocusRing(
              show: showsRing,
              radius: radius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: filled ? mono.color.selected : null,
                  borderRadius: BorderRadius.circular(radius),
                  border: filled ? border : null,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: Padding(
                    padding: padding,
                    child: TintedArea(tinted: filled, child: child),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
