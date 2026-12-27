import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/clock.dart';
import '../../base/announcer.dart';
import '../../base/bottom_edge.dart';
import '../../base/directed_text.dart';
import '../../base/focus_after.dart';
import '../../base/held_size.dart';
import '../../base/spoken.dart';
import '../../base/tells_when_shown.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/text_match.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../empty_state/empty_state.dart';
import 'data_table_column.dart';
import 'data_table_view.dart';
import 'table_bar.dart';
import 'table_box.dart';
import 'table_cell.dart';
import 'table_list.dart';
import 'table_model.dart';
import 'table_rows.dart';
import 'table_toolbar.dart';

export 'data_table_column.dart'
    show MonoDataTableAmount, MonoDataTableColumn, MonoDataTablePlace, MonoDataTableStatus, MonoDataTableTabletPlace;
export 'data_table_view.dart';

/// The records of an app in a table, and in a list in a window of less than 768 px.
///
/// The app gives the rows and the columns. The table does the search, the filter by status, the sort, the pages, and the
/// selection. When a server does them, give [remote], and load the rows again in [onViewChanged].
///
/// ```dart
/// MonoDataTable<Order>(
///   label: 'Orders',
///   rows: orders,
///   rowId: (order) => order.id,
///   columns: [
///     MonoDataTableColumn.text(id: 'number', header: 'Order', value: (order) => order.number),
///     MonoDataTableColumn.date(id: 'day', header: 'Date', value: (order) => order.day, sortable: true),
///     MonoDataTableColumn.amount(id: 'total', header: 'Total', value: (order) => order.total, sortable: true),
///   ],
///   empty: const MonoDataTableMessage(title: 'Your orders show here'),
///   onRowOpen: (order) => openOrder(order),
/// )
/// ```
///
/// In the table layout, the rows scroll in a box. In the list layout, the page scrolls: put the table in the scroll view of the
/// page. In a place with no scroll view, for example the body of a `Scaffold`, the table scrolls by itself in the two layouts.
class MonoDataTable<T> extends StatefulWidget {
  /// Makes a table.
  const MonoDataTable({
    super.key,
    required this.label,
    this.title,
    this.headingLevel = 2,
    required this.rows,
    required this.rowId,
    this.rowName,
    required this.columns,
    this.state = MonoDataTableState.ready,
    required this.empty,
    this.onRetry,
    this.clock,
    this.searchable,
    this.searchLabel,
    this.searchPlaceholder,
    this.filterable = true,
    this.footer,
    this.view,
    this.initialView = const MonoDataTableView(),
    this.onViewChanged,
    this.remote,
    this.onLoadMore,
    this.loadingMore = false,
    this.filtered = false,
    this.onRemoveFilters,
    this.selectable,
    this.selected,
    this.initialSelected = const {},
    this.onSelectedChanged,
    this.bulkActions = const [],
    this.rowActions,
    this.onRowOpen,
    this.toolbar = const [],
    this.pageSizes = const [25, 50, 100],
    this.layout,
    this.maxHeight,
  });

  /// The name of the table: the records, for example "Orders".
  final String label;

  /// A title that shows at the start of the toolbar.
  final String? title;

  /// The level of the title in the page, from 1 to 6.
  final int headingLevel;

  /// The records. With [remote], the rows of the page that shows.
  final List<T> rows;

  /// The key of a row. It stays the same when the rows change.
  final String Function(T row) rowId;

  /// The name of a row in the names of its controls, for example "order 1048". The default is the text of the first column.
  /// When the first column has only content of the app, give this name or the `semanticValue` of the column.
  final String Function(T row)? rowName;

  /// The columns. The first one identifies the row, and it always shows.
  final List<MonoDataTableColumn<T>> columns;

  /// The state of the rows. The header and the toolbar stay in each state.
  final MonoDataTableState state;

  /// The message of a table with no records: why there are none, and the next step.
  final MonoDataTableMessage empty;

  /// Called by the action of the error. With no value, the error has no action.
  final VoidCallback? onRetry;

  /// Gives the current time, for the current year. Null reads the clock of the device. Give it only in a test.
  final DateTime Function()? clock;

