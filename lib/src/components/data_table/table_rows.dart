import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/check_mark.dart';
import '../../base/focus_after.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/skeleton.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../base/tinted_area.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../icon_button/icon_button.dart';
import '../menu/menu.dart';
import 'data_table_column.dart';
import 'data_table_view.dart';
import 'table_box.dart';
import 'table_cell.dart';
import 'table_grid.dart';

/// The table layout: the header, the rows, and the shapes of the rows that load, in a box that scrolls.
class TableRows<T> extends StatelessWidget {
  /// Makes the rows.
  const TableRows({
    super.key,
    required this.content,
    required this.box,
    required this.caption,
    required this.onSort,
    required this.onSelectPage,
    required this.maxHeight,
    required this.corners,
  });

  /// The rows.
  final TableContent<T> content;

  /// The scroll positions.
  final TableBoxController box;

  /// The name of the table and its sort, for a screen reader.
  final String caption;

  /// Sorts by a column.
  final ValueChanged<String> onSort;

  /// Selects all the rows of the page, or none.
  final ValueChanged<bool> onSelectPage;

  /// The largest height of the box.
  final double maxHeight;

  /// The corners of the box, for its focus ring.
  final BorderRadius corners;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final TableContent(:columns, :rows, :selectable, :rowActions, :skeletons) = content;
    return TableBox(
      controller: box,
      focusNode: content.home,
      corners: corners,
      maxHeight: maxHeight,
      revealGap: mono.space.x2,
      caption: caption,
      columns: [
        if (selectable) GridColumn.fixed(geometry.selectWidth),
        for (final (index, column) in columns.indexed)
          GridColumn(
            width: column.width,
            wraps: index == 0 || column.wrapsInWidth || column.type == TableValueType.custom,
            limited: index == 0,
            grows: column.width != null && column.type != TableValueType.custom,
          ),
        if (rowActions != null) GridColumn.fixed(_actionsWidth(context)),
      ],
      rows: (horizontal) => [
        _HeaderRow(content: content, horizontal: horizontal, onSort: onSort, onSelectPage: onSelectPage),
        for (final (index, row) in rows.indexed)
          FocusAfter(
            key: ValueKey(content.rowId(row)),
            home: content.home,
            accepts: (_) => false,
            child: _Row(
              content: content,
              row: row,
              index: index,
              isLast: index == rows.length - 1,
              horizontal: horizontal,
            ),
          ),
        if (skeletons > 0)
          SkeletonRegion(
            key: const ValueKey('skeletons'),
            // The table tells the load.
            label: '',
            status: MonoLocalizations.of(context).dataTableLoading,
            child: GridRows(
              rows: [
                for (var index = 0; index < skeletons; index++)
                  _SkeletonRow(content: content, isLast: index == skeletons - 1, horizontal: horizontal),
              ],
            ),
          ),
      ],
    );
  }
}

/// The column of the actions is as wide as the target of its menu.
double _actionsWidth(BuildContext context) {
  final mono = context.mono;
  final geometry = DataTableGeometry(mono);
  return math.max(geometry.actionsWidth, mono.size.controlMd + 2 * geometry.actionsPaddingInline);
}

/// The place of a cell in the order of Tab: from row to row, and in a row from the start side. The place on the screen is not
/// sufficient, because the header covers rows, and the identifier covers cells.
Widget _ordered(int row, int cell, Widget child) =>
    FocusTraversalOrder(order: NumericFocusOrder(row * 1000.0 + cell), child: child);

/// With a [label], a screen reader gets only this text. With a [name], it also gets the content.
Widget _cell(Widget child, {String? label, String? name}) => Semantics(
  role: SemanticsRole.cell,
  container: true,
  explicitChildNodes: name != null,
  label: label ?? name,
  child: label == null ? child : ExcludeSemantics(child: child),
);

class _HeaderRow<T> extends StatelessWidget {
  const _HeaderRow({required this.content, required this.horizontal, required this.onSort, required this.onSelectPage});

