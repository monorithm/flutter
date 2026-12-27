// The view switch of the chart: the chart or the table.
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/held_size.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// Two buttons with the same width in one track. The button of the view that shows has a pill.
class ChartViewSwitch extends StatelessWidget {
  /// Makes the switch.
  const ChartViewSwitch({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  /// The name of the switch.
  final String label;

  /// The texts of the buttons.
  final List<String> options;

  /// The index of the button of the view that shows.
  final int selected;

  /// A press on a button.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.segmentTrack, borderRadius: BorderRadius.circular(mono.radius.md)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.viewSwitchInset),
          child: IntrinsicWidth(
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: geometry.viewSwitchGap,
                children: [
                  for (final (index, option) in options.indexed)
                    Expanded(
                      child: _ViewButton(option, isSelected: index == selected, onPressed: () => onSelected(index)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewButton extends StatelessWidget {
  const _ViewButton(this.label, {required this.isSelected, required this.onPressed});

  final String label;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    Widget text({required bool strong}) => Text(
      label,
      softWrap: false,
      style: textStyleOf(
        context,
        MonoTextSize.small,
        color: strong ? mono.color.fgStrong : mono.color.fg2,
        weight: strong ? mono.fontWeight.strong : null,
      ),
    );
    return Pressable(
      source: 'chart',
      moment: null,
      onPressed: onPressed,
      label: label,
      selected: isSelected,
      // The button always has the height of the control, and its text has a space above and below.
      target: false,
      builder: (context, state) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: mono.size.controlMd, minWidth: mono.size.targetMin),
        child: FocusRing(
          show: state.ring,
          radius: mono.radius.sm,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: geometry.viewSwitchInset),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isSelected ? mono.color.segmentPill : null,
                borderRadius: BorderRadius.circular(mono.radius.sm),
                boxShadow: isSelected ? mono.shadow.raised : null,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: geometry.viewSwitchPadding,
                  vertical: geometry.viewSwitchInset,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  // The weight changes with the view, and the width stays.
                  child: HeldSize(
                    others: [text(strong: true)],
                    child: text(strong: isSelected),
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