  /// The search field. The default is true when a text column exists.
  final bool? searchable;

  /// The name of the search field, for example "Search orders".
  final String? searchLabel;

  /// The text in the empty search field, for example "Client or number".
  final String? searchPlaceholder;

  /// False: the first status column gives no chips.
  final bool filterable;

  /// The footer with the range and the pages. A table with all its rows on one page has none: true shows it there too. During
  /// the first load, the number of the rows is not known: false then shows no footer.
  final bool? footer;

  /// The view, when the app keeps it.
  final MonoDataTableView? view;

  /// The view at the start, when the table keeps it. Give the last view of the user here, for example with the hidden columns.
  final MonoDataTableView initialView;

  /// Gets each new view. Keep it for the next visit, or load the rows of the server for it.
  final ValueChanged<MonoDataTableView>? onViewChanged;

  /// The numbers of the server, when the server does the search, the filter, the sort, and the pages.
  ///
  /// A phone shows a list with the button Load more in place of the pages, thus it also needs [onLoadMore].
  final MonoDataTableRemote? remote;

  /// With [remote], in the list layout: called to add the next rows to [rows].
  final VoidCallback? onLoadMore;

  /// True while the next rows load.
  final bool loadingMore;

  /// True: a filter of the app applies. With no rows, the table then shows that no row matches.
  final bool filtered;

  /// Called by "Remove the filters". Remove the filters of the app here.
  final VoidCallback? onRemoveFilters;

  /// The user can select rows. The default is true when there are bulk actions.
  ///
  /// On a phone, Back ends the selection before it closes the page.
  final bool? selectable;

  /// The ids of the selected rows, when the app keeps them.
  final Set<String>? selected;

  /// The ids of the selected rows at the start, when the table keeps them.
  final Set<String> initialSelected;

  /// Gets the ids of the selected rows.
  final ValueChanged<Set<String>>? onSelectedChanged;

  /// The actions on the selected rows. The bar shows the ones that fit, and a menu has the others.
  final List<MonoDataTableBulkAction> bulkActions;

  /// The actions of a row, in a menu at its end side. Null: no menu for this row.
  final MonoDataTableRowActions? Function(T row)? rowActions;

  /// Opens the record. The identifier is then a link, and in the list layout the full item.
  final ValueChanged<T>? onRowOpen;

  /// Other controls at the end of the toolbar, for example a button to export the rows.
  ///
  /// For one more filter, use a `MonoMenu` with a `MonoChip.menu`. Give the table only the rows of the value, with [filtered]
  /// true while the filter applies:
  ///
  /// ```dart
  /// MonoMenu(
  ///   label: 'Country',
  ///   groups: [
  ///     MonoMenuChoiceGroup<String>(
  ///       items: [
  ///         const MonoMenuChoice(value: 'all', label: 'All countries'),
  ///         for (final country in countries) MonoMenuChoice(value: country, label: country),
  ///       ],
  ///       value: country,
  ///       onChanged: (value) => setState(() => country = value),
  ///     ),
  ///   ],
  ///   builder: (context, controller) => MonoChip.menu(
  ///     label: 'Country',
  ///     value: country == 'all' ? null : country,
  ///     expanded: controller.isOpen,
  ///     onPressed: controller.toggle,
  ///   ),
  /// )
  /// ```
  ///
  /// A field with a label is too high for the toolbar: put it above the table.
  final List<Widget> toolbar;

  /// The numbers of rows on a page. The first one is the default.
  final List<int> pageSizes;

  /// The layout. With no value, the width of the window sets it.
  final MonoDataTableLayout? layout;

  /// The largest height of the box of the rows. The default is 520 px. Use [double.infinity] to show all the rows of the page.
  final double? maxHeight;

  @override
  State<MonoDataTable<T>> createState() => _MonoDataTableState<T>();
}

/// The number of rows of shapes in the first load: they fill the box.
const int _firstShapes = 11;

