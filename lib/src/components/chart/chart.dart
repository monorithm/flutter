import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/group_name.dart';
import '../../base/last_input.dart';
import '../../base/message_line.dart';
import '../../base/tells_when_shown.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../card/card_parts.dart';
import '../card/card_scope.dart';
import 'chart_boxes.dart';
import 'chart_data.dart';
import 'chart_format.dart';
import 'chart_legend.dart';
import 'chart_model.dart';
import 'chart_plot.dart';
import 'chart_table.dart';
import 'chart_text.dart';
import 'chart_view_switch.dart';

export '../../base/chart_sparkline.dart' show MonoChartSparkline;
export 'chart_data.dart' show MonoChartCategories, MonoChartGoal, MonoChartSeries;
export 'chart_format.dart' show MonoChartFormat;
export 'chart_model.dart' show MonoChartVariant;
export 'chart_share.dart' show MonoChartPart, MonoChartShare;
export 'chart_text.dart' show MonoChartMessages;

/// The view of a [MonoChart].
enum MonoChartView {
  /// The marks.
  chart,

  /// The exact values.
  table,

  /// The two at the same time: side by side, or the table below the chart. The view switch then does not show.
  both,
}

/// The state of the data of a [MonoChart].
enum MonoChartState {
  /// The data is there.
  ready,

  /// The data is not there yet.
  loading,

  /// The data did not load.
  error,
}

/// The start of the value axis of a line. Bars and an area always start at zero.
enum MonoChartAxisStart {
  /// The axis starts at zero.
  zero,

  /// The axis starts near the lowest value.
  data,
}

/// A point of a [MonoChart]: its series, and the index of its category.
@immutable
class MonoChartPoint {
  /// The point of the series with the id or the name [series].
  const MonoChartPoint({required String this.series, required this.index});

  /// The point of Other, the group of the sixth and later series.
  const MonoChartPoint.other({required this.index}) : series = null;

  /// No point: the app selects nothing.
  static const MonoChartPoint none = MonoChartPoint.other(index: -1);

  /// The id of the series, or its name when it has no id. Null is the group Other. A series in this group selects nothing.
  final String? series;

  /// The index of the category.
  final int index;

  @override
  bool operator ==(Object other) => other is MonoChartPoint && other.series == series && other.index == index;

  @override
  int get hashCode => Object.hash(series, index);

  @override
  String toString() => this == none ? 'MonoChartPoint.none' : 'MonoChartPoint($series, $index)';
}

/// A chart of lines, bars, stacked bars, or an area, with a summary and a table of the same data.
///
/// The chart has the full width of its parent, and it is as high as its content. When its parent makes it higher, the plot
/// uses the additional height. Thus two charts in one row have the same height in an [IntrinsicHeight].
///
/// The plot is never lower than 300 px. Put the chart in a page that scrolls: a box that is too low does not make the chart
/// smaller. A debug build shows an overflow there.
///
/// ```dart
/// MonoChart(
///   title: 'Trips by month, 2026',
///   categories: MonoChartCategories.dates([for (var i = 1; i <= 4; i++) DateTime(2026, i)]),
///   categoryLabel: 'Month',
///   unit: 'trips',
///   series: [
///     MonoChartSeries(label: 'Bus', values: [32000, 34000, 33000, 38000]),
///     MonoChartSeries(label: 'Train', values: [21000, 20000, null, 23000]),
///   ],
/// )
/// ```
///
/// In a `MonoCard`, the card is the frame: the chart draws no frame of its own. It gives the card its header, with the
/// [title], the [info] icon, and the legend on one line. Thus the card needs no `MonoCardHeader`:
///
/// ```dart
/// MonoCard(
///   children: [
///     MonoChart(
///       title: 'Orders by week',
///       headingLevel: 3,
///       info: MonoIconButton(
///         label: 'About this chart',
///         icon: const MonoIcon(MonoIcons.info),
///         onPressed: openHelp,
///       ),
///       variant: MonoChartVariant.bar,
///       categories: weeks,
///       categoryLabel: 'Week',
///       series: orders,
///     ),
///   ],
/// )
/// ```
class MonoChart extends StatefulWidget {
  /// Makes a chart.
  const MonoChart({
    super.key,
    this.variant = MonoChartVariant.line,
    required this.title,
    this.headingLevel = 2,
    this.info,
    this.summary,
    required this.categories,
    required this.categoryLabel,
    required this.series,
    this.projectedFrom,
    this.goal,
    this.valueLabel,
    this.unit,
    this.format,
    this.axisFormat,
    this.axisStart = MonoChartAxisStart.zero,
    this.otherValue,
    this.view,
    this.initialView = MonoChartView.chart,
    this.onViewChanged,
    this.selected,
    this.initialSelected,
    this.onSelectedChanged,
    this.state = MonoChartState.ready,
    this.onRetry,
    this.action,
    this.messages,
    this.locale,
    this.focusNode,
    this.autofocus = false,
  }) : assert(headingLevel >= 1 && headingLevel <= 6, 'The level of a heading is from 1 to 6');

