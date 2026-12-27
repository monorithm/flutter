// The table of the chart: the same data in the same order, as exact values. It also shows each series that is in Other.
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/group_name.dart';
import '../../base/last_input.dart';
import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../l10n/true_minus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'chart_boxes.dart';
import 'chart_model.dart';
import 'chart_text.dart';

/// The table. A table that is wider than its box scrolls, and it is then a Tab stop.
class ChartTable extends StatefulWidget {
  /// Makes the table.
  const ChartTable({
    super.key,
    required this.model,
    required this.title,
    required this.categoryLabel,
    required this.axisTitle,
    required this.selected,
    this.focusNode,
    this.autofocus = false,
  });

  /// The model.
  final ChartModel model;

  /// The name of the table for a screen reader.
  final String title;

  /// The header of the first column.
  final String categoryLabel;

  /// The title of the value axis.
  final String? axisTitle;

  /// The index of the selected category.
  final int? selected;

  /// The focus of the box that scrolls.
  final FocusNode? focusNode;

  /// True takes the focus at the start.
  final bool autofocus;

  @override
  State<ChartTable> createState() => _ChartTableState();
}

class _ChartTableState extends State<ChartTable> with FocusRingState<ChartTable> {
  final ScrollController _scroll = ScrollController();
  bool _isWide = false;

  /// The cells stay the same widget when only the focus or [_isWide] changes, thus Flutter does not build them again.
  late Widget _cells = _Cells(widget);

  @override
  void didUpdateWidget(ChartTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cells = _Cells(widget);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    final isWide = notification.metrics.maxScrollExtent > 0;
    if (isWide != _isWide) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _isWide = isWide);
      });
    }
    return false;
  }

  /// The left and the right arrow keys scroll the table by a quarter of its box. The other keys go to the page.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final isLeft = event.logicalKey == LogicalKeyboardKey.arrowLeft;
    final isKey = isLeft || event.logicalKey == LogicalKeyboardKey.arrowRight;
    if (event is KeyUpEvent || !isKey || !_isWide || !_scroll.hasClients) return KeyEventResult.ignored;
    final position = _scroll.position;
    final step = position.viewportDimension / 4;
    final isForward = isLeft == (position.axisDirection == AxisDirection.left);
    position.jumpTo((position.pixels + (isForward ? step : -step)).clamp(0.0, position.maxScrollExtent));
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: _onMetrics,
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      // On a phone, a screen reader reads the title above the table, and it stops here only when the table has the focus.
      label: isFocused ? widget.title : shownBefore(widget.title),
      // The chart can also give the focus to a table that is not wide.
      focusable: isFocused || _isWide && !stopsAtGroups ? true : null,
      focused: isFocused || _isWide && !stopsAtGroups ? isFocused : null,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        skipTraversal: !_isWide,
        includeSemantics: false,
        onFocusChange: focusChanged,
        onKeyEvent: _onKey,
        child: FocusRing(
          show: showsRing,
          radius: context.mono.radius.xs,
          child: WideScroller(
            controller: _scroll,
            child: _PlainCopy(child: _cells),
          ),
        ),
      ),
    ),
  );
}

/// The cells of a [ChartTable].
class _Cells extends StatelessWidget {
  const _Cells(this.of);

