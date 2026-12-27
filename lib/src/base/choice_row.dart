import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'message_line.dart';
import 'text_style.dart';

/// The look of a row with a mark, a label, and a description: a checkbox, a radio button, and a switch. The mark is at the
/// center of the first line of the label. The full row is the target of the `Pressable` around it.
class ChoiceRow extends StatelessWidget {
  /// Puts [mark] next to [label].
  const ChoiceRow({
    super.key,
    required this.mark,
    required this.label,
    this.description,
    this.error,
    this.disabledReason,
    this.enabled = true,
    this.gap = 10,
    this.markAtEnd = false,
    this.end,
  });

  /// The box, the ring, or the track.
  final Widget mark;

  /// The label.
  final String label;

  /// The help text or the description.
  final String? description;

  /// The error. It takes the place of the description.
  final String? error;

  /// The cause of the disabled state. It takes the place of the description.
  final String? disabledReason;

  /// The state.
  final bool enabled;

  /// The gap between the mark and the label.
  final double gap;

  /// True puts the mark at the end side, for a switch.
  final bool markAtEnd;

  /// A part at the end side, for example a price.
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final style = textStyleOf(context, MonoTextSize.body);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final box = SizedBox(
      height: line,
      child: Center(widthFactor: 1, child: mark),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: mono.size.targetMin),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            if (!markAtEnd) box,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: mono.space.x05,
                children: [
                  Opacity(
                    opacity: enabled ? 1 : mono.opacity.disabled,
                    child: DirectedText(label, style: style),
                  ),
                  MessageLine(error: error, disabledReason: disabledReason, help: description, enabled: enabled),
                ],
              ),
            ),
            ?end,
            if (markAtEnd) box,
          ],
        ),
      ),
    );
  }
}