  final TableContent<T> content;
  final ViewportOffset horizontal;
  final ValueChanged<String> onSort;
  final ValueChanged<bool> onSelectPage;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final TableContent(:columns, :rows, :selectable, :selected) = content;
    final chosen = rows.where((row) => selected.contains(content.rowId(row))).length;
    final isAll = rows.isNotEmpty && chosen == rows.length;
    return Semantics(
      role: SemanticsRole.row,
      container: true,
      explicitChildNodes: true,
      child: GridRow(
        horizontal: horizontal,
        pinned: selectable ? 2 : 1,
        minHeight: geometry.headerHeight,
        ground: mono.color.surface,
        fill: mono.color.surface,
        line: mono.color.line,
        edge: mono.color.line,
        lineWidth: geometry.line,
        cells: [
          if (selectable)
            _ordered(
              -1,
              0,
              _cell(
                TableCheckbox(
                  label: words.dataTableSelectPage,
                  value: chosen > 0 && !isAll ? null : isAll,
                  minHeight: geometry.headerHeight,
                  onChanged: rows.isEmpty ? null : (on, {required range}) => onSelectPage(on),
                ),
              ),
            ),
          for (final (index, column) in columns.indexed)
            _ordered(
              -1,
              index + 1,
              Semantics(
                role: SemanticsRole.columnHeader,
                container: true,
                child: _HeaderCell(column: column, isFirst: index == 0, sort: content.sort, onSort: onSort),
              ),
            ),
          if (content.rowActions != null)
            Semantics(role: SemanticsRole.columnHeader, container: true, label: words.dataTableActions),
        ],
      ),
    );
  }
}

class _HeaderCell<T> extends StatelessWidget {
  const _HeaderCell({required this.column, required this.isFirst, required this.sort, required this.onSort});

  final MonoDataTableColumn<T> column;
  final bool isFirst;
  final MonoDataTableSort? sort;
  final ValueChanged<String> onSort;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final alignment = column.atEnd ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart;
    final wraps = isFirst || column.wrapsInWidth;
    Widget text(Color color) => Padding(
      padding: EdgeInsets.symmetric(vertical: wraps ? mono.space.x1 : 0),
      child: Text(
        column.header,
        softWrap: wraps,
        style: textStyleOf(context, MonoTextSize.caption, color: color, weight: mono.fontWeight.strong),
      ),
    );
    if (!column.sortable) {
      if (column.hideHeader) {
        // A screen reader finds no part without a size.
        return Semantics(label: column.header, child: const SizedBox.square(dimension: 1));
      }
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.cellPaddingInline),
        child: Align(alignment: alignment, heightFactor: 1, child: text(mono.color.fgMuted)),
      );
    }
    final direction = sort?.column == column.id ? sort!.direction : null;
    return Padding(
      // The padding of the button goes past the edges of the text, thus the text is above the values.
      padding: EdgeInsets.symmetric(horizontal: geometry.cellPaddingInline - geometry.sortPaddingInline),
      child: Align(
        alignment: alignment,
        heightFactor: 1,
        child: Pressable(
          source: 'data-table',
          moment: MonoMoment.select,
          label: column.header,
          value: switch (direction) {
            MonoDataTableDirection.ascending => MonoLocalizations.of(context).dataTableAscending,
            MonoDataTableDirection.descending => MonoLocalizations.of(context).dataTableDescending,
            null => null,
          },
          targetAlignment: alignment.resolve(Directionality.of(context)),
          onPressed: () => onSort(column.id),
          builder: (context, state) {
            final isStrong = direction != null || state.hovered || state.pressed;
            final arrow = SizedBox.square(
              dimension: geometry.sortIcon,
              child: direction == null
                  ? null
                  : _SortArrow(isUp: direction == MonoDataTableDirection.ascending, size: geometry.sortIcon),
            );
            final label = Flexible(
              child: Smooth<Color>(
                value: isStrong ? mono.color.fgStrong : mono.color.fgMuted,
                lerp: Color.lerp,
                builder: (context, color, _) => text(color),
              ),
            );
            return FocusRing(
              show: state.ring,
              radius: mono.radius.sm,
              child: SmoothBox(
                decoration: BoxDecoration(
                  color: isStrong && direction == null || state.hovered
                      ? mono.color.hover
                      : mono.color.hover.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(mono.radius.sm),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: mono.size.controlSm),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: geometry.sortPaddingInline),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: geometry.sortGap,
                      // The arrow is at the free side of the label.
                      children: column.atEnd ? [arrow, label] : [label, arrow],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The arrow of the sorted column: down, or up after half a turn.
class _SortArrow extends StatelessWidget {
  const _SortArrow({required this.isUp, required this.size});

  final bool isUp;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = MonoIcon(MonoIcons.chevron, size: size, color: context.mono.color.fgStrong);
    if (reducedMotionOf(context)) return RotatedBox(quarterTurns: isUp ? 2 : 0, child: icon);
    return Smooth<double>(
      value: isUp ? math.pi : 0,
      lerp: (a, b, t) => a! + (b! - a) * t,
      builder: (context, angle, child) => Transform.rotate(angle: angle, child: child),
      child: icon,
    );
  }
}

class _Row<T> extends StatefulWidget {
  const _Row({
    required this.content,
    required this.row,
    required this.index,
    required this.isLast,
    required this.horizontal,
  });

  final TableContent<T> content;
  final T row;
  final int index;
  final bool isLast;
  final ViewportOffset horizontal;

  @override
  State<_Row<T>> createState() => _RowState<T>();
}

class _RowState<T> extends State<_Row<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final _Row(:content, :row, :index, :isLast, :horizontal) = widget;
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final id = content.rowId(row);
    final name = content.rowName(row);
    final isOn = content.selected.contains(id);
    final cells = [
      if (content.selectable)
        _ordered(
          index,
          0,
          _cell(
            TableCheckbox(
              label: words.dataTableSelectRow(name),
              value: isOn,
              minHeight: geometry.rowHeight,
              onChanged: (on, {required range}) => content.onSelect(id, on: on, range: range),
            ),
          ),
        ),
      for (final (place, column) in content.columns.indexed)
        _ordered(
          index,
          place + 1,
          place == 0
              ? _cell(_Identifier(content: content, row: row, name: name))
              : _cell(
                  label: column.isSpoken ? spokenValue(context, column, row, content.now) : null,
                  name: column.header,
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: geometry.cellPaddingInline,
                      vertical: column.wrapsInWidth && column.cellBuilder == null ? mono.space.x2 : 0,
                    ),
                    child: Align(
                      alignment: column.atEnd ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                      heightFactor: 1,
                      child: CellValue(
                        column: column,
                        row: row,
                        content: content,
                        wraps: column.type == TableValueType.custom || column.wrapsInWidth,
                      ),
                    ),
                  ),
                ),
        ),
      if (content.rowActions case final actionsOf?)
        _ordered(
          index,
          999,
          _cell(
            Padding(
              padding: EdgeInsets.symmetric(horizontal: geometry.actionsPaddingInline),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                heightFactor: 1,
                child: RowMenu(name: words.dataTableRowActions(name), actions: actionsOf(row)),
              ),
            ),
          ),
        ),
    ];
    return Semantics(
      role: SemanticsRole.row,
      container: true,
      explicitChildNodes: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: TintedArea(
          tinted: isOn,
          child: Smooth<Color>(
            value: isOn
                ? mono.color.accentSoft
                : _hovered
                ? mono.color.hover
                : mono.color.hover.withValues(alpha: 0),
            lerp: Color.lerp,
            builder: (context, fill, _) => GridRow(
              horizontal: horizontal,
              pinned: content.selectable ? 2 : 1,
              minHeight: geometry.rowHeight,
              ground: mono.color.surface,
              fill: fill,
              line: isLast && !content.hasFooter ? null : mono.color.lineSubtle,
              edge: mono.color.line,
              lineWidth: geometry.line,
              cells: cells,
            ),
          ),
        ),
      ),
    );
  }
}