  final ChartTable of;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ChartGeometry(mono);
    final model = of.model;
    final texts = model.texts;
    final body = textStyleOf(context, MonoTextSize.small, tabular: true);
    final head = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted);
    final strong = body.copyWith(color: mono.color.fgStrong);
    final columns = [
      for (final s in model.series) (head: s.label, values: s.values),
      for (final s in model.rest) (head: texts.part(s.label), values: s.values),
      // The total is the last column.
      if (model.totals case final totals?) (head: texts.total, values: totals),
    ];
    Widget box(Widget child, {bool atEnd = false}) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: geometry.tableRowHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.tableCellGap / 2, vertical: mono.space.x05),
        child: Align(
          alignment: atEnd ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: child,
        ),
      ),
    );
    Widget cell(Widget child, {bool atEnd = false}) => TableCell(child: box(child, atEnd: atEnd));
    final line = BorderSide(color: mono.color.lineSubtle, width: geometry.gridWidth);
    final table = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      // Each column has the width of its content, and the free width goes to all of them.
      defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
      children: [
        TableRow(
          children: [
            cell(DirectedText(of.categoryLabel, style: head)),
            for (final column in columns)
              cell(
                DirectedText(column.head, style: head, align: TextAlign.end, semanticLabel: withoutMarks(column.head)),
                atEnd: true,
              ),
          ],
        ),
        for (final (index, category) in model.categories.indexed)
          TableRow(
            decoration: BoxDecoration(
              color: index == of.selected ? mono.color.accentSoft : null,
              border: Border(top: line),
            ),
            children: [
              cell(
                Semantics(
                  selected: index == of.selected ? true : null,
                  child: _OneLine.when(
                    model.isTime,
                    Text.rich(
                      TextSpan(
                        text: isolate(category.name),
                        children: [
                          if (index >= model.projectedFrom)
                            TextSpan(text: '  ${isolate(texts.projected)}', style: partStyleOf(context, head)),
                        ],
                      ),
                      style: strong,
                      // In a browser, a text can break in the exact width that it asks for.
                      softWrap: !model.isTime,
                      semanticsLabel: index >= model.projectedFrom
                          ? texts.words.commonJoin(category.name, texts.projected)
                          : category.name,
                    ),
                  ),
                ),
              ),
              for (final column in columns)
                cell(switch (column.values[index]) {
                  // A screen reader reads the name of the column and of the row with each value: the phones do not tell them.
                  null => Text(
                    '\u2013',
                    style: body,
                    semanticsLabel: withoutMarks(
                      texts.point(series: column.head, category: category.name, value: texts.noValue),
                    ),
                  ),
                  final value => ValueText(
                    model.cell(value),
                    style: body,
                    softWrap: false,
                    semanticLabel: withoutMarks(
                      texts.point(
                        series: column.head,
                        category: category.name,
                        value: model.cell(value),
                        isProjected: index >= model.projectedFrom,
                      ),
                    ),
                  ),
                }, atEnd: true),
            ],
          ),
      ],
    );
    final goal = model.goal;
    final title = of.axisTitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null && title.isNotEmpty)
          DirectedText(title, style: textStyleOf(context, MonoTextSize.micro, color: mono.color.fgMuted)),
        table,
        if (goal != null)
          DecoratedBox(
            decoration: BoxDecoration(border: Border(top: line)),
            child: MergeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: box(DirectedText(goal.label, style: strong))),
                  Flexible(child: box(ValueText(goal.value, style: body), atEnd: true)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A value at the end side. With no letter, it reads from left to right in each layout: its sign and its unit keep their
/// places.
class ValueText extends StatelessWidget {
  /// Shows [data].
  const ValueText(this.data, {super.key, required this.style, this.softWrap = true, this.semanticLabel});

  /// The value.
  final String data;

  /// The style.
  final TextStyle style;

  /// False: the value stays on one line.
  final bool softWrap;

  /// A different text for a screen reader.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => softWrap
      ? DirectedText(data, style: style, align: TextAlign.end, semanticLabel: semanticLabel)
      : Text(
          data,
          style: style,
          softWrap: false,
          textDirection: directionOf(data),
          textAlign: sideOf(TextAlign.end, Directionality.of(context)),
          semanticsLabel: semanticLabel,
        );
}

/// A text that is always on one line, for example a value or a date. Its column is never narrower.
class _OneLine extends StatelessWidget {
  const _OneLine(this.child);

  static Widget when(bool isOneLine, Widget child) => isOneLine ? _OneLine(child) : child;

  final Widget child;

  @override
  Widget build(BuildContext context) => IntrinsicWidth(child: child);
}

/// Changes the copy of a table: a hyphen for the true minus sign of each number, a tab between two cells, and a new line
/// after each row. Thus a spreadsheet reads the numbers. It also applies when the selection starts outside the table.
class _PlainCopy extends StatefulWidget {
  const _PlainCopy({required this.child});

  final Widget child;

  @override
  State<_PlainCopy> createState() => _PlainCopyState();
}

class _PlainCopyState extends State<_PlainCopy> {
  final _TableSelection _selection = _TableSelection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer.maybeOf(context) == null
      ? widget.child
      : SelectionContainer(delegate: _selection, child: widget.child);
}

class _TableSelection extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final text = StringBuffer();
    double? row;
    for (final cell in selectables) {
      final content = cell.getSelectedContent()?.plainText;
      if (content == null || content.isEmpty) continue;
      // The place in the table: a table that a lazy list keeps out of its view has no place in the window.
      final center = MatrixUtils.transformPoint(getTransformFrom(cell), cell.size.center(Offset.zero)).dy;
      if (row != null) text.write((center - row).abs() < 4 ? '\t' : '\n');
      row = center;
      text.write(withPlainMinus(withoutMarks(content)));
    }
    return text.isEmpty ? null : SelectedContent(plainText: text.toString());
  }
}
