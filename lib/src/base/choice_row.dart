import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'announcer.dart';
import 'directed_text.dart';
import 'field_value.dart';
import 'message_line.dart';
import 'text_style.dart';

/// The look of a row with a mark, a label, and a description: a checkbox, a radio button, and a switch. A mark at the start
/// side is at the center of the first line of the label, and a mark at the end side is at the center of the row.
///
/// The full row is the target of the `Pressable` around it. The `Pressable` gives the name and the description to a screen
/// reader (see `spokenField`), thus the row only tells a new error one time.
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
    Widget onFirstLine(Widget child) => SizedBox(
      height: line,
      child: Center(widthFactor: 1, child: child),
    );
    return NewError(
      error: enabled ? error : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mono.size.targetMin),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: Row(
            crossAxisAlignment: markAtEnd ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            spacing: gap,
            children: [
              if (!markAtEnd) onFirstLine(mark),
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
              if (markAtEnd) mark,
            ],
          ),
        ),
      ),
    );
  }
}

/// The key Enter on a choice: only Space changes the choice, and Enter sends the form around it. Give the result to
/// `Pressable.onKeyEvent`.
KeyEventResult enterSendsForm(KeyEvent event, {required FormEntry field, required FormRegistry? form}) {
  final isEnter = event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.numpadEnter;
  if (!isEnter) return KeyEventResult.ignored;
  if (event is KeyDownEvent) form?.submitFrom(field);
  return KeyEventResult.handled;
}

/// Tells an error to the screen reader when it comes, for a control whose semantics hide its message line. An error that is
/// there at the start tells nothing, because the user did not cause it.
class NewError extends StatefulWidget {
  /// Tells [error].
  const NewError({super.key, required this.error, required this.child});

  /// The error that shows now, or null.
  final String? error;

  /// The control.
  final Widget child;

  @override
  State<NewError> createState() => _NewErrorState();
}

class _NewErrorState extends State<NewError> {
  @override
  void didUpdateWidget(NewError oldWidget) {
    super.didUpdateWidget(oldWidget);
    final error = widget.error;
    if (error == null || error == oldWidget.error) return;
    // The region of the messages is above this widget, and it cannot change during a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.error == error) announce(context, error);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
