import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/charts.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/chart/chart_layout.dart';
import 'package:monorithm_ui/src/components/chart/chart_model.dart';
import 'package:monorithm_ui/src/components/chart/chart_painter.dart';
import 'package:monorithm_ui/src/components/chart/chart_value_label.dart';

import '../../common/mono_tester.dart';

const bus = MonoChartSeries(
  label: 'Bus',
  values: [32000, 34000, 33000, 38000, 41000, 44000, 43000, 47000, 48000, 56000],
);
const train = MonoChartSeries(
  label: 'Train',
  values: [21000, 20000, 24000, 23000, 27000, 26000, 31000, 30000, 34000, 33000],
);
const storage = [
  MonoChartSeries(label: 'Photos', values: [18, 21, 24, 26, 31, 34]),
  MonoChartSeries(label: 'Videos', values: [10, 13, 19, 28, 30, 38]),
  MonoChartSeries(label: 'Music', values: [8, 8, 9, 9, 10, 10]),
];
const refunds = [
  MonoChartSeries(label: 'Shop', values: [1200, 1500, 900, 1700, null, 1900]),
  MonoChartSeries(label: 'Services', values: [400, 0, 600, 500, null, 700]),
  MonoChartSeries(label: 'Refunds', values: [-200, -450, -100, -300, null, -250]),
];

List<DateTime> months(int count) => [for (var i = 1; i <= count; i++) DateTime(2026, i)];
List<DateTime> days(int count) => [for (var i = 1; i <= count; i++) DateTime(2026, 9, i)];

/// The first [count] values of each series.
List<MonoChartSeries> firstOf(List<MonoChartSeries> series, int count) => series.every((s) => s.values.length <= count)
    ? series
    : [for (final s in series) MonoChartSeries(id: s.id, label: s.label, values: s.values.take(count).toList())];

/// Series with the names A, B, C, and so on.
List<MonoChartSeries> letters(int count, {int length = 3}) => [
  for (var s = 0; s < count; s++)
    MonoChartSeries(label: String.fromCharCode(65 + s), values: [for (var i = 0; i < length; i++) 10.0 * (s + 1) + i]),
];

MonoChart trips({
  Key? key,
  MonoChartVariant variant = MonoChartVariant.line,
  List<MonoChartSeries> series = const [bus, train],
  MonoChartCategories? categories,
  int count = 10,
  String title = 'Trips by month',
  int headingLevel = 2,
  Widget? info,
  String? summary,
  String? unit = 'trips',
  int? projectedFrom,
  MonoChartGoal? goal,
  MonoChartFormat? format,
  MonoChartAxisStart axisStart = MonoChartAxisStart.zero,
  double Function(List<double> values)? otherValue,
  MonoChartView? view,
  MonoChartView initialView = MonoChartView.chart,
  ValueChanged<MonoChartView>? onViewChanged,
  MonoChartPoint? selected,
  MonoChartPoint? initialSelected,
  ValueChanged<MonoChartPoint?>? onSelectedChanged,
  MonoChartState state = MonoChartState.ready,
  VoidCallback? onRetry,
  Widget? action,
  MonoChartMessages? messages,
  FocusNode? focusNode,
}) => MonoChart(
  key: key,
  title: title,
  headingLevel: headingLevel,
  info: info,
  summary: summary,
  variant: variant,
  categories: categories ?? MonoChartCategories.dates(months(count)),
  categoryLabel: 'Month',
  valueLabel: 'Trips',
  unit: unit,
  series: firstOf(series, categories?.length ?? count),
  projectedFrom: projectedFrom,
  goal: goal,
  format: format,
  axisStart: axisStart,
  otherValue: otherValue,
  view: view,
  initialView: initialView,
  onViewChanged: onViewChanged,
  selected: selected,
  initialSelected: initialSelected,
  onSelectedChanged: onSelectedChanged,
  state: state,
  onRetry: onRetry,
  action: action,
  messages: messages,
  focusNode: focusNode,
);

MonoChart stacks({
  List<MonoChartSeries> series = storage,
  MonoChartPoint? initialSelected,
  int? projectedFrom,
  MonoChartView initialView = MonoChartView.chart,
  String? unit = 'GB',
  int count = 6,
}) => trips(
  variant: MonoChartVariant.stackedBar,
  series: series,
  count: count,
  unit: unit,
  initialSelected: initialSelected,
  initialView: initialView,
  projectedFrom: projectedFrom,
);

