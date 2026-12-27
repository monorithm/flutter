import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/check_mark.dart';
import '../../base/fit_row.dart';
import '../../base/focus_after.dart';
import '../../base/focus_ring.dart';
import '../../base/in_view.dart';
import '../../base/last_input.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/skeleton.dart';
import '../../base/spoken.dart';
import '../../base/tinted_area.dart';
import '../../feedback/feedback.g.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';
import 'data_table_column.dart';
import 'table_bar.dart';
import 'table_cell.dart';
import 'table_model.dart';
import 'table_rows.dart';

/// The list layout: one item for each row, with the same content as the table.
class TableList<T> extends StatefulWidget {
  /// Makes the list.
  const TableList({
    super.key,
    required this.content,
    required this.all,
    required this.caption,
    required this.isChoosing,
    required this.onFirstRow,
    required this.onLongPress,
  });

  /// The rows.
  final TableContent<T> content;

  /// The columns of the app, also the hidden ones.
  final List<MonoDataTableColumn<T>> all;

  /// The name of the list and its sort, for a screen reader.
  final String caption;

  /// True while the user selects rows: a press on an item changes its checkbox.
  final bool isChoosing;

  /// Gets the index of the first row in view, after each frame of this list and each scroll of the page.
  final ValueChanged<int> onFirstRow;

  /// Starts the selection with a row.
  final ValueChanged<String> onLongPress;

  @override
  State<TableList<T>> createState() => _TableListState<T>();
}

