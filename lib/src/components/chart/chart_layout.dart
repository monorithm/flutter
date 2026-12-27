// The layout of the plot: the place of each text and of each mark. All positions start at the start side of the layout:
// the drawing makes the mirror image for a right-to-left layout.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../l10n/direction.dart';
import 'chart_data.dart';
import 'chart_look.dart';
import 'chart_model.dart';
import 'chart_place.dart';

/// A measured text at its place.
typedef PlacedText = ({TextPainter text, Rect rect});

/// The width of a name in em: the smallest one (about five letters), the smallest one with a larger text, and the largest
/// one.
const ({double least, double large, double most}) _name = (least: 3, large: 4, most: 8);

/// A category whose name has a number.
final RegExp _number = RegExp(r'\p{N}', unicode: true);

/// The middle dot between two texts.
const String separator = ' \u00b7 ';

/// The layout of a plot for one width. Dispose it, because it has the measured texts.
class PlotLayout {
  /// Measures [model] in a box of [width]. The plot is higher when [minHeight] is higher than the usual height.
  PlotLayout({
    required this.model,
    required this.look,
    required this.width,
    double minHeight = 0,
    String? axisTitle,
    bool isPhone = false,
  }) {
    final geometry = look.geometry;
    final space = look.mono.space;
    final count = model.count;

    final labels = [
      for (final tick in model.scale.ticks) _text(model.axis(tick), look.axis, maxLines: 1, isValue: true),
    ];
    final axisWidth = highest(labels.map((t) => t.width)).ceilToDouble() + geometry.axisGap;

    // Each line has its name at its end. The legend replaces the names in a small width, and for two or more series of bars.
    final names = model.bars
        ? <TextPainter>[]
        : [for (final s in model.series) _text(s.label, look.name, maxWidth: geometry.labelMaxWidth)];
    final namesWidth = names.isEmpty ? 0.0 : highest(names.map((t) => t.width)).ceilToDouble();
    final showsNames = names.isNotEmpty && width - axisWidth - namesWidth >= geometry.plotMinWidth;
    final hasLegend = model.bars ? model.series.length > 1 : names.isNotEmpty && !showsNames;
    final view = math.max(width - axisWidth - (showsNames ? namesWidth : 0), 0.0);

    var top = 0.0;
    if (hasLegend) top = _layoutLegend() + space.x3;
    if (axisTitle != null && axisTitle.isNotEmpty) {
      final title = _text(axisTitle, look.axis, maxWidth: width);
      this.axisTitle = (text: title, rect: Offset(0, top) & title.size);
      top += title.height;
    }
    // The highest label of the value axis goes half of its height over the plot.
    final half = look.axisLine / 2;
    top += top > 0 ? math.max(geometry.axisGap, half) : math.max(half - geometry.framePadding, 0);
    if (model.projectedFrom < count) {
      projected = _text(model.texts.projected, look.axis, maxLines: 1, maxWidth: view);
      projectedTop = top;
      top += look.axisLine + geometry.axisGap;
    }

    inset = model.edge ? geometry.labelGap : 0;
    final bottom = _layoutCategories(view, isPhone: isPhone);
    height = math.max(top + geometry.plotHeight + bottom, minHeight);
    plot = Rect.fromLTRB(axisWidth, top, axisWidth + view, height - bottom);

    ticks = [
      for (final (i, label) in labels.indexed)
        (
          text: label,
          rect: Rect.fromLTWH(
            axisWidth - geometry.axisGap - label.width,
            plot.top + model.scale.positionOf(model.scale.ticks[i]) / 100 * plot.height - label.height / 2,
            label.width,
            label.height,
          ),
        ),
    ];
    this.names = showsNames ? names : const [];

    if (model.bars && count > 0) {
      final slot = contentWidth / count, beside = model.beside;
      // The gaps together have half of the slot or less. Thus each bar is visible.
      barGap = math.min(geometry.barGap, slot / 2 / (beside + 1));
      barWidth = math.min(geometry.barMaxWidth, (slot - barGap * (beside + 1)) / beside);
    }
    TextPainter goalOf(String between, {int? maxLines}) => _text(
      '${isolate(model.goal!.label)}$between${isolate(model.goal!.value)}',
      look.goal,
      maxWidth: view,
      maxLines: maxLines,
    );
    if (model.goal != null) goalText = goalOf(' ', maxLines: 1);
    if (model.lastActual case final index when index >= 0) {
      final value = model.text(model.series.first.values[index]!);
      lastText = _text(
        '${isolate(value)}$separator${isolate(model.categories[index].axis)}',
        look.last,
        maxWidth: view,
      );
    }
    var places = placesOf(this);
    if (goalText case final line? when line.didExceedMaxLines || places.cost >= crossedCost) {
      // With its value on a new line, the text of the goal is narrower, and it shows in full.
      goalText = goalOf('\n');
      final other = placesOf(this);
      if (other.cost < places.cost + (line.didExceedMaxLines ? crossedCost : 0)) {
        places = other;
      } else {
        goalText = line;
      }
    }
    goalRect = places.goal;
    lastRect = places.last;
  }

