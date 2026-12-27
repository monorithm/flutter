import 'package:flutter/widgets.dart';

import '../../base/count.dart';
import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../base/tinted_area.dart';
import '../../base/tone.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// The look of a count.
enum MonoBadgeCountVariant {
  /// New items.
  accent,

  /// A number that is not new, for example the size of a list.
  quiet,
}

/// The status of an item in one or two words, for example Paid. It is a text, not a control.
///
/// Each state of a record has one badge, with the same label and the same tone on all screens. A label that is too long goes
/// to a second line.
class MonoBadge extends StatelessWidget {
  /// Makes a badge with a soft fill in the color of [tone].
  const MonoBadge(this.label, {super.key, this.tone = MonoTone.neutral, this.dot = false}) : _isOutline = false;

  /// Makes a badge with a border and no signal, for example for a draft.
  const MonoBadge.outline(this.label, {super.key, this.dot = false}) : tone = MonoTone.neutral, _isOutline = true;

  /// The status, for example "Paid".
  final String label;

  /// The signal.
  final MonoTone tone;

  /// A dot before the label. Use it only in tables and lists.
  final bool dot;

  final bool _isOutline;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = BadgeGeometry(mono);
    final color = mono.color;
    final (fill, text) = _isOutline
        ? (null, color.fg2)
        : switch (tone) {
            MonoTone.neutral => (color.selected, color.fg),
            MonoTone.info => (color.accentSoft, color.accentText),
            MonoTone.success => (color.successSoft, color.successText),
            MonoTone.warning => (color.warningSoft, color.warningText),
            MonoTone.danger => (color.dangerSoft, color.dangerText),
            MonoTone.highlight => (color.violetSoft, color.violetText),
          };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill != null && TintedArea.of(context) ? Color.alphaBlend(fill, color.surface) : fill,
        borderRadius: BorderRadius.circular(mono.radius.sm),
        border: _isOutline ? Border.all(color: color.line, width: geometry.border) : null,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mono.size.controlXs),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.padding, vertical: mono.space.x05),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: geometry.gap,
            children: [
              if (dot)
                DecoratedBox(
                  decoration: BoxDecoration(color: text, shape: BoxShape.circle),
                  child: SizedBox.square(dimension: geometry.dotSize),
                ),
              Flexible(
                child: DirectedText(
                  label,
                  style: textStyleOf(context, MonoTextSize.caption, color: text, weight: mono.fontWeight.strong),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The number of the items that wait. A count of zero does not show.
class MonoBadgeCount extends StatelessWidget {
  /// Shows [value], or [max] and a plus sign.
  const MonoBadgeCount(
    this.value, {
    super.key,
    this.max = 9,
    this.variant = MonoBadgeCountVariant.accent,
    this.semanticLabel,
    this.decorative = false,
  }) : assert(max > 0, 'A count has a maximum of 1 or more'),
       assert(
         variant != MonoBadgeCountVariant.quiet || semanticLabel != null || decorative,
         'A quiet count needs a semanticLabel, for example "12 products", or decorative: true',
       );

  /// The number.
  final int value;

  /// The largest number that shows.
  final int max;

  /// New items, or a number that is not new.
  final MonoBadgeCountVariant variant;

  /// The number with its meaning for a screen reader, for example "12 products". The default for new items is "12 new". A quiet
  /// count that is not [decorative] must have it, because a number with no meaning does not help.
  final String? semanticLabel;

  /// True: the name of the parent has the number, and a screen reader does not read the count.
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    if (value <= 0) return const SizedBox.shrink();
    final mono = context.mono;
    final geometry = BadgeGeometry(mono);
    final isNew = variant == MonoBadgeCountVariant.accent;
    final full = MonoFormats.of(context).number(value);
    final name = semanticLabel ?? (isNew ? MonoLocalizations.of(context).badgeNew(full, value) : full);
    return Semantics(
      label: decorative ? null : name,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: isNew ? mono.color.accent : mono.color.selected,
          shape: const StadiumBorder(),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: geometry.countHeight, minWidth: geometry.countMinWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: geometry.countPadding),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                countText(context, value, max: max),
                maxLines: 1,
                style: textStyleOf(
                  context,
                  MonoTextSize.tabLabel,
                  color: isNew ? mono.color.accentFg : mono.color.fg2,
                  weight: mono.fontWeight.strong,
                  tabular: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