class _MonoDataTableState<T> extends State<MonoDataTable<T>> with TellsWhenShown {
  final TableBoxController _box = TableBoxController();
  final FocusNode _rowsNode = FocusNode(debugLabel: 'data table rows');
  final FocusNode _moreNode = FocusNode(debugLabel: 'data table load more');
  final FocusNode _toolbarNode = FocusNode(
    debugLabel: 'data table toolbar',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final Map<String, FocusNode> _links = {};
  final GlobalKey _search = GlobalKey();
  final GlobalKey _place = GlobalKey();

  /// True when the table scrolls by itself in a place with a limited height.
  bool _isLimited = false;

  late MonoDataTableView _ownView = widget.initialView;
  late Set<String> _ownSelected = widget.initialSelected;
  bool _choosing = false;
  bool _hasBulk = false;
  String? _anchor;
  int? _newRow;

  /// The index of the first row in view of the list, and null for a table with columns.
  int? _firstRow;
  ({int count, Object what})? _last;
  int? _askedFor;
  String? _announced;
  String? _announcedSort;
  _Work<T>? _work;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  /// The app can change its list in place, thus each build of the app does the search and the sort again.
  @override
  void didUpdateWidget(MonoDataTable<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _work = null;
  }

  /// The language can change the sort.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _work = null;
  }

  /// The search, the filter, and the sort of all the rows. A change of the selection does not do them again.
  _Work<T> _workFor(_What what, MonoDataTableColumn<T>? statusColumn, MonoFormats formats) {
    if (_work case final work? when work.what == what) return work;
    final MonoDataTable(:rows, :columns, :rowId) = widget;
    final (query, status, sort) = what;
    final found = searchRows(rows, columns, query);
    final filtered = status == null
        ? found
        : [
            for (final row in found)
              if (statusColumn!.value!(row) == status) row,
          ];
    return _work = _Work(
      what: what,
      ids: {for (final row in rows) rowId(row)},
      foundCount: found.length,
      counts: countRows(found, statusColumn),
      matched: sortRows(filtered, columns, sort, formats),
    );
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _box.dispose();
    _rowsNode.dispose();
    _moreNode.dispose();
    _toolbarNode.dispose();
    for (final node in _links.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _onLimit(bool isLimited) {
    if (mounted && isLimited != _isLimited) setState(() => _isLimited = isLimited);
  }

  /// The bulk bar covers the toolbar, thus a control of the toolbar gives its focus to the rows. A popup of the toolbar keeps
  /// the focus until it closes: its button then has the focus again.
  void _onFocus() {
    final focused = FocusManager.instance.primaryFocus;
    if (!mounted || !_hasBulk || !_toolbarNode.hasFocus) return;
    if (focused?.nearestScope == _toolbarNode.nearestScope) _rowsNode.requestFocus();
  }

  /// True when the server gave only the rows of the page of [view], and not also the rows before it.
  bool _hasOnePage(MonoDataTableView view) => widget.remote != null && widget.rows.length <= view.pageSize!;

  FocusNode _nodeOf(String id) => _links[id] ??= FocusNode(debugLabel: 'data table row $id');

  void _setView(MonoDataTableView view) {
    if (widget.view == null) setState(() => _ownView = view);
    widget.onViewChanged?.call(view);
  }

  void _setSelected(Set<String> selected) {
    if (widget.selected == null) setState(() => _ownSelected = selected);
    widget.onSelectedChanged?.call(selected);
  }

  void _clear() {
    _anchor = null;
    setState(() => _choosing = false);
    _setSelected(const {});
  }

  void _tell(String text, {required String? sort, required bool isLoading}) => whenShown(() {
    final before = _announced;
    final hasNewSort = before != null && sort != null && sort != _announcedSort;
    _announced = text;
    _announcedSort = sort;
    // The first text is on the screen. Only a load has no text there for a screen reader. A new sort can give the same range.
    if (hasNewSort) {
      announce(context, joinSpoken(context, [sort, text])!);
    } else if (before == null ? isLoading : before != text) {
      announce(context, text);
    }
  });

  /// After Load more, the first new row gets the focus, when the user is still at the button.
  void _focusNewRow(List<String> ids) {
    final index = _newRow;
    if (index == null || ids.length <= index) return;
    _newRow = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focused = FocusManager.instance.primaryFocus;
      if (focused != null && focused != _moreNode && focused is! FocusScopeNode) return;
      final node = _links[ids[index]];
      (node?.context?.mounted ?? false ? node! : _rowsNode).requestFocus();
    });
  }