  /// The form of the marks.
  final MonoChartVariant variant;

  /// The name of the chart: what it shows, and the period.
  final String title;

  /// The level of the title in the page, from 1 to 6.
  final int headingLevel;

  /// An icon after the title that tells what the chart shows, for example a `MonoIconButton`. A chart in a card has it.
  final Widget? info;

  /// One to three sentences: the highest value, the lowest value, and for dates also the trend. The default comes from the
  /// data. Give a text when a different fact is more important.
  final String? summary;

  /// The categories: names, or dates in the order of time.
  final MonoChartCategories categories;

  /// The name of the categories, for example "Month". It is the header of the first column of the table.
  final String categoryLabel;

  /// The series. The first five have a color. The sixth and later series go into Other, thus give the most important series
  /// first. Each series has a different name, or a different id.
  final List<MonoChartSeries> series;

  /// The index of the first projected category. This category and the later ones are projected.
  final int? projectedFrom;

  /// A goal or a limit: a line at this value.
  final MonoChartGoal? goal;

  /// The title of the value axis with the unit, for example "Revenue (EUR)". The default is [unit].
  final String? valueLabel;

  /// The unit after a value in the name of a point, for example "trips". For a unit with a singular form or a different
  /// order, give the text `value` in [messages].
  final String? unit;

  /// The format of the values. The default is a number.
  final MonoChartFormat? format;

  /// The format of the labels of the value axis. The default has no unit and no currency.
  final MonoChartFormat? axisFormat;

  /// The start of the value axis of a line.
  final MonoChartAxisStart axisStart;

  /// The value of Other from the values of its series. The default is their sum. For a rate, give a different function.
  final double Function(List<double> values)? otherValue;

  /// The view that the app sets. Null: the chart keeps its own view.
  final MonoChartView? view;

  /// The first view, when [view] is null.
  final MonoChartView initialView;

  /// Tells the view that the user selected: the chart or the table, never [MonoChartView.both].
  final ValueChanged<MonoChartView>? onViewChanged;

  /// The selected point that the app sets, or [MonoChartPoint.none]. Null: the chart keeps its own selection.
  final MonoChartPoint? selected;

  /// The first selected point, when [selected] is null.
  final MonoChartPoint? initialSelected;

  /// Tells the point that the user selected. A press on the selected point gives null.
  final ValueChanged<MonoChartPoint?>? onSelectedChanged;

  /// The state of the data.
  final MonoChartState state;

  /// Loads the data again. The message of an error then has a button.
  final VoidCallback? onRetry;

  /// One action below the text of a chart with no data or of an error. It replaces the button of [onRetry].
  final Widget? action;

  /// The texts of the app.
  final MonoChartMessages? messages;

  /// The locale of the numbers and of the dates. The default is the locale of the app.
  final Locale? locale;

  /// The focus of the plot.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  State<MonoChart> createState() => _MonoChartState();
}