  /// The model.
  final ChartModel model;

  /// The look.
  final ChartLook look;

  /// The width of the box.
  final double width;

  /// The height of all parts.
  late final double height;

  /// The box of the plot. A plot with many bars is wider than this box, and it scrolls.
  late final Rect plot;

  /// The width of the marks. It is larger than the width of [plot] when the plot scrolls.
  late final double contentWidth;

  /// The space between the edges of the plot and the first and the last point.
  late final double inset;

  /// The width of a bar, and the gap between two bars.
  double barWidth = 0, barGap = 0;

  /// The labels of the value axis.
  late final List<PlacedText> ticks;

  /// The labels of the categories, from the start of the marks and from the bottom edge of the plot.
  final List<PlacedText> categories = [];

  /// The items of the legend: the place of the key, and the name.
  final List<({Rect key, PlacedText name, int slot})> legend = [];

  /// The title of the value axis.
  PlacedText? axisTitle;

  /// The label of the projected values, and its top edge.
  TextPainter? projected;

  /// The top edge of [projected].
  double projectedTop = 0;

  /// The names of the series at the ends of the lines. Empty when the legend has them.
  late final List<TextPainter> names;

  /// The text of the goal, and its place in [plot].
  TextPainter? goalText;

  /// The place of [goalText], from the start and the top edge of [plot].
  late final Rect? goalRect;

  /// The text of the last actual value.
  TextPainter? lastText;

  /// The place of [lastText], from the start and the top edge of [plot].
  late final Rect? lastRect;

  final List<TextPainter> _texts = [];

  /// The plot scrolls along the axis.
  bool get scrolls => contentWidth > plot.width + 0.01;

  /// The bars have no space for an outline at their two sides and a fill.
  bool get isThin => barWidth < smallest;

  /// The smallest size of a bar that has the space for a pattern.
  double get smallest => 2 * look.geometry.barOutline + 1;

  /// The space around the marks for the ring of the first and the last bar.
  double get margin => look.mono.space.x2;

  TextPainter _text(
    String data,
    TextStyle style, {
    double maxWidth = double.infinity,
    int? maxLines,
    bool isValue = false,
  }) {
    final text = look.text(data, style, maxWidth: maxWidth, maxLines: maxLines, isValue: isValue);
    _texts.add(text);
    return text;
  }

  /// Frees the texts.
  void dispose() {
    for (final text in _texts) {
      text.dispose();
    }
  }

  double _layoutLegend() {
    final geometry = look.geometry;
    final size = model.bars ? geometry.legendFillSize : geometry.legendKeySize;
    var x = 0.0, y = 0.0, line = 0.0;
    for (final s in model.series) {
      final name = _text(s.label, look.legend, maxWidth: width - size - geometry.legendKeyGap);
      final item = size + geometry.legendKeyGap + name.width;
      final height = math.max(name.height, size);
      if (x > 0 && x + item > width) {
        x = 0;
        y += line + look.mono.space.x1;
        line = 0;
      }
      legend.add((
        key: Rect.fromLTWH(x, y + (height - size) / 2, size, size),
        name: (text: name, rect: Offset(x + size + geometry.legendKeyGap, y + (height - name.height) / 2) & name.size),
        slot: s.slot,
      ));
      line = math.max(line, height);
      x += item + geometry.legendGap;
    }
    return y + line;
  }

