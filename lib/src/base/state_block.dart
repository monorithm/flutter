import 'package:flutter/widgets.dart';

import '../icons/mono_icon.dart';
import '../theme/mono_theme.dart';
import '../tokens/geometry.g.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'text_style.dart';

/// The block that takes the place of content: nothing is there, or an error occurred. An icon in a circle, a title, a text,
/// and the actions.
class StateBlock extends StatelessWidget {
  /// Makes the block.
  const StateBlock({
    super.key,
    this.icon,
    required this.title,
    this.description,
    this.actions = const [],
    this.headingLevel,
    this.padding,
  });

  /// The icon.
  final Widget? icon;

  /// The title.
  final String title;

  /// The text below the title.
  final String? description;

  /// The actions, the primary action first.
  final List<Widget> actions;

  /// The level of the title as a heading. Null: the title is not a heading.
  final int? headingLevel;

  /// The padding. The default is that of an empty state.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = EmptyStateGeometry(mono);
    return Padding(
      padding: padding ?? EdgeInsets.symmetric(vertical: geometry.paddingBlock, horizontal: geometry.paddingInline),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.gap,
        children: [
          if (icon case final icon?)
            DecoratedBox(
              decoration: BoxDecoration(color: mono.color.selected, shape: BoxShape.circle),
              child: SizedBox.square(
                dimension: geometry.markSize,
                child: Center(
                  child: ExcludeSemantics(
                    child: IconSize(
                      size: geometry.iconSize,
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: mono.color.fg2),
                        child: icon,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: geometry.textMaxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: geometry.textGap,
              children: [
                Semantics(
                  headingLevel: headingLevel,
                  child: DirectedText(
                    title,
                    align: TextAlign.center,
                    textScaler: titleScalerOf(context),
                    style: textStyleOf(
                      context,
                      MonoTextSize.title3,
                      color: mono.color.fgStrong,
                      weight: mono.fontWeight.strong,
                    ),
                  ),
                ),
                if (description case final description?)
                  DirectedText(
                    description,
                    align: TextAlign.center,
                    // The text can have two lines or more: its lines have more space than the lines of a label.
                    style: textStyleOf(
                      context,
                      MonoTextSize.small,
                      color: mono.color.fg2,
                    ).copyWith(height: geometry.textLineHeight / mono.fontSize.small),
                  ),
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Wrap(alignment: WrapAlignment.center, spacing: mono.space.x2, runSpacing: mono.space.x2, children: actions),
        ],
      ),
    );
  }
}
