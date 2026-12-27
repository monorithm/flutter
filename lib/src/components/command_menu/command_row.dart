import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/key_sign.dart';
import '../../base/option_row.dart';
import '../../base/spoken.dart';
import '../../base/tinted_area.dart';
import '../../base/text_style.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'command.dart';

/// The text of [command] for a screen reader.
String spokenCommand(BuildContext context, MonoCommand command) =>
    joinSpoken(context, [command.label, command.detail])!;

/// The name of a group of commands.
class CommandGroupName extends StatelessWidget {
  /// Shows [label].
  const CommandGroupName(this.label, {super.key, required this.isFirst});

  /// The name.
  final String label;

  /// False: a gap separates the group from the one above it.
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        geometry.groupLabelPaddingSide,
        geometry.groupLabelPaddingTop + (isFirst ? 0 : geometry.listGroupGap),
        geometry.groupLabelPaddingSide,
        geometry.groupLabelPaddingBottom,
      ),
      child: Semantics(
        header: true,
        // The title of a surface has the level 2.
        headingLevel: 3,
        child: DirectedText(label, style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted)),
      ),
    );
  }
}

/// One command: its icon, its label, its detail, and its key.
class CommandRow extends StatelessWidget {
  /// Shows [command].
  const CommandRow({
    super.key,
    required this.command,
    required this.marks,
    required this.isActive,
    required this.showsKeyWithDetail,
    required this.onPressed,
    required this.onPointed,
  });

  /// The command.
  final MonoCommand command;

  /// The parts of the label that the user typed.
  final List<TextRange> marks;

  /// True: Enter does the command.
  final bool isActive;

  /// False: a command with a detail does not show its key, because the label needs the space.
  final bool showsKeyWithDetail;

  /// Does the command.
  final VoidCallback onPressed;

  /// Called when a mouse moves on the command.
  final VoidCallback onPointed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final MonoCommand(:label, :icon, :detail, :shortcut) = command;
    final style = textStyleOf(context, MonoTextSize.body);
    final layout = Directionality.of(context);
    return OptionRow(
      source: 'command-menu',
      label: voiced(spokenCommand(context, command)),
      isActive: isActive,
      isSelected: isActive,
      onPressed: onPressed,
      onPointed: onPointed,
      radius: mono.radius.sm,
      border: Border.all(color: mono.color.lineStrong, width: geometry.itemLine),
      minHeight: mono.size.controlMd,
      padding: EdgeInsets.symmetric(horizontal: geometry.itemPadding, vertical: geometry.itemPaddingBlock),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: geometry.itemGap,
          children: [
            if (icon != null)
              ExcludeSemantics(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: mono.color.fgMuted),
                  child: IconSize(size: mono.size.icon, child: icon),
                ),
              ),
            Expanded(
              child: Text.rich(
                TextSpan(children: _parts(context, style)),
                style: style,
                textDirection: directionOf(label, layout),
                textAlign: sideOf(TextAlign.start, layout),
              ),
            ),
            if (detail != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth * _detailPart),
                child: _Detail(detail, isActive: isActive),
              ),
            if (shortcut != null && (detail == null || showsKeyWithDetail)) KeySign([shortcut]),
          ],
        ),
      ),
    );
  }

  /// A long detail takes 40 % of the row at most, thus the label stays readable.
  static const double _detailPart = 0.4;

  List<TextSpan> _parts(BuildContext context, TextStyle style) {
    final mono = context.mono;
    final hit = partStyleOf(context, TextStyle(fontWeight: mono.fontWeight.bold, color: mono.color.fgStrong));
    final label = command.label;
    var from = 0;
    return [
      for (final TextRange(:start, :end) in marks) ...[
        if (start > from) TextSpan(text: label.substring(from, start)),
        TextSpan(text: label.substring(start, from = end), style: hit),
      ],
      if (from < label.length) TextSpan(text: label.substring(from)),
    ];
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.text, {required this.isActive});

  final String text;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    // On the fill of the active command, the muted text color has a contrast of less than 4.5 to 1.
    final onFill = isActive || TintedArea.of(context);
    return DirectedText(
      text,
      style: textStyleOf(
        context,
        MonoTextSize.caption,
        color: onFill ? mono.color.fg2 : mono.color.fgMuted,
        tabular: true,
      ),
      align: TextAlign.end,
    );
  }
}
