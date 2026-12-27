// What a screen reader gets from the plot: a button for each point, or one adjustable element for each series when the plot has
// many points. Each of them has its own render object, thus the plot and the page scroll until it shows.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'chart_layout.dart';
import 'chart_model.dart';
import 'chart_painter.dart';
import 'chart_points.dart';

/// The largest number of points that are buttons. The user goes through each of them on the way past the chart.
const int maxPointNodes = 60;

/// One button for each point, at its place in the marks.
class PointNodes extends StatelessWidget {
  /// Makes the buttons of the points of [layout].
  const PointNodes({super.key, required this.layout, required this.state, required this.onPressed});

  /// The layout.
  final PlotLayout layout;

  /// The active point, the selected point, and the point with the focus.
  final PointState state;

  /// A press on a point.
  final ValueChanged<PointAt> onPressed;

  @override
  Widget build(BuildContext context) {
    final model = layout.model;
    return Stack(
      children: [
        for (final (order, at) in model.points.indexed)
          Positioned.fromRect(
            key: ValueKey(at),
            rect: _visible(MarksPainter.targetIn(layout, at)),
            child: Semantics(
              container: true,
              button: true,
              enabled: true,
              label: model.nameOf(at),
              // The value label tells the change and the total. They are the description of the active point.
              hint: at == state.active ? model.descriptionOf(at) : null,
              selected: at == state.selected,
              focused: at == state.focused,
              sortKey: OrdinalSortKey(order.toDouble()),
              onTap: () => onPressed(at),
            ),
          ),
      ],
    );
  }

  /// A part with the value zero has no height. A screen reader does not find a point with an empty box.
  static Rect _visible(Rect target) =>
      target.height >= 1 ? target : Rect.fromCenter(center: target.center, width: target.width, height: 1);
}

/// One adjustable element for each series. Its value tells the point.
///
/// The elements are one below the other in the plot, thus a finger finds each of them.
class SeriesNodes extends StatelessWidget {
  /// Makes the elements of the series of [model].
  const SeriesNodes({
    super.key,
    required this.model,
    required this.state,
    required this.pointOf,
    required this.onMoved,
    required this.onPressed,
  });

  /// The model.
  final ChartModel model;

  /// The active point, the selected point, and the point with the focus.
  final PointState state;

  /// The point of a series that its element tells. Null: the series has no value.
  final PointAt? Function(int series) pointOf;

  /// A move to the next or to the previous point.
  final ValueChanged<PointAt> onMoved;

  /// A press on a point.
  final ValueChanged<PointAt> onPressed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, series) in model.series.indexed)
        if (pointOf(index) case final at?) Expanded(child: _nodeOf(series.label, at)),
    ],
  );

  Widget _nodeOf(String name, PointAt at) {
    final before = pointAfter(model, at, -1), after = pointAfter(model, at, 1);
    return Semantics(
      container: true,
      slider: true,
      label: name,
      value: model.placeOf(at),
      hint: at == state.active ? model.descriptionOf(at) : null,
      selected: at == state.selected,
      focused: at == state.focused,
      increasedValue: after == null ? null : model.placeOf(after),
      decreasedValue: before == null ? null : model.placeOf(before),
      onIncrease: after == null ? null : () => onMoved(after),
      onDecrease: before == null ? null : () => onMoved(before),
      onTap: () => onPressed(at),
    );
  }
}
