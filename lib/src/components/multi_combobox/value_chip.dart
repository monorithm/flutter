import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/last_input.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// A chip in the box of a multi-combobox: the name of a value and its remove button, or only a text.
class ValueChip extends StatefulWidget {
  /// Makes the chip.
  const ValueChip({
    super.key,
    required this.label,
    required this.space,
    this.locale,
    this.focusNode,
    this.removeNode,
    this.onKeyEvent,
    this.onRemove,
  });

  /// The name.
  final String label;

  /// The space above and below the chip. It is a part of the target of the remove button.
  final double space;

  /// The language of the name.
  final Locale? locale;

  /// The focus of the chip. The arrow keys move the focus to it, and Tab does not.
  final FocusNode? focusNode;

  /// The focus of the remove button. With no value, only a press operates the button.
  final FocusNode? removeNode;

  /// Gets the keys while the chip has the focus.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// Removes the value. Null: the chip has no button.
  final VoidCallback? onRemove;

  @override
  State<ValueChip> createState() => _ValueChipState();
}

class _ValueChipState extends State<ValueChip> with FocusRingState {
  @override
  Widget build(BuildContext context) {
    final ValueChip(:label, :space, :locale, :focusNode, :removeNode, :onRemove) = widget;
    final mono = context.mono;
    final geometry = MultiComboboxGeometry(mono);
    final words = MonoLocalizations.of(context);
    // The target goes over the name of its own chip, and not over the next chip.
    final target = math.max(mono.size.targetMin, geometry.removeSize);
    Widget look = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(mono.radius.sm)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: onRemove == null ? 0 : target + geometry.chipPaddingEnd,
          minHeight: geometry.chipHeight,
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: geometry.chipPaddingStart,
            end: onRemove == null ? geometry.chipPaddingStart : geometry.chipPaddingEnd + geometry.removeSize,
          ),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            alignment: AlignmentDirectional.centerStart,
            child: DirectedText(
              label,
              style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgStrong, locale: locale),
              locale: locale,
            ),
          ),
        ),
      ),
    );
    if (focusNode != null) {
      look = FocusRing(show: showsRing && focusNode.hasPrimaryFocus, radius: mono.radius.sm, child: look);
    }
    look = Padding(
      padding: EdgeInsets.symmetric(vertical: space),
      child: look,
    );
    // The chip is a part of its own for a screen reader. Else its text becomes a part of the name of the field.
    if (onRemove == null) return Semantics(container: true, child: look);
    look = ConstrainedBox(
      constraints: BoxConstraints(minHeight: target),
      child: Stack(
        alignment: Alignment.center,
        children: [
          look,
          PositionedDirectional(
            end: geometry.chipPaddingEnd,
            top: 0,
            bottom: 0,
            width: target,
            child: Pressable(
              source: 'multi-combobox',
              // The field emits `select` for the change.
              moment: null,
              label: words.multiComboboxRemove(label),
              tip: words.multiComboboxRemove(label),
              focusNode: removeNode,
              canRequestFocus: removeNode != null,
              focusOnPress: false,
              onPressed: onRemove,
              builder: (context, state) => Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FocusRing(
                  show: state.ring,
                  radius: geometry.removeRadius,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: state.hovered || state.pressed ? mono.color.pressed : null,
                      borderRadius: BorderRadius.circular(geometry.removeRadius),
                    ),
                    child: SizedBox.square(
                      dimension: geometry.removeSize,
                      child: Center(
                        child: MonoIcon(
                          MonoIcons.close,
                          size: geometry.removeIcon,
                          color: state.hovered || state.pressed ? mono.color.fgStrong : mono.color.fg2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    look = Semantics(container: true, child: look);
    if (focusNode == null) return look;
    return Focus(
      focusNode: focusNode,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: focusChanged,
      onKeyEvent: widget.onKeyEvent,
      child: look,
    );
  }
}
