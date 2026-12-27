// The value label of the active point: the series, the category, the value, the change, and the total of stacked bars.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'chart_layout.dart';
import 'chart_model.dart';
import 'chart_painter.dart';

/// The value label, at its place in the box of the plot and its texts. It takes no press.
class ValueLabel extends StatelessWidget {
  /// Makes the label of the point [at].
  const ValueLabel({super.key, required this.layout, required this.at, required this.scroll, required this.isTouch});

  /// The layout.
  final PlotLayout layout;

  /// The active point.
  final PointAt at;

  /// The scroll position of the plot.
  final ScrollController scroll;

  /// A finger is the pointer. A label below the point is then farther from it, because the finger is there.
  final bool isTouch;

  /// The box of the mark along the axis, from the start of the plot that shows. Null: it does not show.
  (double, double)? get _span {
    final column = layout.model.bars ? layout.columnOf(at) : null;
    final start = offsetOf(scroll);
    if (column == null) return (layout.xOf(at.index), layout.xOf(at.index));
    if (layout.scrolls && (column.right <= start || column.left >= start + layout.plot.width)) return null;
    return (column.left - start, column.right - start);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: ListenableBuilder(
        listenable: scroll,
        builder: (context, box) {
          final span = _span;
          if (span == null) return const SizedBox.shrink();
          return CustomSingleChildLayout(
            delegate: _LabelPlace(
              layout: layout,
              at: at,
              center: layout.plot.left + (span.$1 + span.$2) / 2,
              isTouch: isTouch,
            ),
            child: box,
          );
        },
        child: _LabelBox(model: layout.model, at: at),
      ),
    ),
  );
}

class _LabelBox extends StatelessWidget {
  const _LabelBox({required this.model, required this.at});

  final ChartModel model;
  final PointAt at;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    final small = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2, tabular: true);
    final total = model.totals?[at.index];
    final change = model.changeOf(at);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mono.color.raised,
        borderRadius: BorderRadius.circular(mono.radius.lg),
        boxShadow: mono.shadow.overlay,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: geometry.valueLabelPaddingInline,
          vertical: geometry.valueLabelPaddingBlock,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: geometry.valueLabelGap,
          children: [
            Text(
              '${isolate(model.series[at.series].label)}$separator${isolate(model.categories[at.index].name)}',
              style: textStyleOf(
                context,
                MonoTextSize.body,
                color: mono.color.fgStrong,
                weight: mono.fontWeight.strong,
              ),
            ),
            signedText(
              [isolate(model.text(model.valueAt(at)!)), if (change != null) isolate(change)].join(separator),
              style: small,
            ),
            if (total != null) signedText('${isolate(model.texts.total)} ${isolate(model.text(total))}', style: small),
          ],
        ),
      ),
    );
  }
}

/// Puts the label above the point, or below it when there is no space above. It stays in the frame, and it is never cut.
class _LabelPlace extends SingleChildLayoutDelegate {
  const _LabelPlace({required this.layout, required this.at, required this.center, required this.isTouch});

  final PlotLayout layout;
  final PointAt at;
  final double center;
  final bool isTouch;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  Offset getPositionForChild(Size size, Size child) {
    final PlotLayout(:model, :plot, :look) = layout;
    final geometry = look.geometry;
    final base = model.positions.base, end = model.endOf(at), value = model.valueAt(at)!;
    // The label of a part of a stacked bar is above or below the full bar. Thus it hides no part.
    final parts = model.stacked
        ? [
            base,
            for (final (s, series) in model.series.indexed)
              if (series.values[at.index] != null) model.ends![s][at.index].to,
          ]
        : null;
    // Below zero, the label goes first to the lower side. A long bar below zero has its label above the baseline, thus the
    // label does not hide the bar.
    final above = parts != null
        ? value >= 0
        : value < 0
        ? end > 70
        : end >= 30 || isTouch;
    final y = model.bars && value < 0 && above && base >= 30 ? base : end;
    double place(double percent) => plot.top + percent / 100 * plot.height;
    final top = place(parts?.reduce(math.min) ?? y) - geometry.valueLabelOffset - child.height;
    final bottom =
        place(parts?.reduce(math.max) ?? y) +
        (isTouch ? math.max(geometry.valueLabelOffset, look.mono.size.targetMin / 2) : geometry.valueLabelOffset);
    final frameTop = -geometry.framePadding;
    final hasAbove = top >= frameTop, hasBelow = bottom + child.height <= size.height + geometry.framePadding;

    var left = center - child.width / 2;
    final double dy;
    if (above ? hasAbove : !hasBelow && hasAbove) {
      dy = top;
    } else if (hasBelow) {
      dy = bottom;
    } else {
      // No side has the space for the lines of the label: it starts at the top edge, next to a stacked bar.
      dy = frameTop;
      if (parts != null) {
        final beside = geometry.barMaxWidth / 2 + geometry.labelGap;
        left = center > plot.center.dx ? center - beside - child.width : center + beside;
      }
    }
    left = left.clamp(0.0, math.max(size.width - child.width, 0));
    return Offset(look.isRtl ? size.width - left - child.width : left, dy);
  }

  @override
  bool shouldRelayout(_LabelPlace oldDelegate) =>
      oldDelegate.layout != layout ||
      oldDelegate.at != at ||
      oldDelegate.center != center ||
      oldDelegate.isTouch != isTouch;
}
