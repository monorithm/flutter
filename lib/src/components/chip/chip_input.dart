import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_after.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'chip_button.dart';
import 'chip_set.dart';

/// A value of a field with a button that removes it. Only the button is a control.
class ChipInput extends StatefulWidget {
  /// Makes the chip.
  const ChipInput({
    super.key,
    required this.label,
    required this.removeLabel,
    required this.onRemove,
    this.reason,
    this.focusNode,
    this.autofocus = false,
  });

  /// The value.
  final String label;

  /// The name of the button.
  final String removeLabel;

  /// Removes the value, or null for a disabled chip.
  final VoidCallback? onRemove;

  /// The cause of the disabled state.
  final String? reason;

  /// The focus of the button.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  State<ChipInput> createState() => _ChipInputState();
}

class _ChipInputState extends State<ChipInput> {
  RenderChipLines? _lines;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lines = RenderChipLines.of(context);
    if (lines == _lines) return;
    _lines?.countInputs(-1);
    _lines = lines?..countInputs(1);
  }

  @override
  void deactivate() {
    _lines?.countInputs(-1);
    _lines = null;
    super.deactivate();
  }

  /// The next chip gets the focus after a key, but only the button of an input chip in the same set.
  bool Function(FocusNode node)? get _accepts {
    final set = ChipSet.placeOf(context);
    if (set == null) return null;
    return (node) {
      final place = node.context;
      return place != null && place.findAncestorWidgetOfExactType<ChipInput>() != null && ChipSet.placeOf(place) == set;
    };
  }

  void _remove(BuildContext context) {
    emitMoment(context, MonoMoment.select, variant: 'off', source: 'chip');
    widget.onRemove!();
  }

  KeyEventResult _onKey(BuildContext context, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.delete && event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && widget.onRemove != null) _remove(context);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChipGeometry(mono);
    final target = mono.size.targetMin;
    final look = DecoratedBox(
      decoration: BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(mono.radius.sm)),
      child: ConstrainedBox(
        // The target of a very short label has its full width.
        constraints: BoxConstraints(minHeight: geometry.inputHeight, minWidth: target),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: geometry.inputPaddingStart,
            // The place of the button, which is above the look.
            end: geometry.inputGap + geometry.removeSize + geometry.inputPaddingEnd,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DirectedText(
              widget.label,
              style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgStrong),
            ),
          ),
        ),
      ),
    );
    return FocusAfter(
      accepts: _accepts,
      child: SmoothOpacity(
        duration: chipColorTime(context),
        opacity: widget.onRemove == null ? mono.opacity.disabled : 1,
        // Only the height needs more space for the target. In the width, the target goes over the widget.label.
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: math.max(0, (target - geometry.inputHeight) / 2)),
              child: look,
            ),
            Positioned.fill(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox.square(dimension: target, child: _button(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = ChipGeometry(mono);
    final time = chipColorTime(context);
    return Pressable(
      source: 'chip',
      onPressed: widget.onRemove == null ? null : () => _remove(context),
      moment: null,
      label: widget.removeLabel,
      hint: widget.reason,
      tip: widget.reason ?? widget.removeLabel,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: (_, event) => _onKey(context, event),
      target: false,
      builder: (context, state) {
        final isRaised = state.hovered || state.pressed;
        return Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: EdgeInsetsDirectional.only(end: geometry.inputPaddingEnd),
            child: FocusRing(
              show: state.ring,
              radius: geometry.removeRadius,
              child: SmoothBox(
                duration: time,
                decoration: BoxDecoration(
                  color: isRaised ? color.pressed : color.pressed.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(geometry.removeRadius),
                ),
                child: SizedBox.square(
                  dimension: geometry.removeSize,
                  child: Center(
                    child: Smooth<Color>(
                      value: isRaised ? color.fgStrong : color.fg2,
                      lerp: Color.lerp,
                      duration: time,
                      builder: (context, color, _) =>
                          MonoIcon(MonoIcons.close, size: geometry.removeIcon, color: color),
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
}
