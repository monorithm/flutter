import 'package:flutter/widgets.dart';

import '../base/text_style.dart';
import '../tokens/tokens.g.dart';
import 'mono_theme.dart';

/// Gives the look of the theme to the widgets of Flutter that have no look of their own: a [Text], the selection of a text,
/// and an [Icon].
class ThemeDefaults extends StatelessWidget {
  /// Applies the look to [child]. When [applies] is false, the look of the place around this widget stays. The two forms
  /// have the same widgets, thus a change between them keeps the state of [child].
  const ThemeDefaults({super.key, this.applies = true, required this.child});

  /// True for a theme that is different from the one around it.
  final bool applies;

  /// The widgets that get the look.
  final Widget child;

  /// The color of a selected text.
  static Color selectionOf(MonoTokens mono) => mono.color.accent.withValues(alpha: 0.3);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final text = DefaultTextStyle.of(context);
    final selection = DefaultSelectionStyle.of(context);
    return DefaultTextStyle(
      style: applies ? textStyleOf(context, MonoTextSize.body) : text.style,
      textAlign: applies ? null : text.textAlign,
      softWrap: applies || text.softWrap,
      overflow: applies ? TextOverflow.clip : text.overflow,
      maxLines: applies ? null : text.maxLines,
      textWidthBasis: applies ? TextWidthBasis.parent : text.textWidthBasis,
      textHeightBehavior: applies ? null : text.textHeightBehavior,
      child: DefaultSelectionStyle(
        cursorColor: applies ? mono.color.accent : selection.cursorColor,
        selectionColor: applies ? selectionOf(mono) : selection.selectionColor,
        mouseCursor: selection.mouseCursor,
        child: IconTheme(
          data: applies ? IconThemeData(size: mono.size.icon, color: mono.color.fg) : IconTheme.of(context),
          child: child,
        ),
      ),
    );
  }
}