  /// Puts the labels of the categories below the plot, and gives their height with the space above them.
  ///
  /// A name of a bar has two lines and a small width, or all its lines and a larger width. A user with a larger text reads
  /// each name in full. When the frame has no space for the names, the plot scrolls.
  double _layoutCategories(double view, {required bool isPhone}) {
    final geometry = look.geometry;
    final count = model.count;
    if (count == 0) {
      contentWidth = view;
      return geometry.axisGap + look.axisLine;
    }
    final texts = {for (final c in model.categories) c.axis};
    final all = look.text(texts.join('\n'), look.axis);
    final word = (all.minIntrinsicWidth + 0.5).ceilToDouble(), line = (all.maxIntrinsicWidth + 0.5).ceilToDouble();
    all.dispose();
    final isTime = model.isTime;
    // The user knows the names between two labels, as with dates.
    final isSequence = !isTime && model.categories.every((c) => _number.hasMatch(c.axis));
    final named = model.bars && !isTime && !isSequence ? count : 0;
    final isLarge = look.factor > 1.001;
    final em = look.scaler.scale(look.axis.fontSize!);
    final least = math.min(math.max(word, line / 2), (isLarge ? _name.large : _name.least) * em);
    final most = math.max(math.min(math.max(word, line / 3), _name.most * em), least);
    final slot = view < named * ((isLarge ? most : least) + geometry.barGap) ? most + geometry.barGap : 0.0;
    // Each bar is 2 px wide or more, and its gaps have the same width.
    contentWidth = model.bars ? math.max(view, count * math.max(model.beside * 2 * geometry.barMinWidth, slot)) : view;
    final isFull =
        !isTime && (isSequence || isLarge || slot > 0 || (named > 0 && view >= named * (most + geometry.barGap)));

    final track = contentWidth - 2 * inset;
    final distance = math.max(track, 0) / math.max(model.edge ? count - 1 : count, 1);
    final gap = isTime ? geometry.axisGap : geometry.barGap;
    final room = geometry.axisGap;
    final needed = isTime
        ? line
        : isSequence
        ? math.min(math.max(word, line / 2), _name.most * em)
        : least;
    // The visible part of a plot that scrolls has the usual number of labels.
    final share = contentWidth > 0 ? view / contentWidth : 1.0;
    var every = isTime ? math.max((count * share / (isPhone ? phoneLabels : usualLabels).most).ceil(), 1) : 1;
    // A label at an end of the axis stays inside the chart, thus it is nearer to the next label.
    double mostOf(int every) {
      final step = every * distance;
      final start = (model.edge ? inset : distance / 2) + room;
      final both = (count / every).ceil() == 2 ? (contentWidth + 2 * room - gap) / 2 : double.infinity;
      return [step - gap, (start + step - gap) / 1.5, both].reduce(math.min);
    }

    var limit = double.infinity;
    if (named == 0) {
      while (every < count && mostOf(every) < needed) {
        every += 1;
      }
      limit = every < count ? mostOf(every) : contentWidth + 2 * room;
    }
    var height = 0.0;
    for (var i = 0; i < count; i += every) {
      final text = isTime
          ? _text(model.categories[i].axis, look.axis, maxLines: 1)
          : _nameText(
              model.categories[i].axis,
              math.min(every * contentWidth / count - geometry.barGap, limit),
              isFull: isFull,
            );
      final left = math.max(-room, math.min(xOf(i) - text.width / 2, contentWidth + room - text.width));
      categories.add((text: text, rect: Offset(left, geometry.axisGap) & text.size));
      height = math.max(height, text.height);
    }
    return geometry.axisGap + height;
  }

