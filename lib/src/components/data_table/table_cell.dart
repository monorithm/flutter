import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/plain_copy.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/text_match.dart';
import '../../l10n/true_minus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';
import 'data_table_column.dart';
import 'data_table_view.dart';

/// What the table and the list need to show the rows.
@immutable
class TableContent<T> {
  /// Makes the content.
  const TableContent({
    required this.label,
    required this.columns,
    this.below = const [],
    required this.rows,
    required this.rowId,
    required this.rowName,
    required this.marks,
    required this.now,
    required this.sort,
    required this.skeletons,
    required this.selectable,
    required this.selected,
    required this.onSelect,
    required this.rowActions,
    required this.onRowOpen,
    required this.nodeOf,
    required this.home,
    required this.hasFooter,
  });

  /// The name of the table.
  final String label;

  /// The columns that show. The first one is the identifier.
  final List<MonoDataTableColumn<T>> columns;

  /// The columns that show in the line below the identifier.
  final List<MonoDataTableColumn<T>> below;

  /// The rows that show.
  final List<T> rows;

  /// The key of a row.
  final String Function(T row) rowId;

  /// The name of a row, in the names of its controls.
  final String Function(T row) rowName;

  /// The folded texts that the search finds.
  final List<String> marks;

  /// The current time, for the current year.
  final DateTime now;

  /// The sort.
  final MonoDataTableSort? sort;

  /// The number of the rows of shapes, while the data loads.
  final int skeletons;

  /// True: the user can select rows.
  final bool selectable;

  /// The ids of the selected rows.
  final Set<String> selected;

  /// Changes the selection of a row. With `range`, the rows from the last changed row also change.
  final void Function(String id, {required bool on, required bool range}) onSelect;

  /// The actions of a row.
  final MonoDataTableRowActions? Function(T row)? rowActions;

  /// Opens the record.
  final ValueChanged<T>? onRowOpen;

  /// The node of the main control of a row. It stays when the layout changes.
  final FocusNode Function(String id) nodeOf;

  /// The node of the box of the rows: it gets the focus when a control goes away.
  final FocusNode home;

  /// False: the line of the container is also the line below the last row.
  final bool hasFooter;
}

/// The sign in place of a value that is not there.
const _noValue = '\u2013';

/// The value of [column] as text, or null for no value and for content of the app.
String? valueText<T>(MonoDataTableColumn<T> column, T row, MonoFormats formats, DateTime now) =>
    switch (column.value?.call(row)) {
      final MonoDataTableAmount amount => formats.moneyMinor(amount.minor, amount.currency, plusSign: column.plusSign),
      final num number => formats.number(
        number,
        minDecimals: column.minDecimals,
        maxDecimals: column.maxDecimals,
        plusSign: column.plusSign,
      ),
      final DateTime date when column.formatDate != null => column.formatDate!(date),
      final DateTime date => date.year == now.year ? formats.dayMonth(date) : formats.date(date),
      final String value when column.type == TableValueType.status =>
        column.statuses.where((status) => status.value == value).firstOrNull?.label,
      final String text when text.isNotEmpty => text,
      _ => null,
    };

/// The value of [column] with its name, for a screen reader: "Status, Paid".
String spokenValue<T>(BuildContext context, MonoDataTableColumn<T> column, T row, DateTime now) => joinSpoken(context, [
  column.header,
  column.semanticValue?.call(row) ??
      valueText(column, row, MonoFormats.of(context), now) ??
      MonoLocalizations.of(context).dataTableNoValue,
])!;

/// The value of a cell in the look of its type.
class CellValue<T> extends StatelessWidget {
  /// Makes the value.
  const CellValue({
    super.key,
    required this.column,
    required this.row,
    required this.content,
    this.isIdentifier = false,
    this.wraps = false,
    this.underline = false,
    this.size = MonoTextSize.body,
  });

  /// The column.
  final MonoDataTableColumn<T> column;

  /// The row.
  final T row;

  /// The table.
  final TableContent<T> content;

  /// True for the look of the identifier.
  final bool isIdentifier;

  /// True: a long text has more than one line.
  final bool wraps;

  /// True for a link below the mouse.
  final bool underline;

  /// The size of the text.
  final MonoTextSize size;