class _MonoChartState extends State<MonoChart> with AutomaticKeepAliveClientMixin, TellsWhenShown {
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode(debugLabel: 'chart'));
  bool _isFocused = false;

  /// The content of the frame, and its last height. The frame keeps this height during a load.
  final GlobalKey _content = GlobalKey();
  double _keptHeight = 0;

  /// The plot next to its table.
  final GlobalKey _both = GlobalKey();

  final PlotMemory _memory = PlotMemory();
  PageStorageBucket? _storage;
  late MonoChartView _view = widget.initialView;
  late MonoChartPoint? _selected = widget.initialSelected;
  ChartModel? _model;

  /// The data of [_model]. The app can change its own lists in place.
  ChartData? _data;

  MonoChartView get _shownView => widget.view ?? _view;

  // A lazy list does not remove the chart with the focus, or with a choice of the user, when it scrolls away.
  @override
  bool get wantKeepAlive => _isFocused || _view != widget.initialView || _selected != widget.initialSelected;

  /// The place in the storage of the page. It tells that the marks started from the baseline.
  Object get _entrance => ('chart entrance', widget.title);

  @override
  void initState() {
    super.initState();
    // The feedback is above the chart: it is ready after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.state == MonoChartState.error) whenShown(_tellState);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _model = null;
    _storage = PageStorage.maybeOf(context);
    if (_storage?.readState(context, identifier: _entrance) == true) _memory.hasEntered = true;
  }

  @override
  void didUpdateWidget(MonoChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final node = oldWidget.focusNode ?? _ownNode;
    if (node != _node && (node?.hasFocus ?? false)) _node.requestFocus();
    if (!_hasSameData(oldWidget)) _model = null;
    if (oldWidget.state == widget.state) return;
    if (oldWidget.state == MonoChartState.ready) {
      final box = _content.currentContext?.findRenderObject();
      if (box is RenderBox && box.hasSize) _keptHeight = box.size.height;
    }
    // The control with the focus goes away, for example the button of the message. The focus stays in the chart.
    final focused = FocusManager.instance.primaryFocus;
    final content = _content.currentContext;
    if (focused != null && focused != _node && content != null && _isBelow(content, focused.context)) {
      _node.requestFocus();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) whenShown(_tellState);
    });
  }

  @override
  void deactivate() {
    // The entrance occurs one time, also when a list removes the chart and makes it again.
    if (_memory.hasEntered) _storage?.writeState(context, true, identifier: _entrance);
    super.deactivate();
  }

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  static bool _isBelow(BuildContext content, BuildContext? child) {
    var result = false;
    child?.visitAncestorElements((element) {
      result = element == content;
      return !result;
    });
    return result;
  }

  bool _hasSameData(MonoChart old) =>
      old.variant == widget.variant &&
      (_data?.isSame(widget.categories, widget.series) ?? false) &&
      old.projectedFrom == widget.projectedFrom &&
      identical(old.goal, widget.goal) &&
      old.unit == widget.unit &&
      old.format == widget.format &&
      old.axisFormat == widget.axisFormat &&
      old.axisStart == widget.axisStart &&
      old.otherValue == widget.otherValue &&
      identical(old.messages, widget.messages) &&
      old.locale == widget.locale;

  bool _isCorrect() {
    final MonoChart(:title, :categories) = widget;
    final ids = <String>{};
    for (final MonoChartSeries(:label, :id, :values) in widget.series) {
      assert(
        ids.add(id ?? label),
        'Two series of the chart "$title" have the name or the id "${id ?? label}". Give each series a different one.',
      );
      assert(
        values.length <= categories.length,
        'The series "$label" of the chart "$title" has ${values.length} values for ${categories.length} categories.',
      );
    }
    return true;
  }

  ChartTexts get _texts => ChartTexts(MonoLocalizations.of(context), widget.messages);

  /// One moment and one message for each load that fails. A change of the data is never told.
  void _tellState() {
    if (widget.state == MonoChartState.loading) announce(context, _texts.loading);
    if (widget.state != MonoChartState.error) return;
    emitMoment(context, MonoMoment.error, source: 'chart');
    announce(context, _texts.words.commonJoin(_texts.error, _texts.errorHelp));
  }

  void _changeView(MonoChartView view) {
    if (view == _shownView) return;
    setState(() => _view = view);
    updateKeepAlive();
    emitMoment(context, MonoMoment.select, source: 'chart');
    widget.onViewChanged?.call(view);
  }

  /// The selected point on the plot.
  PointAt? _selectedIn(ChartModel model) {
    final point = widget.selected ?? _selected;
    if (point == null || point.index < 0 || point.index >= model.count) return null;
    final series = model.series.indexWhere((s) => s.id == point.series);
    return series < 0 ? null : (series: series, index: point.index);
  }

  void _select(PointAt at) {
    final model = _model!;
    final id = model.series[at.series].id;
    final next = at == _selectedIn(model)
        ? null
        : id == null
        ? MonoChartPoint.other(index: at.index)
        : MonoChartPoint(series: id, index: at.index);
    setState(() => _selected = next);
    updateKeepAlive();
    widget.onSelectedChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    assert(_isCorrect(), 'The check tells the cause.');
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    final texts = _texts;
    final isPhone = MonoWindow.of(context).layout == MonoLayout.phone;
    if (_model == null) _data = ChartData(widget.categories, widget.series);
    final model = _model ??= ChartModel(
      variant: widget.variant,
      categories: _data!.categories,
      series: _data!.series,
      texts: texts,
      formats: MonoFormats.of(context, locale: widget.locale),
      projectedFrom: widget.projectedFrom,
      goal: widget.goal,
      unit: widget.unit,
      format: widget.format,
      axisFormat: widget.axisFormat,
      startsAtZero: widget.axisStart == MonoChartAxisStart.zero,
      otherValue: widget.otherValue,
      labels: isPhone ? phoneLabels : usualLabels,
    );
    final isLoading = widget.state == MonoChartState.loading;
    final hasData = widget.state == MonoChartState.ready && !model.isEmpty;
    final summary = widget.summary ?? model.summary;
    final view = _shownView;
    final body = textStyleOf(context, MonoTextSize.body, color: mono.color.fg2);

    // In a card, the card is the frame, and its header has the title and the legend.
    final isInCard = context.dependOnInheritedWidgetOfExactType<CardScope>() != null;
    Widget part(Widget child) => isInCard ? LoadingShape(child: child) : child;

    final about = isLoading
        ? _SummaryPlace(style: body)
        : hasData && summary.isNotEmpty
        ? DirectedText(summary, style: body, semanticLabel: withoutMarks(summary))
        : null;
    final title = Semantics(
      header: true,
      headingLevel: widget.headingLevel,
      child: DirectedText(
        widget.title,
        style: body.copyWith(color: mono.color.fgStrong, fontWeight: mono.fontWeight.strong),
      ),
    );
    // The containers keep the sequence of a screen reader: the title and the summary before the view switch next to them, and
    // each chart in full before the chart next to it.
    Widget group(Widget child) => Semantics(container: true, explicitChildNodes: true, child: child);
    final text = isInCard
        ? about
        : group(
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: geometry.headerGap,
              children: [
                if (widget.info case final info?)
                  Row(
                    spacing: mono.space.x2,
                    children: [
                      Flexible(child: title),
                      info,
                    ],
                  )
                else
                  title,
                ?about,
              ],
            ),
          );
    final head = view == MonoChartView.both || !isLoading && !hasData
        ? (text == null ? null : part(text))
        : TwoParts(
            firstWidth: geometry.plotMinWidth,
            gap: mono.space.x4,
            runGap: mono.space.x2,
            secondFills: false,
            first: part(text ?? const SizedBox.shrink()),
            second: part(
              ChartViewSwitch(
                label: texts.view,
                options: [texts.chart, texts.table],
                selected: view.index,
                onSelected: (index) => _changeView(MonoChartView.values[index]),
              ),
            ),
          );
    final content = KeyedSubtree(
      key: _content,
      child: hasData
          ? _buildContent(model, view, summary, isPhone: isPhone, isInCard: isInCard)
          : _buildMessage(texts, geometry, body),
    );
    Widget below(Widget? above, double gap, Widget child) => TwoParts(
      usualWidth: 2 * (geometry.plotMinWidth + geometry.framePadding + geometry.frameBorder),
      runGap: above == null ? 0 : gap,
      freeHeight: FreeHeight.second,
      first: above ?? const SizedBox.shrink(),
      second: child,
    );
    final chart = isInCard
        ? below(
            MonoCardHeader(
              title: widget.title,
              headingLevel: widget.headingLevel,
              info: widget.info,
              legend: isLoading || hasData
                  ? HeaderLegend(
                      model: model,
                      visible: hasData && view != MonoChartView.table,
                      plotWidth: (width) => view == MonoChartView.both ? _plotWidthIn(width) : width,
                    )
                  : null,
            ),
            mono.space.x6,
            below(head, mono.space.x6, MonoCardChart(child: content)),
          )
        : below(
            head,
            geometry.frameGap,
            DecoratedBox(
              decoration: BoxDecoration(
                color: mono.color.surface,
                borderRadius: BorderRadius.circular(mono.radius.lg),
                border: Border.all(color: mono.color.line, width: geometry.frameBorder),
              ),
              child: Padding(padding: EdgeInsets.all(geometry.framePadding + geometry.frameBorder), child: content),
            ),
          );
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (isFocused) {
        _isFocused = isFocused;
        updateKeepAlive();
      },
      child: group(chart),
    );
  }

  /// The width of the plot next to its table in a box of [width].
  double _plotWidthIn(double width) {
    final box = _both.currentContext?.findRenderObject();
    return box is RenderTwoParts ? box.firstWidthIn(width) : width;
  }

  Widget _buildContent(
    ChartModel model,
    MonoChartView view,
    String summary, {
    required bool isPhone,
    required bool isInCard,
  }) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    final axisTitle = widget.valueLabel ?? widget.unit;
    final selected = _selectedIn(model);
    Widget table({FocusNode? node}) => ChartTable(
      model: model,
      title: widget.title,
      categoryLabel: widget.categoryLabel,
      axisTitle: axisTitle,
      selected: selected?.index,
      focusNode: node,
      autofocus: node != null && widget.autofocus,
    );
    if (view == MonoChartView.table) return table(node: _node);
    final plot = ChartPlot(
      model: model,
      title: widget.title,
      summary: withoutMarks(summary),
      axisTitle: axisTitle,
      isPhone: isPhone,
      drawsLegend: !isInCard,
      selected: selected,
      onSelected: _select,
      focusNode: _node,
      memory: _memory,
      autofocus: widget.autofocus,
    );
    if (view == MonoChartView.chart) return plot;
    return TwoParts(
      key: _both,
      firstWidth: geometry.bothPlotWidth * textFactorOf(context),
      gap: mono.space.x6,
      runGap: mono.space.x4,
      secondGrows: true,
      // Next to a short table, the plot has the height of the table: the months of one year or less.
      matchesHeight: model.count <= 12,
      freeHeight: FreeHeight.first,
      first: plot,
      second: table(),
    );
  }

  /// The frame with no chart: the place of the chart during a load, or a text. It can get the focus, thus the focus stays in
  /// the chart. It is not a Tab stop.
  Widget _buildMessage(ChartTexts texts, ChartGeometry geometry, TextStyle body) {
    final mono = context.mono;
    final isLoading = widget.state == MonoChartState.loading, isError = widget.state == MonoChartState.error;
    final line = lineHeightOf(context, textStyleOf(context, MonoTextSize.micro));
    // The space above the plot as in its layout: the highest label goes over the plot by one half, below the title of the axis.
    final hasTitle = (widget.valueLabel ?? widget.unit ?? '').isNotEmpty;
    final above = hasTitle ? 1.5 * line + geometry.axisGap : math.max(line / 2 - geometry.framePadding, 0.0);
    final usual = above + geometry.plotHeight + geometry.axisGap + line;
    final kept = isLoading ? _keptHeight : 0.0;
    final action =
        widget.action ??
        (isError && widget.onRetry != null ? MonoButton(onPressed: widget.onRetry, child: Text(texts.retry)) : null);
    final Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: mono.space.x1,
      children: [
        DirectedText(
          isError ? texts.error : texts.empty,
          align: TextAlign.center,
          style: isError
              ? body.copyWith(color: mono.color.dangerText, fontWeight: mono.fontWeight.strong)
              : body.copyWith(color: mono.color.fgMuted),
        ),
        if (isError)
          DirectedText(
            texts.errorHelp,
            align: TextAlign.center,
            style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2),
          ),
        if (action != null)
          Padding(
            padding: EdgeInsets.only(top: mono.space.x3 - mono.space.x1),
            child: action,
          ),
      ],
    );
    return _FocusFrame(
      node: _node,
      child: Semantics(
        container: true,
        explicitChildNodes: !isLoading,
        label: shownBefore(widget.title),
        value: isLoading ? texts.loading : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(usual, kept)),
          child: isLoading
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: mono.color.selected,
                    borderRadius: BorderRadius.circular(mono.radius.md),
                  ),
                )
              : Center(
                  heightFactor: 1,
                  // A load that failed: the text fades in. A chart with no data has its text at once.
                  child: isError ? FadeInOnce(key: const ValueKey('error'), child: content) : content,
                ),
        ),
      ),
    );
  }
}

/// The place of the summary while the data loads.
class _SummaryPlace extends StatelessWidget {
  const _SummaryPlace({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 0.75,
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.selected, borderRadius: BorderRadius.circular(mono.radius.xs)),
        child: SizedBox(height: lineHeightOf(context, style)),
      ),
    );
  }
}

/// The part of the frame that gets the focus while the plot does not show.
class _FocusFrame extends StatefulWidget {
  const _FocusFrame({required this.node, required this.child});

  final FocusNode node;
  final Widget child;

  @override
  State<_FocusFrame> createState() => _FocusFrameState();
}

class _FocusFrameState extends State<_FocusFrame> with FocusRingState<_FocusFrame> {
  @override
  void initState() {
    super.initState();
    // The node has the focus of the plot that went away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.node.hasFocus && !isFocused) focusChanged(true);
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.node,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: focusChanged,
    child: FocusRing(show: showsRing, radius: context.mono.radius.md, child: widget.child),
  );
}