/// The cell of the identifier: the link to the record, and the line below it. The full cell is the target.
class _Identifier<T> extends StatelessWidget {
  const _Identifier({required this.content, required this.row, required this.name});

  final TableContent<T> content;
  final T row;
  final String name;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final TableContent(:below, :columns, :onRowOpen, :now) = content;
    final column = columns.first;
    Widget look({bool underline = false, bool ring = false}) {
      final value = FocusRing(
        show: ring,
        radius: mono.radius.sm,
        child: CellValue(
          column: column,
          row: row,
          content: content,
          isIdentifier: true,
          wraps: true,
          underline: underline,
        ),
      );
      final double block = column.cellBuilder == null ? mono.space.x2 : mono.space.x05;
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: geometry.rowHeight),
        child: Padding(
          padding: below.isEmpty
              ? EdgeInsets.symmetric(horizontal: geometry.cellPaddingInline, vertical: block)
              : EdgeInsetsDirectional.fromSTEB(
                  geometry.cellPaddingInline,
                  geometry.belowPaddingTop,
                  geometry.cellPaddingInline,
                  geometry.belowPaddingBottom,
                ),
          // The structure is the same with no line below it, thus the link keeps its state when the layout changes.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: geometry.belowGap,
            children: [
              value,
              if (below.isNotEmpty) ValueLine(columns: below, row: row, content: content, size: MonoTextSize.caption),
            ],
          ),
        ),
      );
    }

    final more = [for (final column in below) spokenValue(context, column, row, now)];
    final text = column.cellBuilder == null || onRowOpen != null
        ? valueText(column, row, MonoFormats.of(context), now) ?? MonoLocalizations.of(context).dataTableNoValue
        : null;
    if (onRowOpen == null) {
      return text == null
          ? look()
          : Semantics(label: joinSpoken(context, [text, ...more]), excludeSemantics: true, child: look());
    }
    return Pressable(
      source: 'data-table',
      role: PressRole.link,
      moment: null,
      focusNode: content.nodeOf(content.rowId(row)),
      target: false,
      label: name.isEmpty ? text : name,
      value: joinSpoken(context, more),
      onPressed: () => onRowOpen(row),
      builder: (context, state) => look(underline: state.hovered, ring: state.ring),
    );
  }
}

