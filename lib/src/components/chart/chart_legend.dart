// The names of the series: at the ends of the lines, or in a legend. The legend is above the plot, or in the header of a card.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/spoken.dart';
import 'chart_data.dart';
import 'chart_look.dart';
import 'chart_marks.dart';
import 'chart_model.dart';

/// The texts at the two sides of a plot: the labels of its value axis, and the names of the lines at their ends. Dispose it,
/// because it has the measured texts.
class SideTexts {
  /// Measures the texts of [model].
  SideTexts(this._model, this._look)
    : axis = [
        for (final tick in _model.scale.ticks) _look.text(_model.axis(tick), _look.axis, maxLines: 1, isValue: true),
      ],
      names = [
        if (!_model.bars)
          for (final s in _model.series) _look.text(s.label, _look.name, maxWidth: _look.geometry.labelMaxWidth),
      ];

  final ChartModel _model;
  final ChartLook _look;

  /// The labels of the value axis.
  final List<TextPainter> axis;

  /// The names of the lines. Bars have none.
  final List<TextPainter> names;

  static double _widest(List<TextPainter> texts) =>
      texts.isEmpty ? 0 : highest(texts.map((text) => text.width)).ceilToDouble();

  /// The width of the value axis, with the space next to it.
  late final double axisWidth = _widest(axis) + _look.geometry.axisGap;

  /// The width of the names.
  late final double namesWidth = _widest(names);

  /// True when a legend has the names of the series in a plot of [width]: for two or more series of bars, and for lines whose
  /// names have no space at their ends.
  bool needsLegend(double width) => _model.bars
      ? _model.series.length > 1
      : names.isNotEmpty && width - axisWidth - namesWidth < _look.geometry.plotMinWidth;

  /// Frees the texts.
  void dispose() {
    for (final text in [...axis, ...names]) {
      text.dispose();
    }
  }
}

/// A series in a legend: the place of its key, and its name.
typedef LegendItem = ({Rect key, PlacedText name, int slot});

/// The layout of a legend: the key and the name of each series, on one line or more. Dispose it, because it has the measured
/// texts.
class LegendLayout {
  /// Measures the names of [_model] in a box of [width].
  LegendLayout(this._model, this._look, double width) {
    final geometry = _look.geometry;
    final key = _model.bars ? geometry.legendFillSize : geometry.legendKeySize;
    var x = 0.0, y = 0.0, line = 0.0, widest = 0.0;
    for (final s in _model.series) {
      final name = _look.text(s.label, _look.legend, maxWidth: width - key - geometry.legendKeyGap);
      final item = key + geometry.legendKeyGap + name.width;
      final height = math.max(name.height, key);
      if (x > 0 && x + item > width) {
        x = 0;
        y += line + _look.mono.space.x1;
        line = 0;
      }
      items.add((
        key: Rect.fromLTWH(x, y + (height - key) / 2, key, key),
        name: (text: name, rect: Offset(x + key + geometry.legendKeyGap, y + (height - name.height) / 2) & name.size),
        slot: s.slot,
      ));
      line = math.max(line, height);
      widest = math.max(widest, x + item);
      x += item + geometry.legendGap;
    }
    size = Size(widest, y + line);
  }

  final ChartModel _model;
  final ChartLook _look;

  /// The series.
  final List<LegendItem> items = [];

  /// The size of all lines.
  late final Size size;

  /// Draws the series. A line has its marker, and bars have their fill.
  void paint(Canvas canvas, Mirror mirror) {
    for (final item in items) {
      final key = mirror.rect(item.key);
      if (_model.bars) {
        drawFill(canvas, _look, RRect.fromRectAndRadius(key, Radius.circular(_look.mono.radius.xs)), item.slot);
      } else {
        drawMarker(canvas, _look, key.center, key.width, item.slot);
      }
      mirror.draw(canvas, item.name);
    }
  }

  /// Frees the texts.
  void dispose() {
    for (final item in items) {
      item.name.text.dispose();
    }
  }
}

/// The name of a legend for a screen reader.
String legendLabel(BuildContext context, ChartModel model) =>
    joinSpoken(context, [model.texts.legend, for (final s in model.series) s.label])!;

/// The legend in the header of a card. It has no size while the lines have the names of the series at their ends.
class HeaderLegend extends LeafRenderObjectWidget {
  /// Makes the legend of [model].
  const HeaderLegend({super.key, required this.model, required this.visible, required this.plotWidth});

  /// The model.
  final ChartModel model;

  /// False keeps the place of the legend while the marks do not show. Thus the parts below it do not move.
  final bool visible;

  /// The width of the plot for a width of the header.
  final double Function(double width) plotWidth;

  @override
  RenderHeaderLegend createRenderObject(BuildContext context) => _update(RenderHeaderLegend(), context);

  @override
  void updateRenderObject(BuildContext context, RenderHeaderLegend renderObject) => _update(renderObject, context);

  RenderHeaderLegend _update(RenderHeaderLegend box, BuildContext context) => box
    .._widget = this
    .._look = ChartLook.of(context)
    .._label = legendLabel(context, model)
    ..markNeedsLayout()
    ..markNeedsSemanticsUpdate();
}

/// The box of a [HeaderLegend].
class RenderHeaderLegend extends RenderBox {
  late HeaderLegend _widget;
  late ChartLook _look;
  late String _label;
  LegendLayout? _legend;

  /// The series that show.
  List<LegendItem> get items => _widget.visible ? _legend?.items ?? const [] : const [];

  LegendLayout? _measure(double width) {
    final texts = SideTexts(_widget.model, _look);
    final isNecessary = texts.needsLegend(_widget.plotWidth(width));
    texts.dispose();
    return isNecessary ? LegendLayout(_widget.model, _look, width) : null;
  }

  @override
  void performLayout() {
    _legend?.dispose();
    _legend = _measure(constraints.maxWidth);
    size = constraints.constrain(_legend?.size ?? Size.zero);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final legend = _measure(constraints.maxWidth)?..dispose();
    return constraints.constrain(legend?.size ?? Size.zero);
  }

  @override
  double computeMaxIntrinsicWidth(double height) => getDryLayout(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) => getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => getMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (items.isEmpty) return;
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _legend!.paint(context.canvas, Mirror(_look, size.width));
    context.canvas.restore();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (items.isEmpty) return;
    config
      ..isSemanticBoundary = true
      ..label = _label
      ..textDirection = _look.direction;
  }

  @override
  void dispose() {
    _legend?.dispose();
    super.dispose();
  }
}