  /// The nodes of rows that went away end after the frame.
  void _dropNodes(Set<String> ids) {
    if (_links.length <= ids.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _links.removeWhere((id, node) {
        final isGone = !ids.contains(id) && !(node.context?.mounted ?? false);
        if (isGone) node.dispose();
        return isGone;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final MonoDataTable(:columns, :rows, :rowId, :remote, :bulkActions, :pageSizes, :empty) = widget;
    assert(columns.isNotEmpty, 'The first column identifies the row');
    assert(pageSizes.isNotEmpty, 'A page has a number of rows');
    assert({for (final row in rows) rowId(row)}.length == rows.length, 'Two rows have the same id');
    assert({for (final column in columns) column.id}.length == columns.length, 'Two columns have the same id');
    assert(
      columns.first.isSpoken || widget.rowName != null,
      'The first column has content of the app. It needs a rowName or a semanticValue for the names of the controls of a row',
    );
    assert(
      columns.every((column) => column.isSpoken || column == columns.first || column.place == MonoDataTablePlace.none),
      'A column with content of the app needs a semanticValue for a screen reader, or no place in the list layout',
    );
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final now = (widget.clock ?? deviceNow)();
    final layout =
        widget.layout ??
        switch (MonoWindow.of(context).layout) {
          MonoLayout.phone => MonoDataTableLayout.list,
          MonoLayout.tablet => MonoDataTableLayout.tablet,
          MonoLayout.desktop => MonoDataTableLayout.table,
        };
    final isList = layout == MonoDataTableLayout.list;
    final isTablet = layout == MonoDataTableLayout.tablet;

    // The server can tell that there are rows, and the rows of this page are not there: they load.
    final isWaiting = widget.state == MonoDataTableState.ready && rows.isEmpty && remote != null && remote.total > 0;
    final state = isWaiting ? MonoDataTableState.loading : widget.state;

    var view = cleanView(widget.view ?? _ownView, columns, pageSizes);
    final pageSize = view.pageSize!;
    MonoDataTableView viewWith({int? page, Set<String>? hidden}) => MonoDataTableView(
      search: view.search,
      status: view.status,
      sort: view.sort,
      page: page ?? view.page,
      pageSize: pageSize,
      hidden: hidden ?? view.hidden,
    );

    // In the list, page 3 shows three pages. When the phone turns, the table shows the page of the first row in view.
    final firstRow = _firstRow;
    if (!isList) _firstRow = null;
    if (!isList && firstRow != null && !_hasOnePage(view)) {
      final page = firstRow ~/ pageSize + 1;
      if (page != view.page) {
        view = viewWith(page: page);
        final next = view;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _setView(next);
        });
      }
    }

    /// A change of what the rows are gives the first page.
    void changeRows(MonoDataTableView next) {
      _box.toTop();
      _newRow = null;
      _setView(next);
    }

    MonoDataTableView rowsWith({String? search, (String?,)? status, MonoDataTableSort? sort, int? pageSize}) =>
        MonoDataTableView(
          search: search ?? view.search,
          status: status == null ? view.status : status.$1,
          sort: sort ?? view.sort,
          pageSize: pageSize ?? view.pageSize,
          hidden: view.hidden,
        );

    // The rows: the server did the work, or the table does it here.
    final statusColumn = statusColumnOf(columns);
    final query = searchForm(view.search.trim());
    final work = remote != null ? null : _workFor((query, view.status, view.sort), statusColumn, formats);
    final matched = work?.matched ?? rows;
    final total = remote?.total ?? matched.length;
    final pages = pageCountOf(total, pageSize);
    final page = math.min(view.page, pages);
    final from = (page - 1) * pageSize;
    final isReady = state == MonoDataTableState.ready;
    final isLoading = state == MonoDataTableState.loading;

    // The page does not exist, for example after the removal of the only row of the last page: ask one time for the last one.
    if (remote != null && total > 0 && widget.state == MonoDataTableState.ready && view.page > pages) {
      if (_askedFor != pages) {
        _askedFor = pages;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) _setView(viewWith(page: pages));
        });
      }
    } else {
      _askedFor = null;
    }

    final shown = !isReady
        ? <T>[]
        : isList
        ? (remote == null ? matched.take(page * pageSize).toList() : matched)
        : (remote != null && matched.length <= pageSize ? matched : matched.skip(from).take(pageSize).toList());
    final ids = [for (final row in shown) rowId(row)];
    _focusNewRow(ids);
    _dropNodes(ids.toSet());

    // A load shows as many shapes as there were rows, thus the footer does not move.
    final what = (view.search, view.status, view.sort, pageSize);
    if (shown.isNotEmpty) _last = (count: shown.length, what: what);
    final last = _last;
    final shapes = !isLoading
        ? 0
        : last == null
        ? math.min(pageSize, _firstShapes)
        : last.what == what
        ? last.count
        : math.min(pageSize, last.count);

    // After an error, the counts are not current. While the first rows load, there are no counts.
    final hasCounts = state != MonoDataTableState.error && !(isLoading && rows.isEmpty && remote?.counts == null);
    final counts = !hasCounts ? null : (remote == null ? work!.counts : remote.counts);
    final allCount = !hasCounts ? null : (remote == null ? work!.foundCount : remote.allCount);
    final isFiltered = view.search.trim().isNotEmpty || view.status != null || widget.filtered;

    // The selection. The ids of rows that do not exist now have no effect.
    final selectable = widget.selectable ?? bulkActions.isNotEmpty;
    final chosen = widget.selected ?? _ownSelected;
    final Set<String> selected;
    if (remote != null || !isReady) {
      selected = chosen;
    } else {
      selected = {...chosen.where(work!.ids.contains)};
    }
    final hasBulk = selectable && selected.isNotEmpty;
    if (hasBulk && !_hasBulk) WidgetsBinding.instance.addPostFrameCallback((_) => _onFocus());
    _hasBulk = hasBulk;
    final isChoosing = selectable && (_choosing || hasBulk);
    void select(String id, {required bool on, required bool range}) {
      final changed = range ? rangeOf(ids, _anchor, id) : [id];
      _anchor = id;
      _setSelected(on ? {...selected, ...changed} : selected.difference(changed.toSet()));
    }

    final message = switch (state) {
      MonoDataTableState.loading => null,
      MonoDataTableState.error => MonoDataTableMessage(
        title: words.dataTableErrorTitle,
        text: words.dataTableErrorText,
        action: widget.onRetry == null
            ? null
            : MonoEmptyStateAction(label: words.dataTableRetry, onPressed: widget.onRetry),
      ),
      _ when total > 0 => null,
      _ when !isFiltered => empty,
      _ => MonoDataTableMessage(
        title: words.dataTableNoResultTitle,
        text: words.dataTableNoResultText,
        action: MonoEmptyStateAction(
          label: words.dataTableRemoveFilters,
          onPressed: () {
            changeRows(rowsWith(search: '', status: (null,)));
            widget.onRemoveFilters?.call();
          },
        ),
      ),
    };
    final start = isList && !_hasOnePage(view) ? 0 : from;
    final range = isLoading
        ? words.dataTableLoading
        : total == 0
        ? words.dataTableNoResults
        : words.dataTableRange(formats.number(start + 1), formats.number(start + shown.length), formats.number(total));
    final selectedText = words.dataTableSelectedCount(formats.number(selected.length), selected.length);
    final sort = view.sort;
    final sorted = columns.where((column) => column.id == sort?.column).firstOrNull;
    final sortText = sort == null || sorted == null
        ? null
        : words.dataTableSortedBy(sorted.header, sortWord(words, sort.direction));
    _tell(
      joinSpoken(context, [message?.title ?? range, if (hasBulk) selectedText])!,
      sort: sortText,
      isLoading: isLoading,
    );

    // The user can select each of the numbers of rows. Thus only the smallest one tells that there is one page.
    final isSingle = total <= pageSizes.reduce(math.min);
    final canLoadMore = remote == null || widget.onLoadMore != null;
    assert(
      !isList || !isReady || canLoadMore || start + shown.length >= total,
      'With remote, the list layout of a phone needs onLoadMore, because it has no pages',
    );
    final hasMore = isReady && start + shown.length < total && (canLoadMore || !isList);
    final hasFooter = message == null && (!isSingle || hasMore || (widget.footer ?? (isLoading && total == 0)));

    final visible = [
      for (final column in columns)
        if (column == columns.first || !column.optional || !view.hidden.contains(column.id)) column,
    ];
    MonoDataTableTabletPlace placeOf(MonoDataTableColumn<T> column) =>
        isTablet ? tabletPlaceOf(columns, column) : MonoDataTableTabletPlace.column;
    List<MonoDataTableColumn<T>> at(MonoDataTableTabletPlace place) => [
      for (final column in visible)
        if (placeOf(column) == place) column,
    ];

    final caption = joinSpoken(context, [widget.label, sortText])!;
    final content = TableContent<T>(
      label: widget.label,
      columns: at(MonoDataTableTabletPlace.column),
      below: isTablet ? at(MonoDataTableTabletPlace.below) : const [],
      rows: shown,
      rowId: rowId,
      rowName:
          widget.rowName ??
          (row) => columns.first.semanticValue?.call(row) ?? valueText(columns.first, row, formats, now) ?? '',
      // The table searches for the full query, and a server can search for each of its words.
      marks: remote != null ? queryWords(view.search) : [if (query.isNotEmpty) query],
      now: now,
      sort: sort,
      skeletons: shapes,
      selectable: selectable,
      selected: selected,
      onSelect: select,
      rowActions: widget.rowActions,
      onRowOpen: widget.onRowOpen,
      nodeOf: _nodeOf,
      home: _rowsNode,
      hasFooter: hasFooter,
    );

    // The controls of the toolbar.
    final searchable =
        widget.searchable ?? columns.any((column) => column.type == TableValueType.text && column.searchable);
    final statuses = [...?statusColumn?.statuses.where((status) => status.hasFilter)];
    final chips = widget.filterable && statuses.isNotEmpty
        ? StatusFilter(
            label: statusColumn!.header,
            statuses: statuses,
            value: view.status,
            all: allCount,
            counts: counts,
            onChanged: (status) => changeRows(rowsWith(status: (status,))),
          )
        : null;
    final optional = [
      for (final column in optionalColumns(columns))
        if (placeOf(column) != MonoDataTableTabletPlace.none) column,
    ];
    final sortable = [
      for (final column in columns)
        if (column.sortable) column,
    ];
    void sortBy(MonoDataTableSort next) {
      if (next != sort) changeRows(rowsWith(sort: next));
    }

    // The list has no headers. The tablet layout has this menu only when a column that can sort has no header there.
    final sortMenu = sortable.any((column) => isList || placeOf(column) != MonoDataTableTabletPlace.column)
        ? SortMenu<T>(columns: sortable, sort: sort, onChanged: sortBy)
        : null;
    final hasOther = searchable || chips != null || widget.toolbar.isNotEmpty || (!isList && optional.isNotEmpty);
    final title = widget.title ?? (hasOther || !selectable ? null : widget.label);
    final endControls = [
      ?sortMenu,
      if (isList && selectable)
        MonoButton(
          onPressed: () => setState(() => _choosing = !_choosing),
          // The button keeps its width when its word changes.
          child: HeldSize(
            others: [Text(_choosing ? words.dataTableSelect : words.dataTableDone)],
            child: Text(_choosing ? words.dataTableDone : words.dataTableSelect),
          ),
        ),
      ...widget.toolbar,
      if (!isList && optional.isNotEmpty)
        ColumnsMenu<T>(
          columns: optional,
          hidden: view.hidden,
          onChanged: (hidden) => _setView(viewWith(hidden: hidden)),
        ),
    ];
    final controls = [
      if (title != null)
        Semantics(
          header: true,
          headingLevel: widget.headingLevel,
          child: DirectedText(
            title,
            style: textStyleOf(context, MonoTextSize.body, color: mono.color.fgStrong, weight: mono.fontWeight.strong),
          ),
        ),
      if (searchable)
        if (TableSearch(
              key: _search,
              label: widget.searchLabel ?? words.dataTableSearch,
              placeholder: widget.searchPlaceholder,
              value: view.search,
              onChanged: (search) => changeRows(rowsWith(search: search)),
            )
            case final search)
          isList
              ? // On a phone, the search is on one line with Sort and Select. It gets the rest of the line.
                BarItem.grow(basis: geometry.searchWidth * 0.6, child: search)
              : SizedBox(width: geometry.searchWidth, child: search),
      if (!isList) ?chips,
      // The search of a phone fills its line. With no search, the controls go to the end side as in the other layouts.
      if (isList && searchable)
        ...endControls
      else if (endControls.isNotEmpty)
        BarItem.end(
          child: Wrap(
            spacing: geometry.toolbarGap,
            runSpacing: geometry.toolbarGap,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: endControls,
          ),
        ),
    ];

    Widget part(int order, Widget child) =>
        FocusTraversalOrder(order: NumericFocusOrder(order.toDouble()), child: child);
    Widget goesAway(Widget child) => FocusAfter(home: _rowsNode, accepts: (_) => false, child: child);

    final bulkBar = hasBulk
        ? part(
            1,
            goesAway(
              BulkBar(selected: selected, actions: bulkActions, onClear: _clear, isList: isList, home: _rowsNode),
            ),
          )
        : null;
    final toolbar = controls.isEmpty
        ? null
        : Focus(
            focusNode: _toolbarNode,
            includeSemantics: false,
            descendantsAreTraversable: !hasBulk,
            child: Visibility(
              visible: !hasBulk,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              // A popup of the toolbar gives the focus back to its button.
              maintainFocusability: true,
              child: _Bar(
                child: BarFlow(gap: geometry.toolbarGap, children: controls),
              ),
            ),
          );
    final barLine = BorderSide(color: mono.color.lineSubtle, width: geometry.line);
    final radius = Radius.circular(math.max(0, mono.radius.lg - geometry.line));
    final corners = BorderRadius.vertical(
      top: controls.isEmpty && (!isList || chips == null) ? radius : Radius.zero,
      bottom: hasFooter ? Radius.zero : radius,
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (toolbar != null)
          part(
            0,
            // The toolbar keeps its place below the bulk bar, thus the rows do not move.
            StickyPlace(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  toolbar,
                  if (hasBulk)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(mono.color.accentSoft, mono.color.surface),
                          border: Border(bottom: barLine),
                        ),
                      ),
                    ),
                  if (!isList) ?bulkBar,
                ],
              ),
            ),
          ),
        if (isList && chips != null)
          part(
            2,
            _Bar(
              isRow: true,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: geometry.toolbarPaddingInline),
                child: chips,
              ),
            ),
          ),
        part(
          3,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isList)
                TableRows<T>(
                  content: content,
                  box: _box,
                  caption: caption,
                  maxHeight: widget.maxHeight ?? geometry.viewportMaxHeight,
                  corners: corners,
                  onSort: (column) => sortBy(nextSort(sort, column)),
                  onSelectPage: (on) {
                    _anchor = null;
                    _setSelected(on ? {...selected, ...ids} : selected.difference(ids.toSet()));
                  },
                )
              else if (shown.isNotEmpty || isLoading)
                TableList<T>(
                  content: content,
                  all: columns,
                  caption: caption,
                  isChoosing: isChoosing,
                  onFirstRow: (index) => _firstRow = index,
                  onLongPress: (id) {
                    emitMoment(context, MonoMoment.toggle, source: 'data-table', variant: 'on');
                    select(id, on: true, range: false);
                  },
                ),
              if (message != null) goesAway(TableMessage(message: message, isError: state == MonoDataTableState.error)),
            ],
          ),
        ),
        if (hasFooter)
          part(
            4,
            goesAway(
              isList
                  ? ListFooter(
                      range: range,
                      hasMore: hasMore,
                      loading: widget.loadingMore,
                      focusNode: _moreNode,
                      onLoadMore: () {
                        _newRow = shown.length;
                        remote == null ? _setView(viewWith(page: page + 1)) : widget.onLoadMore?.call();
                      },
                    )
                  : TablePager(
                      range: range,
                      page: page,
                      pages: pages,
                      pageSize: pageSize,
                      pageSizes: pageSizes,
                      isSingle: isSingle,
                      onPage: (page) {
                        _box.toTop();
                        _setView(viewWith(page: page));
                      },
                      onPageSize: (pageSize) => changeRows(rowsWith(pageSize: pageSize)),
                    ),
            ),
          ),
      ],
    );

    final table = Semantics(
      container: true,
      explicitChildNodes: true,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.surface,
            borderRadius: BorderRadius.circular(mono.radius.lg),
            border: Border.all(color: mono.color.line, width: geometry.line),
          ),
          child: Padding(
            padding: EdgeInsets.all(geometry.line),
            child: ClipRRect(
              borderRadius: BorderRadius.all(radius),
              child: StickyBar(bar: isList ? bulkBar : null, line: barLine, child: body),
            ),
          ),
        ),
      ),
    );
    // The table keeps its state when a turn of the phone changes the layout.
    final place = KeyedSubtree(key: _place, child: table);
    // The place of the table has no page that scrolls, for example the body of a page: the table then scrolls by itself. In the
    // table layout too: the box of the rows and the footer can be higher than a low window.
    final scrolls = Scrollable.maybeOf(context, axis: Axis.vertical) == null;
    // On a phone, Back ends the selection first. If not, it closes the page, and the selection is lost.
    return PopScope(
      canPop: !(isList && isChoosing),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isList && isChoosing) selected.isEmpty ? setState(() => _choosing = false) : _clear();
      },
      child: scrolls
          // In a place with no limit of the height, the table has its full height, and a part of the app can come below it.
          ? _Limit(
              onChanged: _onLimit,
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: _isLimited ? BottomEdge.of(context) : 0),
                child: place,
              ),
            )
          : place,
    );
  }
}

