import 'package:flutter/widgets.dart';

import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'fit_row.dart';
import 'affix_row.dart';
import 'lead_row.dart';
import 'message_line.dart';
import 'motion.dart';
import 'text_style.dart';

/// The frame of a field: the label above, the control, and the message below.
///
/// The label and the message have no semantics, because the control has them as its name and its description.
class FieldFrame extends StatelessWidget {
  /// Puts [label] above [child] and a [MessageLine] below it.
  const FieldFrame({
    super.key,
    required this.label,
    this.optional = false,
    this.optionalLabel,
    this.labelEnd,
    this.help,
    this.warning,
    this.error,
    this.disabledReason,
    this.enabled = true,
    this.onLabelPressed,
    required this.child,
  });

  /// The label.
  final String label;

  /// True shows the mark for a field that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// The end of the label row, for example a counter. With a large text, it goes below the label when the longest word of the
  /// label has no space next to it.
  final Widget? labelEnd;

  /// The help text.
  final String? help;

  /// The warning.
  final String? warning;

  /// The error.
  final String? error;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// The state of the field.
  final bool enabled;

  /// A press on the label moves the focus to the control.
  final VoidCallback? onLabelPressed;

  /// The control.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final style = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2, weight: mono.fontWeight.strong);
    final muted = textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted);
    final hasMessage = (enabled && (error ?? warning) != null) || (!enabled && disabledReason != null) || help != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: TextFieldGeometry(mono).labelGap,
      children: [
        ExcludeSemantics(
          child: FitRow(
            gap: mono.space.x2,
            crossAxisAlignment: CrossAxisAlignment.start,
            endAlignment: AlignmentDirectional.centerEnd,
            // A press on the label is not a press out of the text: the field keeps the focus.
            text: TextFieldTapRegion(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onLabelPressed : null,
                child: Wrap(
                  spacing: mono.space.x1,
                  children: [
                    DirectedText(label, style: style),
                    if (optional) DirectedText(optionalLabel ?? words.commonOptional, style: muted),
                  ],
                ),
              ),
            ),
            end: labelEnd,
          ),
        ),
        child,
        if (hasMessage)
          MessageLine(error: error, warning: warning, disabledReason: disabledReason, help: help, enabled: enabled),
      ],
    );
  }
}

/// A control at the start edge of a [FieldBox], for example the button of the country of a phone number.
@immutable
class FieldLead {
  /// Puts [child] before the text.
  const FieldLead({required this.child, required this.textWidth, this.onAbove});

  /// The control. It has the full height of the box and no padding. A line is between it and the text.
  final Widget child;

  /// The width that the text needs next to the control. With less space, the control has its own line above the text.
  final double textWidth;

  /// Called after the frame when the control goes above the text, and when it comes back.
  final ValueChanged<bool>? onAbove;
}

/// The box of a field: the fill, the border, and the soft ring of the focus.
class FieldBox extends StatelessWidget {
  /// Puts [start], [child], and [end] in the box.
  const FieldBox({
    super.key,
    this.focused = false,
    this.hovered = false,
    this.invalid = false,
    this.enabled = true,
    this.minHeight,
    this.alignment = CrossAxisAlignment.center,
    this.padding,
    this.gap,
    this.lead,
    this.start,
    this.prefix,
    this.suffix,
    this.end,
    required this.child,
  });

  /// The field has the focus.
  final bool focused;

  /// A mouse is over the field.
  final bool hovered;

  /// The field shows an error.
  final bool invalid;

  /// The state of the field.
  final bool enabled;

  /// The minimum height. The default is `size.controlMd`. The box grows with the text size of the user.
  final double? minHeight;

  /// The vertical place of the content in the box. A text with more lines starts at the top.
  final CrossAxisAlignment alignment;

  /// The padding in the box. The default is the horizontal padding of a text field.
  final EdgeInsetsGeometry? padding;

  /// The gap between [start], the content, and [end]. The default is the gap of a text field.
  final double? gap;

  /// A control at the start edge.
  final FieldLead? lead;

  /// The part at the start side, for example an icon.
  final Widget? start;

  /// A text before the content, for example the symbol of a currency. A line separates it from the content.
  final Widget? prefix;

  /// A text after the content. A line separates it from the content.
  final Widget? suffix;

  /// The part at the end side, for example a button.
  final Widget? end;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = TextFieldGeometry(mono);
    final border = !enabled
        ? mono.color.fieldLine
        : invalid
        ? mono.color.danger
        : focused
        ? mono.color.ring
        : hovered
        ? mono.color.fgMuted
        : mono.color.fieldLine;
    final hasAffix = prefix != null || suffix != null;
    // With a prefix, the border is around the prefix and the content.
    final inset =
        padding ??
        EdgeInsetsDirectional.symmetric(
          horizontal: geometry.inputPaddingInline + (hasAffix || lead != null ? 0 : geometry.inputBorder),
        );
    Widget affix(Widget child, {required bool atStart}) {
      final line = BorderSide(color: mono.color.line, width: geometry.prefixSeparator);
      return DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(end: atStart ? line : BorderSide.none, start: atStart ? BorderSide.none : line),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: geometry.inputPaddingInline + (atStart ? 0 : geometry.prefixSeparator),
            end: geometry.inputPaddingInline + (atStart ? geometry.prefixSeparator : 0),
            // A text with more lines does not touch the border.
            top: mono.space.x1,
            bottom: mono.space.x1,
          ),
          child: Center(widthFactor: 1, child: child),
        ),
      );
    }

    Widget content = Row(
      crossAxisAlignment: alignment,
      spacing: gap ?? geometry.addOnGap,
      children: [
        ?start,
        Expanded(child: child),
        ?end,
      ],
    );
    content = Padding(padding: inset, child: content);
    if (hasAffix) {
      // The line has the height of the box, also when the text of the box is large.
      content = Padding(
        padding: EdgeInsets.all(lead == null ? geometry.inputBorder : 0),
        child: AffixRow(
          prefix: prefix == null ? null : affix(prefix!, atStart: true),
          content: content,
          suffix: suffix == null ? null : affix(suffix!, atStart: false),
        ),
      );
    }
    if (lead case final lead?) {
      content = LeadRow(
        lead: lead.child,
        content: content,
        contentWidth: lead.textWidth + inset.resolve(Directionality.of(context)).horizontal,
        minHeight: minHeight ?? mono.size.controlMd,
        line: geometry.prefixSeparator,
        lineColor: mono.color.line,
        border: geometry.inputBorder,
        onAbove: lead.onAbove,
      );
    }
    return Opacity(
      opacity: enabled ? 1 : mono.opacity.disabled,
      child: SmoothBox(
        decoration: BoxDecoration(
          color: enabled ? mono.color.surface : mono.color.bg,
          borderRadius: BorderRadius.circular(mono.radius.md),
          border: Border.all(color: border, width: geometry.inputBorder),
          boxShadow: [
            if (focused && enabled)
              BoxShadow(
                color: invalid ? mono.color.dangerSoft : mono.color.accentSoft,
                spreadRadius: mono.focus.fieldRingWidth,
              ),
          ],
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight ?? mono.size.controlMd),
          child: content,
        ),
      ),
    );
  }
}