  @override
  Widget build(BuildContext context) {
    if (column.cellBuilder case final cell?) {
      return DefaultTextStyle.merge(style: styleOf(context), child: cell(context, row));
    }
    final text = valueText(column, row, MonoFormats.of(context), content.now);
    if (text == null) {
      return Text(_noValue, style: noValueStyleOf(context));
    }
    if (column.type == TableValueType.status) {
      final MonoDataTableStatus(:label, :tone, :isOutline) = column.statuses.firstWhere(
        (status) => status.value == column.value!(row),
      );
      return isOutline ? MonoBadge.outline(label, dot: true) : MonoBadge(label, tone: tone, dot: true);
    }
    final value = MarkedText(
      TextSpan(text: text, style: styleOf(context)),
      ranges: column.type == TableValueType.text && column.searchable ? matchRanges(text, content.marks) : const [],
      direction: directionOf(text, Directionality.of(context)),
      wraps: wraps,
    );
    return column.isNumber ? PlainCopy(child: value) : value;
  }

  /// The style of the sign for no value.
  TextStyle noValueStyleOf(BuildContext context) => textStyleOf(context, size, color: context.mono.color.fgMuted);

  /// The style of the type.
  TextStyle styleOf(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final isStrong = isIdentifier || column.type == TableValueType.amount;
    return textStyleOf(
      context,
      column.code ? MonoTextSize.caption : size,
      code: column.code,
      tabular: isIdentifier || column.type != TableValueType.text,
      weight: isStrong && !column.code ? mono.fontWeight.strong : mono.fontWeight.regular,
      color: isStrong
          ? color.fgStrong
          : switch (column.type) {
              TableValueType.number || TableValueType.date => color.fg2,
              _ => color.fg,
            },
    ).copyWith(decoration: underline ? TextDecoration.underline : null);
  }
}

/// The values of some columns in one line of text, with a dot between two of them. A number has its name before it, because
/// the number alone has no meaning on the screen.
class ValueLine<T> extends StatelessWidget {
  /// Makes the line.
  const ValueLine({super.key, required this.columns, required this.row, required this.content, required this.size});

  /// The columns.
  final List<MonoDataTableColumn<T>> columns;

  /// The row.
  final T row;

  /// The table.
  final TableContent<T> content;

  /// The size of the text.
  final MonoTextSize size;

  @override
  Widget build(BuildContext context) {
    final formats = MonoFormats.of(context);
    final separator = MonoLocalizations.of(context).dataTableSeparator;
    // The styles have the text size of the user, and the paragraph has no scale. Else it makes a badge larger a second time.
    final scaler = MediaQuery.textScalerOf(context);
    TextStyle sized(TextStyle style) => style.copyWith(fontSize: scaler.scale(style.fontSize!));
    final spans = <InlineSpan>[];
    final ranges = <TextRange>[];
    var length = 0;
    void add(InlineSpan span) {
      spans.add(span);
      length += span.toPlainText(includeSemanticsLabels: false).length;
    }

    for (final (index, column) in columns.indexed) {
      if (index > 0) add(const TextSpan(text: ' \u00b7 '));
      if (column.type == TableValueType.number) add(TextSpan(text: '${column.header}$separator'));
      final value = CellValue(column: column, row: row, content: content, size: size);
      final text = column.cellBuilder == null ? valueText(column, row, formats, content.now) : null;
      if (column.cellBuilder != null || (text != null && column.type == TableValueType.status)) {
        add(WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: value));
      } else if (text == null) {
        add(TextSpan(text: _noValue, style: sized(value.noValueStyleOf(context))));
      } else if (column.type == TableValueType.text) {
        if (column.searchable) {
          for (final range in matchRanges(text, content.marks)) {
            // The first character is the sign that isolates the direction of the value.
            ranges.add(TextRange(start: length + 1 + range.start, end: length + 1 + range.end));
          }
        }
        add(TextSpan(text: isolate(text), style: sized(value.styleOf(context))));
      } else {
        // A number with its sign and a date are one piece: the line does not break in them. A date in a format of the app can be
        // long, for example with a time, thus it breaks at its spaces.
        final piece = column.formatDate == null ? keptTogether(text).replaceAll(' ', '\u00a0') : text;
        final isLtr = directionOf(text, Directionality.of(context)) == TextDirection.ltr;
        final whole = '${isLtr ? '\u2066' : '\u2067'}$piece\u2069';
        final spoken = whole.replaceAll('\u2060', '');
        add(
          TextSpan(text: whole, style: sized(value.styleOf(context)), semanticsLabel: spoken == whole ? null : spoken),
        );
      }
    }
    final line = MarkedText(
      TextSpan(
        style: sized(textStyleOf(context, size, color: context.mono.color.fg2)),
        children: spans,
      ),
      ranges: ranges,
      direction: Directionality.of(context),
      wraps: true,
      scaler: TextScaler.noScaling,
    );
    return columns.any((column) => column.isNumber) ? PlainCopy(child: line) : line;
  }
}

