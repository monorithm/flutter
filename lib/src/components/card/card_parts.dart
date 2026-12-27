import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/group_name.dart';
import '../../base/plain_copy.dart';
import '../../base/text_style.dart';
import '../../base/whole_number.dart';
import '../../l10n/direction.dart';
import '../../l10n/true_minus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../text/text.dart';
import 'card_scope.dart';

/// The title that a part gives to its card, or null.
String? titleOf(Widget part) => switch (part) {
  MonoCardHeader(:final title) => title,
  MonoCardStat(:final label) => label,
  _ => null,
};

/// The title of a card as a heading. In a card with an action, the card has the title as its name.
class _Title extends StatelessWidget {
  const _Title(this.text, {required this.level, required this.size, required this.color});

  final String text;
  final int level;
  final MonoTextSize size;
  final MonoTextColor color;

  @override
  Widget build(BuildContext context) {
    final title = LoadingShape(
      child: MonoText(text, size: size, color: color),
    );
    return CardScope.of(context).interactive
        ? ExcludeSemantics(child: title)
        : Semantics(
            container: true,
            header: true,
            headingLevel: level,
            child: HeadingName(text, child: title),
          );
  }
}

/// The title of a card and its actions on one line. When they do not fit, the actions go below the title.
class MonoCardHeader extends StatelessWidget {
  /// Makes a header.
  const MonoCardHeader({
    super.key,
    required this.title,
    required this.headingLevel,
    this.info,
    this.legend,
    this.actions = const [],
  }) : assert(headingLevel >= 1 && headingLevel <= 6, 'A heading has a level from 1 to 6');

  /// The name of the item. It is a heading, or the name of a card with an action.
  final String title;

  /// The heading level: the level after the heading of the section that has the card.
  final int headingLevel;

  /// The icon after the title of a chart that tells what the chart shows, for example a `MonoIconButton`.
  final Widget? info;

  /// The legend of a chart. A `MonoChart` has its own title and legend, and needs no header.
  final Widget? legend;

  /// The buttons at the end side. Each one is a separate target.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CardGeometry(mono);
    final heading = _Title(title, level: headingLevel, size: MonoTextSize.title3, color: MonoTextColor.strong);
    return FitRow(
      gap: geometry.headerGap,
      runGap: mono.space.x2,
      text: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.actionsGap,
        children: [
          Flexible(child: heading),
          if (info case final info?) LoadingShape(child: info),
        ],
      ),
      end: legend == null && actions.isEmpty
          ? null
          : Wrap(
              spacing: geometry.actionsGap,
              runSpacing: geometry.actionsGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (legend case final legend?) LoadingShape(child: legend),
                for (final action in actions) LoadingShape(child: action),
              ],
            ),
    );
  }
}

/// The content of a card. A `Text` in it has the body size.
class MonoCardBody extends StatelessWidget {
  /// Shows [child].
  const MonoCardBody({super.key, required this.child});

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) => LoadingShape(
    child: DefaultTextStyle(style: textStyleOf(context, MonoTextSize.body), child: child),
  );
}

/// The actions at the bottom of a card.
class MonoCardFooter extends StatelessWidget {
  /// Shows [children] on one line, or on more lines when they do not fit.
  const MonoCardFooter({super.key, required this.children});

  /// The actions.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final gap = CardGeometry(context.mono).actionsGap;
    return LoadingShape(
      child: Wrap(spacing: gap, runSpacing: gap, crossAxisAlignment: WrapCrossAlignment.center, children: children),
    );
  }
}

/// The photo of an item, at the top edge of its card.
///
/// The photo gives the height. Do not put the stock here: it is a `MonoBadge` on the line of the price.
class MonoCardMedia extends StatelessWidget {
  /// Shows [child] with its two texts.
  const MonoCardMedia({super.key, this.counter, this.badge, required this.child});

  /// The number of the photo, for example "Photo 1 of 4". Only an item with more than one photo has it.
  final String? counter;

  /// A short text at the end corner, for example "New". When it does not fit next to the [counter], it goes below it.
  final String? badge;