class _TableListState<T> extends State<TableList<T>> with FocusRingState {
  final GlobalKey _items = GlobalKey();
  ScrollPosition? _page;
  bool _hasFocus = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final page = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (page == _page) return;
    _page?.removeListener(_findFirstRow);
    _page = page?..addListener(_findFirstRow);
  }

  @override
  void dispose() {
    _page?.removeListener(_findFirstRow);
    super.dispose();
  }

  void _findFirstRow() {
    final items = _items.currentContext?.findRenderObject();
    if (items is! RenderFlex || !items.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(items);
    if (viewport is! RenderBox) return;
    final top = StickyBar.coverOf(context) - items.localToGlobal(Offset.zero, ancestor: viewport as RenderBox).dy;
    var index = 0;
    for (var item = items.firstChild; item != null; item = items.childAfter(item)) {
      if ((item.parentData! as FlexParentData).offset.dy + item.size.height > top) break;
      index++;
    }
    final count = widget.content.rows.length;
    if (count > 0) widget.onFirstRow(index.clamp(0, count - 1));
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findFirstRow();
    });
    final TableList(:content, :caption, :all) = widget;
    final TableContent(:rows, :skeletons) = content;
    final places = listPlaces(all, content.columns);
    return Semantics(
      role: SemanticsRole.list,
      container: true,
      explicitChildNodes: true,
      label: caption,
      focused: _hasFocus,
      child: Focus(
        focusNode: content.home,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (focused) {
          setState(() => _hasFocus = content.home.hasPrimaryFocus);
          focusChanged(content.home.hasPrimaryFocus);
        },
        child: FocusRing(
          show: showsRing,
          form: FocusRingForm.inside,
          child: Column(
            key: _items,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, row) in rows.indexed)
                FocusAfter(
                  key: ValueKey(content.rowId(row)),
                  home: content.home,
                  accepts: (_) => false,
                  // An item has its own layer, as in a list of Flutter. Thus a scroll of the page does not draw the items again.
                  child: RepaintBoundary(
                    child: _Item(list: widget, row: row, places: places, isLast: index == rows.length - 1),
                  ),
                ),
              if (skeletons > 0)
                SkeletonRegion(
                  key: const ValueKey('skeletons'),
                  label: '',
                  status: MonoLocalizations.of(context).dataTableLoading,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < skeletons; index++)
                        _ItemFrame(
                          isLast: index == skeletons - 1 && !content.hasFooter,
                          fill: context.mono.color.surface,
                          child: _ItemShape(content: content, places: places),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Places<T> = Map<MonoDataTablePlace, List<MonoDataTableColumn<T>>>;

class _ItemFrame extends StatelessWidget {
  const _ItemFrame({required this.isLast, required this.fill, required this.child});

  final bool isLast;
  final Color fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return SmoothBox(
      decoration: BoxDecoration(
        color: fill,
        border: Border(
          bottom: BorderSide(
            color: isLast ? mono.color.lineSubtle.withValues(alpha: 0) : mono.color.lineSubtle,
            width: DataTableGeometry(mono).line,
          ),
        ),
      ),
      // The line has its own space, also when it does not show.
      child: Padding(
        padding: EdgeInsets.only(bottom: DataTableGeometry(mono).line),
        child: child,
      ),
    );
  }
}

class _Item<T> extends StatefulWidget {
  const _Item({required this.list, required this.row, required this.places, required this.isLast});

  final TableList<T> list;
  final T row;
  final _Places<T> places;
  final bool isLast;

  @override
  State<_Item<T>> createState() => _ItemState<T>();
}

class _ItemState<T> extends State<_Item<T>> {
  bool _hovered = false;

  void _onFocus(bool focused) {
    if (!focused || !LastInput.isKey) return;
    // The page scrolls first to show the item. Then the item must not be under the bar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cover = StickyBar.coverOf(context);
      if (cover > 0) bringIntoView(context, margin: cover + context.mono.space.x2, animate: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final _Item(:list, :row, :places, :isLast) = widget;
    final TableList(:content, :isChoosing) = list;
    final TableContent(:onRowOpen, :selectable, :rowActions, :now) = content;
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final id = content.rowId(row);
    final name = content.rowName(row);
    final isOn = content.selected.contains(id);
    final titles = places[MonoDataTablePlace.title]!;
    final spoken = [
      for (final column in titles)
        if (column.isSpoken || column == widget.list.all.first) _textOf(context, column),
      for (final place in [MonoDataTablePlace.status, MonoDataTablePlace.detail, MonoDataTablePlace.value])
        for (final column in places[place]!)
          if (column.isSpoken) spokenValue(context, column, row, now),
    ];
    final onLongPress = selectable && !isChoosing ? () => list.onLongPress(id) : null;
    final longPressHint = onLongPress == null ? null : words.dataTableSelectRow(name);

    Widget look({bool ring = false}) => FocusRing(
      show: ring,
      form: FocusRingForm.inside,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.itemPaddingInline, vertical: geometry.itemPaddingBlock),
        child: Row(
          spacing: geometry.toolbarGap,
          children: [
            if (isChoosing) CheckMark(value: isOn),
            Expanded(
              child: _ItemText(content: content, row: row, places: places),
            ),
          ],
        ),
      ),
    );

    final Widget main;
    if (isChoosing) {
      main = Pressable(
        source: 'checkbox',
        moment: MonoMoment.toggle,
        momentVariant: isOn ? 'off' : 'on',
        focusNode: content.nodeOf(id),
        onFocusChange: _onFocus,
        target: false,
        role: PressRole.none,
        label: words.dataTableSelectRow(name),
        value: joinSpoken(context, spoken.skip(titles.length)),
        checked: isOn,
        onPressed: () => content.onSelect(id, on: !isOn, range: HardwareKeyboard.instance.isShiftPressed),
        builder: (context, state) => look(ring: state.ring),
      );
    } else if (onRowOpen != null) {
      main = Pressable(
        source: 'data-table',
        role: PressRole.link,
        moment: null,
        focusNode: content.nodeOf(id),
        onFocusChange: _onFocus,
        target: false,
        label: joinSpoken(context, spoken),
        onPressed: () => onRowOpen(row),
        onLongPress: onLongPress,
        longPressHint: longPressHint,
        builder: (context, state) => look(ring: state.ring),
      );
    } else {
      main = Semantics(
        container: true,
        label: joinSpoken(context, spoken),
        onLongPress: onLongPress,
        onLongPressHint: longPressHint,
        excludeSemantics: true,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onLongPress: onLongPress, child: look()),
      );
    }
    return Semantics(
      role: SemanticsRole.listItem,
      container: true,
      explicitChildNodes: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: TintedArea(
          tinted: isOn,
          child: _ItemFrame(
            isLast: isLast && !content.hasFooter,
            fill: isOn
                ? mono.color.accentSoft
                : _hovered
                ? mono.color.hover
                : mono.color.hover.withValues(alpha: 0),
            child: Row(
              children: [
                Expanded(child: main),
                if (rowActions != null && !isChoosing)
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: geometry.itemPaddingInline),
                    child: RowMenu(name: words.dataTableRowActions(name), actions: rowActions(row)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _textOf(BuildContext context, MonoDataTableColumn<T> column) => column == widget.list.all.first
      ? widget.list.content.rowName(widget.row)
      : spokenValue(context, column, widget.row, widget.list.content.now);
}

/// The two lines of an item.
class _ItemText<T> extends StatelessWidget {
  const _ItemText({required this.content, required this.row, required this.places});

  final TableContent<T> content;
  final T row;
  final _Places<T> places;

  @override
  Widget build(BuildContext context) {
    final geometry = DataTableGeometry(context.mono);
    Widget line(Widget start, List<MonoDataTableColumn<T>> end) => end.isEmpty
        ? start
        // With a very large text, the end part goes below the start part.
        : FitRow(
            gap: geometry.toolbarGap,
            runGap: geometry.itemGap,
            text: start,
            end: Wrap(
              spacing: geometry.toolbarGap,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final column in end)
                  column.type == TableValueType.number
                      ? ValueLine(columns: [column], row: row, content: content, size: MonoTextSize.body)
                      : CellValue(column: column, row: row, content: content, wraps: true),
              ],
            ),
          );
    final details = places[MonoDataTablePlace.detail]!;
    final values = places[MonoDataTablePlace.value]!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: geometry.itemGap,
      children: [
        line(
          Wrap(
            spacing: geometry.toolbarGap,
            children: [
              for (final column in places[MonoDataTablePlace.title]!)
                CellValue(
                  column: column,
                  row: row,
                  content: content,
                  isIdentifier: column == content.columns.first,
                  wraps: true,
                ),
            ],
          ),
          places[MonoDataTablePlace.status]!,
        ),
        if (details.isNotEmpty || values.isNotEmpty)
          line(
            details.isEmpty
                ? const SizedBox.shrink()
                : ValueLine(columns: details, row: row, content: content, size: MonoTextSize.small),
            values,
          ),
      ],
    );
  }
}

/// The shape of an item that loads, with the height of an item with one line of details.
class _ItemShape<T> extends StatelessWidget {
  const _ItemShape({required this.content, required this.places});

  final TableContent<T> content;
  final _Places<T> places;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final values = places[MonoDataTablePlace.value]!;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: geometry.itemPaddingInline, vertical: geometry.itemPaddingBlock),
      child: Row(
        spacing: geometry.toolbarGap,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: geometry.itemGap,
              children: [
                Row(
                  children: [
                    const Expanded(child: TextShape(size: MonoTextSize.body, widthFactor: 0.75)),
                    if (places[MonoDataTablePlace.status]!.isNotEmpty)
                      // It gives the line the height of a badge.
                      const Visibility.maintain(visible: false, child: MonoBadge('0', dot: true)),
                  ],
                ),
                if (values.isNotEmpty || places[MonoDataTablePlace.detail]!.isNotEmpty)
                  TextShape(
                    size: values.isEmpty ? MonoTextSize.small : MonoTextSize.body,
                    widthFactor: 0.5,
                    atEnd: true,
                  ),
              ],
            ),
          ),
          if (content.rowActions != null) SizedBox.square(dimension: mono.size.controlMd),
        ],
      ),
    );
  }
}