/// True when a line of the values goes through [box], a place in the plot.
bool isCrossed(PlotLayout layout, Rect box) {
  for (final ys in layout.model.positions.series) {
    for (var i = 1; i < ys.length; i++) {
      final (a, b) = (ys[i - 1], ys[i]);
      if (a == null || b == null) continue;
      final (start, end) = (layout.xOf(i - 1), layout.xOf(i));
      final from = math.max(start, box.left), to = math.min(end, box.right);
      if (from >= to) continue;
      double y(double x) => (a + (b - a) * (x - start) / (end - start)) / 100 * layout.plot.height;
      if (math.max(y(from), y(to)) > box.top && math.min(y(from), y(to)) < box.bottom) return true;
    }
  }
  return false;
}

/// The label, the value, and the hint of a text without the marks for the direction.
String plain(String text) => text.replaceAll(RegExp('[\u2066-\u2069\u200e\u200f]'), '');

/// The places of [parts] in [text]. Each part comes after the part before it.
List<Rect> placesIn(String text, List<String> parts, List<TextBox> Function(TextSelection selection) boxesFor) {
  var from = 0;
  return [
    for (final part in parts)
      () {
        final start = text.indexOf(part, from);
        from = start + part.length;
        return boxesFor(TextSelection(baseOffset: start, extentOffset: from)).first.toRect();
      }(),
  ];
}

final Finder plotFinder = find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is MarksPainter);
final Finder labelFinder = find.byType(ValueLabel);

/// A button of the view switch. The switch has one more text that does not show and that keeps the width.
Finder viewButton(String name) => find.text(name).last;

extension ChartTester on WidgetTester {
  /// Shows a chart in a page that scrolls, with some space around it.
  Future<List<MonoMomentEvent>> pumpChart(
    Widget chart, {
    Around around = const Around(),
    double? width,
    bool settle = true,
    List<MonoMomentEvent>? moments,
  }) => pumpMono(
    SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(width: width ?? around.size.width - 32, child: chart),
        ),
      ),
    ),
    around: around,
    alignment: null,
    settle: settle,
    moments: moments,
  );

  MarksPainter get marks => widget<CustomPaint>(plotFinder).painter! as MarksPainter;

  PlotLayout get plot => marks.layout;

  TextsPainter get texts =>
      widgetList<CustomPaint>(find.byType(CustomPaint)).map((paint) => paint.painter).whereType<TextsPainter>().single;

  /// A place on the screen from a place in the plot, from the start of the marks.
  Offset placeOf(Offset place) {
    final layout = plot;
    final x = layout.look.isRtl ? layout.contentWidth - place.dx : place.dx;
    return renderObject<RenderBox>(plotFinder).localToGlobal(Offset(x + layout.margin, place.dy + layout.margin));
  }

  /// The place of a point on the screen.
  Offset pointAt(int series, int index) => placeOf(plot.targetOf((series: series, index: index)).center);

  /// The point with the focus, as in "1:4".
  String? get focusedPoint => _name(marks.state.focused);

  /// The point with the value label.
  String? get activePoint => _name(marks.state.active);

  String? _name(PointAt? at) => at == null ? null : '${at.series}:${at.index}';

  /// The lines of the value label.
  List<String> get valueLabel => [
    for (final text in widgetList<Text>(find.descendant(of: labelFinder, matching: find.byType(Text))))
      plain(text.data ?? text.textSpan!.toPlainText()),
  ];

  /// The box of the value label.
  Rect get valueLabelRect => getRect(find.descendant(of: labelFinder, matching: find.byType(DecoratedBox)).first);

  Future<void> type(LogicalKeyboardKey key) async {
    await sendKeyEvent(key);
    await pump();
  }

  /// The places on the screen of the parts of a text, one after the other.
  List<Rect> partsOf(String text, List<String> parts) {
    final box = renderObjectList<RenderParagraph>(find.byType(RichText))
        .firstWhere((box) => plain(box.text.toPlainText(includeSemanticsLabels: false)).contains(text));
    return placesIn(
      box.text.toPlainText(includeSemanticsLabels: false),
      parts,
      box.getBoxesForSelection,
    ).map((rect) => rect.shift(box.localToGlobal(Offset.zero))).toList();
  }

  /// The node of the point whose name starts with [name].
  SemanticsNode pointNode(String name) =>
      find.semantics.byPredicate((node) => plain(node.label).startsWith(name)).evaluate().single;

  /// An action of a screen reader.
  Future<void> act(SemanticsNode node, SemanticsAction action) async {
    binding.performSemanticsAction(SemanticsActionEvent(type: action, viewId: view.viewId, nodeId: node.id));
    await pumpAndSettle();
  }

  /// The message of the live region of the app.
  String get announced => [
    for (final node in find.semantics.byPredicate((_) => true).evaluate())
      if (node.getSemanticsData() case final data when data.flagsCollection.isLiveRegion) plain(data.label),
  ].join();

  /// What a screen reader reads, without the marks for the direction.
  List<String> get heard => [for (final text in spoken()) plain(text)];
}