  /// The photo.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CardGeometry(mono);
    final counter = this.counter;
    final badge = this.badge;
    Widget label(String text, Color fill, Color color) => DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(mono.radius.full)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.mediaBadgePaddingInline),
        child: DirectedText(text, style: textStyleOf(context, MonoTextSize.caption, color: color)),
      ),
    );
    if (counter == null && badge == null) return LoadingShape(radius: 0, child: child);
    // The two texts are above the photo, but a screen reader gets the photo first. The container keeps this sequence apart from
    // the photos of other cards on the same line.
    Widget read(double place, Widget child) => Semantics(sortKey: OrdinalSortKey(place), child: child);
    return LoadingShape(
      radius: 0,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            read(0, child),
            PositionedDirectional(
              start: geometry.mediaInset,
              end: geometry.mediaInset,
              top: geometry.mediaInset,
              child: IgnorePointer(
                child: FitRow(
                  gap: mono.space.x1,
                  runGap: mono.space.x1,
                  textWraps: false,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  endAlignment: AlignmentDirectional.centerEnd,
                  text: Align(
                    alignment: AlignmentDirectional.topStart,
                    heightFactor: 1,
                    child: counter == null ? null : read(1, label(counter, mono.color.mediaScrim, mono.color.mediaFg)),
                  ),
                  end: badge == null ? null : read(2, label(badge, mono.color.surface, mono.color.fgStrong)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A chart of the app in a card. Its title and its legend are in the [MonoCardHeader].
///
/// A `MonoChart` needs none of the two: give it directly to the card. As the last part of a card, the chart gets the free height.
class MonoCardChart extends StatelessWidget {
  /// Shows [child].
  const MonoCardChart({super.key, this.alternative, required this.child});

  /// The text that a screen reader gets in place of the chart, with the same values. Null when the chart has its own text, as
  /// the charts of this package have it.
  final String? alternative;

  /// The chart.
  final Widget child;

  @override
  Widget build(BuildContext context) => LoadingShape(
    radius: 0,
    child: alternative == null
        ? child
        : Semantics(container: true, image: true, label: alternative, excludeSemantics: true, child: child),
  );
}

/// An amount with its label, for example the total sales, and its change in a period.
///
/// A negative [value] and a negative [change] get the true minus sign, also when the app wrote a hyphen. A number never breaks:
/// in a place that is too narrow for it, its text becomes smaller.
class MonoCardStat extends StatelessWidget {
  /// Makes the stat. A [change] needs its [period].
  const MonoCardStat({
    super.key,
    required this.label,
    required this.headingLevel,
    required this.value,
    this.trend,
    this.change,
    this.period,
  }) : assert(change == null || period != null, 'A change needs its period'),
       assert(headingLevel >= 1 && headingLevel <= 6, 'A heading has a level from 1 to 6');

  /// The name of the amount. It is the title of the card.
  final String label;

  /// The heading level of the [label].
  final int headingLevel;

  /// The amount as a text, from `MonoFormats`.
  final String value;

  /// A small chart at the end side of the value, for example a `MonoChartSparkline`. It does not make the line of the value
  /// higher. It goes below the value when the two do not fit on one line.
  final Widget? trend;

  /// The change, for example "+12%".
  final String? change;

  /// The period of the change, for example "in the last 30 days".
  final String? period;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final amount = withTrueMinus(value);
    final shown = Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: PlainCopy(
        // The marks keep the sequence of a value with no letter, for example +12% in a page from right to left.
        child: WholeNumber(
          child: MonoText(
            isolate(keptTogether(amount)),
            size: MonoTextSize.title2,
            tabular: true,
            semanticLabel: amount,
          ),
        ),
      ),
    );
    final trend = this.trend;
    final change = this.change == null ? null : withTrueMinus(this.change!);
    final period = this.period;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: mono.space.statGap,
      children: [
        _Title(label, level: headingLevel, size: MonoTextSize.small, color: MonoTextColor.secondary),
        if (trend == null)
          LoadingShape(child: shown)
        else
          FitRow(
            gap: mono.space.x4,
            runGap: mono.space.x2,
            textWraps: false,
            endAddsHeight: false,
            endAlignment: AlignmentDirectional.centerEnd,
            text: LoadingShape(child: shown),
            end: LoadingShape(child: trend),
          ),
        if (change != null || period != null)
          LoadingShape(
            child: PlainCopy(
              child: WholeNumber(
                child: MonoText.rich([
                  if (change != null) MonoSpan(isolate(keptTogether(change)), semanticLabel: change),
                  if (change != null && period != null) const MonoSpan(' '),
                  if (period != null) MonoSpan(period, color: MonoTextColor.muted),
                ], size: MonoTextSize.caption),
              ),
            ),
          ),
      ],
    );
  }
}