  /// The name below a bar: all its lines, or two lines. A word that is wider than the space ends with an ellipsis, thus no
  /// word goes on in the second line.
  TextPainter _nameText(String name, double maxWidth, {required bool isFull}) {
    // Only a text with no limit of its width tells the width of its longest word.
    final free = look.text(name, look.axis);
    final hasLongWord = free.minIntrinsicWidth > maxWidth;
    free.dispose();
    final maxLines = isFull
        ? null
        : hasLongWord
        ? 1
        : 2;
    final text = look.text(name, look.axis, maxWidth: maxWidth, maxLines: maxLines, center: true);
    _texts.add(text);
    return text;
  }

  /// The place of a category from the start of the marks.
  double xOf(int index) => inset + model.x(index) * (contentWidth - 2 * inset);

  /// The distance of two categories.
  double get distance =>
      math.max(contentWidth - 2 * inset, 0) / math.max(model.edge ? model.count - 1 : model.count, 1);

  /// The line has no marker at each point: it has more than eight categories, or its points are too near to each other.
  bool get isDense => model.count > 8 || distance < 2 * (look.geometry.markerSize + look.geometry.markerRing);

  /// The column of a bar in the full height of the plot, from the start of the marks.
  Rect columnOf(PointAt at) {
    final beside = model.beside;
    final group = beside * barWidth + (beside - 1) * barGap;
    final left = xOf(at.index) - group / 2 + (model.stacked ? 0 : at.series) * (barWidth + barGap);
    return Rect.fromLTWH(left, 0, barWidth, plot.height);
  }

  /// The target of a point for a screen reader and for the pointer, from the start of the marks and the top edge of the
  /// plot.
  Rect targetOf(PointAt at) {
    if (model.stacked) {
      final column = columnOf(at), part = model.ends![at.series][at.index];
      final (from, to) = (part.from / 100 * plot.height, part.to / 100 * plot.height);
      return Rect.fromLTRB(column.left, math.min(from, to), column.right, math.max(from, to));
    }
    if (model.bars) return columnOf(at);
    final y = model.positions.series[at.series][at.index]! / 100 * plot.height;
    return Rect.fromCircle(center: Offset(xOf(at.index), y), radius: look.mono.size.targetMin / 2);
  }

  /// The places of the names at the ends of the lines for [positions]. The names that would overlap move apart. Null: the
  /// series has no value.
  List<({Offset end, double y, bool moved})?> namesAt(Positions positions) {
    if (names.isEmpty) return const [];
    final px = plot.height / 100;
    final ends = [
      for (final (s, series) in model.series.indexed)
        if (lastIndexOf(series.values) case final index when index >= 0)
          (index: index, y: positions.series[s][index]! * px)
        else
          null,
    ];
    final centers = spread(
      [for (final end in ends) end?.y ?? positions.base * px],
      [for (final name in names) name.height],
      plot.height,
    );
    return [
      for (final (s, end) in ends.indexed)
        if (end == null)
          null
        else
          (
            end: Offset(xOf(end.index), end.y),
            y: centers[s],
            // The end of a line is far from its name when the last values are missing, and with one category only.
            moved: end.index < model.count - 1 || model.count == 1 || (centers[s] - end.y).abs() > 1,
          ),
    ];
  }

  /// The place of the label of the projected values in [plot], for a plot that scrolled by [start]. It is at the center of
  /// the projected values that show. Null: none of them shows.
  Rect? projectedAt(double start) {
    final label = projected;
    if (label == null) return null;
    final from = model.projectedFrom;
    final first = model.bars ? from * contentWidth / model.count : xOf(math.max(from - 1, 0));
    final last = model.bars ? contentWidth : xOf(model.count - 1);
    final low = math.max(first - start, 0.0), high = math.min(last - start, plot.width);
    if (model.bars && high + margin <= low) return null;
    final double left = model.bars
        ? math.min(math.max(low, (low + high - label.width) / 2), high - label.width)
        : ((first + last - label.width) / 2).clamp(0.0, math.max(plot.width - label.width, 0.0));
    return Rect.fromLTWH(left, projectedTop, label.width, label.height);
  }
}