/// A text with a mark on the parts that the search finds: a soft fill and a line at the bottom. The text keeps its weight, thus
/// its width does not change.
class MarkedText extends StatelessWidget {
  /// Makes the text.
  const MarkedText(
    this.span, {
    super.key,
    required this.ranges,
    required this.direction,
    this.wraps = false,
    this.scaler,
  });

  /// The text with its style.
  final InlineSpan span;

  /// The parts to mark.
  final List<TextRange> ranges;

  /// The direction of the text.
  final TextDirection direction;

  /// True: a long text has more than one line.
  final bool wraps;

  /// The scale of the text. The default is the text size of the user.
  final TextScaler? scaler;

  @override
  Widget build(BuildContext context) {
    if (ranges.isEmpty) {
      return Text.rich(span, textDirection: direction, textAlign: _align(context), softWrap: wraps, textScaler: scaler);
    }
    final mono = context.mono;
    final registrar = SelectionContainer.maybeOf(context);
    final text = _MarkedRichText(
      text: span,
      textDirection: direction,
      textAlign: _align(context),
      softWrap: wraps,
      textScaler: scaler ?? MediaQuery.textScalerOf(context),
      selectionRegistrar: registrar,
      selectionColor: DefaultSelectionStyle.of(context).selectionColor ?? mono.color.accentSoft,
      ranges: ranges,
      look: (fill: mono.color.accentSoft, line: mono.color.accent, width: DataTableGeometry(mono).matchLine),
    );
    return registrar == null ? text : MouseRegion(cursor: SystemMouseCursors.text, child: text);
  }

  /// The text starts at the start side of the layout, also with the opposite direction.
  TextAlign _align(BuildContext context) => direction == Directionality.of(context) ? TextAlign.start : TextAlign.end;
}

typedef _MarkLook = ({Color fill, Color line, double width});

class _MarkedRichText extends RichText {
  _MarkedRichText({
    required super.text,
    super.textDirection,
    super.textAlign,
    super.softWrap,
    super.textScaler,
    super.selectionRegistrar,
    super.selectionColor,
    required this.ranges,
    required this.look,
  });

  final List<TextRange> ranges;
  final _MarkLook look;

  @override
  _RenderMarkedText createRenderObject(BuildContext context) => _RenderMarkedText(
    text,
    textAlign: textAlign,
    textDirection: textDirection ?? Directionality.of(context),
    softWrap: softWrap,
    textScaler: textScaler,
    locale: Localizations.maybeLocaleOf(context),
    registrar: selectionRegistrar,
    selectionColor: selectionColor,
    ranges: ranges,
    look: look,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderMarkedText renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.mark(ranges, look);
  }
}

class _RenderMarkedText extends RenderParagraph {
  _RenderMarkedText(
    super.text, {
    super.textAlign,
    required super.textDirection,
    super.softWrap,
    super.textScaler,
    super.locale,
    super.registrar,
    super.selectionColor,
    required this._ranges,
    required this._look,
  });

  List<TextRange> _ranges;
  _MarkLook _look;

  void mark(List<TextRange> ranges, _MarkLook look) {
    if (listEquals(ranges, _ranges) && look == _look) return;
    _ranges = ranges;
    _look = look;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final TextRange(:start, :end) in _ranges) {
      for (final box in getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end))) {
        final rect = box.toRect().shift(offset);
        context.canvas
          ..drawRect(rect, Paint()..color = _look.fill)
          ..drawRect(
            Rect.fromLTRB(rect.left, rect.bottom - _look.width, rect.right, rect.bottom), // ignore-rule: a measured box
            Paint()..color = _look.line,
          );
      }
    }
    super.paint(context, offset);
  }
}