/// Tells after the layout if the height of the place has a limit. A `LayoutBuilder` gives an error in a parent that asks for the
/// size of its child, for example in a dialog of Flutter.
class _Limit extends SingleChildRenderObjectWidget {
  const _Limit({required this.onChanged, required super.child});

  final ValueChanged<bool> onChanged;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLimit(onChanged);

  @override
  void updateRenderObject(BuildContext context, _RenderLimit renderObject) => renderObject.onChanged = onChanged;
}

class _RenderLimit extends RenderProxyBox {
  _RenderLimit(this.onChanged);

  ValueChanged<bool> onChanged;
  bool? _told;

  @override
  void performLayout() {
    super.performLayout();
    final isLimited = constraints.hasBoundedHeight;
    if (isLimited == _told) return;
    _told = isLimited;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(isLimited));
  }
}

typedef _What = (String query, String? status, MonoDataTableSort? sort);

/// The result of the search, the filter, and the sort of the rows of the app.
class _Work<T> {
  const _Work({
    required this.what,
    required this.ids,
    required this.foundCount,
    required this.counts,
    required this.matched,
  });

  /// The query, the status, and the sort.
  final _What what;

  /// The keys of all the rows.
  final Set<String> ids;

  /// The number of the rows that the search finds.
  final int foundCount;

  /// The number of these rows for each status.
  final Map<String, int> counts;

  /// The rows with the status, in the sequence of the sort.
  final List<T> matched;
}

/// A bar of the table with its line: the toolbar, or the row of the chips.
class _Bar extends StatelessWidget {
  const _Bar({this.isRow = false, required this.child});

  final bool isRow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.line),
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: isRow ? 0 : geometry.toolbarMinHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isRow ? 0 : geometry.toolbarPaddingInline,
            vertical: geometry.toolbarPaddingBlock,
          ).copyWith(bottom: geometry.toolbarPaddingBlock + geometry.line),
          child: Align(heightFactor: 1, alignment: AlignmentDirectional.centerStart, child: child),
        ),
      ),
    );
  }
}