/// A checkbox with a name only for a screen reader. Its cell is the target.
class TableCheckbox extends StatelessWidget {
  /// Makes the checkbox. A null [value] is a dash.
  const TableCheckbox({
    super.key,
    required this.label,
    required this.value,
    required this.minHeight,
    required this.onChanged,
  });

  /// The name.
  final String label;

  /// The state.
  final bool? value;

  /// The smallest height of the target.
  final double minHeight;

  /// Gets the new state, and true for `range` when Shift is down.
  final void Function(bool on, {required bool range})? onChanged;

  @override
  Widget build(BuildContext context) {
    final isOn = value ?? false;
    final change = onChanged;
    return Pressable(
      source: 'checkbox',
      moment: MonoMoment.toggle,
      momentVariant: isOn ? 'off' : 'on',
      target: false,
      role: PressRole.none,
      label: label,
      hint: value == null ? MonoLocalizations.of(context).checkboxMixed : null,
      checked: isOn,
      mixed: value == null,
      onPressed: change == null ? null : () => change(!isOn, range: HardwareKeyboard.instance.isShiftPressed),
      builder: (context, state) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: math.max(minHeight, context.mono.size.targetMin)),
        child: Center(
          heightFactor: 1,
          child: CheckMark(value: value, enabled: state.enabled, ring: state.ring),
        ),
      ),
    );
  }
}

/// The menu of a row, or nothing for a row with no actions.
class RowMenu extends StatelessWidget {
  /// Makes the menu.
  const RowMenu({super.key, required this.name, required this.actions});

  /// The name of the menu, with the name of the row.
  final String name;

  /// The actions.
  final MonoDataTableRowActions? actions;

  @override
  Widget build(BuildContext context) => switch (actions) {
    null => const SizedBox.shrink(),
    MonoDataTableRowActions(:final items, :final groups, :final destructive) => MonoMenu(
      label: name,
      items: items,
      groups: groups,
      destructive: destructive,
      builder: (context, controller) =>
          MonoIconButton(label: name, icon: const MonoIcon(MonoIcons.more), onPressed: controller.toggle),
    ),
  };
}

/// A row that loads, with the height of a real row.
class _SkeletonRow<T> extends StatelessWidget {
  const _SkeletonRow({required this.content, required this.isLast, required this.horizontal});

  final TableContent<T> content;
  final bool isLast;
  final ViewportOffset horizontal;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    Widget shape(MonoTextSize size, {bool atEnd = false}) =>
        TextShape(size: size, widthFactor: atEnd || size != MonoTextSize.body ? 0.5 : 0.75, atEnd: atEnd);
    return GridRow(
      horizontal: horizontal,
      pinned: content.selectable ? 2 : 1,
      minHeight: geometry.rowHeight,
      ground: mono.color.surface,
      fill: mono.color.surface,
      line: isLast && !content.hasFooter ? null : mono.color.lineSubtle,
      edge: mono.color.line,
      lineWidth: geometry.line,
      cells: [
        if (content.selectable) const SizedBox.shrink(),
        for (final (index, column) in content.columns.indexed)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: geometry.cellPaddingInline),
            child: index == 0 && content.below.isNotEmpty
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: geometry.belowGap + mono.space.x05,
                    children: [shape(MonoTextSize.body), shape(MonoTextSize.caption)],
                  )
                : shape(MonoTextSize.body, atEnd: column.atEnd),
          ),
        if (content.rowActions != null) const SizedBox.shrink(),
      ],
    );
  }
}

/// The shape of a line of text, not as wide as its place.
class TextShape extends StatelessWidget {
  /// Makes the shape.
  const TextShape({super.key, required this.size, required this.widthFactor, this.atEnd = false});

  /// The size of the text.
  final MonoTextSize size;

  /// The part of the width.
  final double widthFactor;

  /// True: the shape is at the end side.
  final bool atEnd;

  @override
  Widget build(BuildContext context) => Align(
    alignment: atEnd ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    heightFactor: 1,
    child: FractionallySizedBox(
      widthFactor: widthFactor,
      child: Stack(
        children: [
          // An empty text gives the exact height of a line.
          ExcludeSemantics(child: Text(' ', style: textStyleOf(context, size))),
          const Positioned.fill(child: SkeletonShape()),
        ],
      ),
    ),
  );
}
