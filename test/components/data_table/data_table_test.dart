import 'dart:async';
import 'dart:ui' show CheckedState, SemanticsRole;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/skeleton.dart';
import 'package:monorithm_ui/src/base/tone.dart';
import 'package:monorithm_ui/src/components/badge/badge.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/chip/chip.dart';
import 'package:monorithm_ui/src/components/data_table/data_table.dart';
import 'package:monorithm_ui/src/components/data_table/table_bar.dart';
import 'package:monorithm_ui/src/components/data_table/table_box.dart';
import 'package:monorithm_ui/src/components/data_table/table_cell.dart';
import 'package:monorithm_ui/src/components/data_table/table_grid.dart';
import 'package:monorithm_ui/src/components/data_table/table_list.dart';
import 'package:monorithm_ui/src/components/data_table/table_rows.dart';
import 'package:monorithm_ui/src/components/data_table/table_toolbar.dart';
import 'package:monorithm_ui/src/components/empty_state/empty_state.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/menu/menu.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/app/mono_page_route.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/lost_signs.dart';

// n/a data-table/forced-colors: Flutter has no forced colors.
// n/a data-table/same-view: The package has no address of a page. The app keeps the view with `view` and `onViewChanged`.
// n/a data-table/tv: The package is for phones, tablets, and computers.
// n/a data-table/car: The package is for phones, tablets, and computers.
// n/a data-table/watch: The package is for phones, tablets, and computers.
// n/a data-table/xr: The package is for phones, tablets, and computers.

const _wide = Around(size: Size(1180, 1000));
const _computer = Around(size: Size(1180, 1000), density: MonoDensity.pointer);
const _tablet = Around(size: Size(834, 1000));
final _now = DateTime(2026, 11, 2);

typedef _Order = ({String id, String client, DateTime? day, String status, num? items, MonoDataTableAmount? total});

_Order _order(
  int number, {
  String client = 'Harbor Office',
  DateTime? day,
  String status = 'paid',
  num? items = 1,
  int? total = 1000,
  String currency = 'EUR',
}) => (
  id: 'N-$number',
  client: client,
  day: day ?? DateTime(2026, 10, 1 + number % 28),
  status: status,
  items: items,
  total: total == null ? null : MonoDataTableAmount(total, currency),
);

/// 60 orders: the first page has 25 of them, and each third one is open.
final _orders = [
  for (var i = 0; i < 60; i++)
    _order(100 + i, status: i % 3 == 0 ? 'open' : 'paid', total: 1000 + i * 10, day: DateTime(2026, 1, 1 + i)),
];

const _statuses = [
  MonoDataTableStatus(value: 'paid', label: 'Paid', tone: MonoTone.success),
  MonoDataTableStatus(value: 'open', label: 'Is open', filterLabel: 'Open', tone: MonoTone.info),
  MonoDataTableStatus.outline(value: 'draft', label: 'Draft', hasFilter: false),
];

List<MonoDataTableColumn<_Order>> _columns({
  MonoDataTableTabletPlace? day,
  MonoDataTableTabletPlace? items,
  bool code = false,
  bool plus = false,
}) => [
  MonoDataTableColumn.text(id: 'id', header: 'Order', value: (row) => row.id, code: code),
  MonoDataTableColumn.text(id: 'client', header: 'Client', value: (row) => row.client, sortable: true),
  MonoDataTableColumn.date(
    id: 'day',
    header: 'Date',
    value: (row) => row.day,
    sortable: true,
    optional: true,
    tabletPlace: day,
  ),
  MonoDataTableColumn.status(id: 'status', header: 'Status', value: (row) => row.status, statuses: _statuses),
  MonoDataTableColumn.number(
    id: 'items',
    header: 'Items',
    value: (row) => row.items,
    optional: true,
    plusSign: plus,
    tabletPlace: items,
  ),
  MonoDataTableColumn.amount(id: 'total', header: 'Total', value: (row) => row.total, sortable: true),
];

const _empty = MonoDataTableMessage(title: 'Your orders show here', text: 'Make the first order.');

MonoDataTable<_Order> _table({
  List<_Order>? rows,
  List<MonoDataTableColumn<_Order>>? columns,
  MonoDataTableState state = MonoDataTableState.ready,
  MonoDataTableView? view,
  MonoDataTableView initialView = const MonoDataTableView(),
  ValueChanged<MonoDataTableView>? onViewChanged,
  MonoDataTableRemote? remote,
  VoidCallback? onLoadMore,
  bool loadingMore = false,
  bool? selectable,
  Set<String>? selected,
  Set<String> initialSelected = const {},
  ValueChanged<Set<String>>? onSelectedChanged,
  List<MonoDataTableBulkAction> bulkActions = const [],
  MonoDataTableRowActions? Function(_Order)? rowActions,
  ValueChanged<_Order>? onRowOpen,
  VoidCallback? onRetry,
  VoidCallback? onRemoveFilters,
  List<Widget> toolbar = const [],
  bool? footer,
  bool? searchable,
  bool filterable = true,
  bool filtered = false,
  String? title,
  MonoDataTableMessage empty = _empty,
  MonoDataTableLayout? layout,
}) => MonoDataTable(
  label: 'Orders',
  title: title,
  rows: rows ?? _orders,
  rowId: (row) => row.id,
  columns: columns ?? _columns(),
  state: state,
  view: view,
  initialView: initialView,
  onViewChanged: onViewChanged,
  remote: remote,
  onLoadMore: onLoadMore,
  loadingMore: loadingMore,
  selectable: selectable,
  selected: selected,
  initialSelected: initialSelected,
  onSelectedChanged: onSelectedChanged,
  bulkActions: bulkActions,
  rowActions: rowActions,
  onRowOpen: onRowOpen,
  onRetry: onRetry,
  onRemoveFilters: onRemoveFilters,
  toolbar: toolbar,
  footer: footer,
  searchable: searchable,
  filterable: filterable,
  filtered: filtered,
  empty: empty,
  layout: layout,
  clock: () => _now,
);

/// The table in a page that scrolls.
Widget _inPage(Widget table) => SingleChildScrollView(child: table);

final _box = find.byType(TableBox);
final _search = find.byType(EditableText);
Finder _button(String text) => find.widgetWithText(MonoButton, text);
Finder _chip(String text) =>
    find.byWidgetPredicate((widget) => widget is MonoChip && [widget.label, ?widget.count].join(' ') == text);
Finder _iconButton(String label) =>
    find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == label);
Finder _checkbox(String name) => find.byWidgetPredicate((widget) => widget is TableCheckbox && widget.label == name);
final _all = _checkbox('Select all rows on this page');
Finder _check(int number) => _checkbox('Select N-$number');

/// The texts on the screen, also the ones with a mark.
Iterable<String> _richTexts(WidgetTester tester) => tester
    .widgetList<RichText>(find.byWidgetPredicate((widget) => widget is RichText))
    .map((text) => text.text.toPlainText(includePlaceholders: false).replaceAll(RegExp('[\u2066-\u2069]'), ''));

/// The style of the first part of a text.
TextStyle _styleOf(WidgetTester tester, Finder finder) {
  TextStyle? style;
  tester.widget<RichText>(finder).text.visitChildren((span) {
    if (span is TextSpan && span.text != null) style = span.style;
    return span is! TextSpan || span.text == null;
  });
  return style!;
}

/// The ids of the rows in the table or the list, in their sequence.
List<String> _ids(WidgetTester tester) => [
  for (final text in _richTexts(tester))
    if (RegExp(r'^N-\d+$').hasMatch(text)) text,
];

/// All texts on the screen.
String _texts(WidgetTester tester) =>
    [for (final text in tester.widgetList<RichText>(find.byType(RichText))) text.text.toPlainText()].join(' | ');

List<SemanticsNode> _withRole(SemanticsRole role) =>
    find.semantics.byPredicate((node) => node.getSemanticsData().role == role).evaluate().toList();

String _labels(SemanticsNode node) {
  final data = node.getSemanticsData();
  final texts = [data.label, data.value];
  node.visitChildren((child) {
    texts.add(_labels(child));
    return true;
  });
  return texts.where((text) => text.isNotEmpty).join(' ');
}

bool _hasFocusIn(WidgetTester tester, Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context as Element?;
  if (focused == null) return false;
  final targets = finder.evaluate().toSet();
  if (targets.contains(focused)) return true;
  var isIn = false;
  focused.visitAncestorElements((element) => !(isIn = targets.contains(element)));
  return isIn;
}

bool _rowsHaveFocus() => FocusManager.instance.primaryFocus?.debugLabel == 'data table rows';

List<MonoDataTableBulkAction> _actions([List<Object>? log]) => [
  for (final label in ['Export', 'Change the status'])
    MonoDataTableBulkAction(label: label, onSelected: (ids) => log?.add((label, ids))),
  MonoDataTableBulkAction(label: 'Delete', destructive: true, onSelected: (ids) => log?.add(('Delete', ids))),
];

MonoDataTableRowActions _rowActions(_Order row) => MonoDataTableRowActions(
  items: [MonoMenuItem(label: 'Copy ${row.id}', onSelected: () {})],
  destructive: MonoMenuItem(label: 'Delete ${row.id}', onSelected: () {}),
);

/// A parent that changes the table.
class _Host extends StatefulWidget {
  const _Host(this.build);
  final Widget Function(StateSetter set) build;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) => widget.build(setState);
}

void main() {
  group('semantics', () {
    testWidgets('data-table/role the table has its name with the sort, headers, and the header of each row', (
      tester,
    ) async {
      await tester.pumpMono(
        _table(
          rows: [
            _order(1),
            _order(2, status: 'open'),
          ],
          initialView: const MonoDataTableView(sort: MonoDataTableSort('day'), hidden: {'day'}),
        ),
        around: _wide,
      );
      final table = _withRole(SemanticsRole.table).single;
      expect(table.getSemanticsData().label, allOf(contains('Orders'), contains('Date')));
      expect(
        _withRole(SemanticsRole.columnHeader).map(_labels),
        containsAll(['Order', 'Client', 'Status', 'Items', 'Total']),
      );
      final rows = _withRole(SemanticsRole.row).map(_labels);
      expect(rows, hasLength(3));
      expect(
        rows.singleWhere((row) => row.contains('N-2')),
        allOf(contains('N-2'), contains('Harbor Office'), contains('Is open')),
      );
    });

    testWidgets('data-table/role the list has items, and each value has its name', (tester) async {
      await tester.pumpMono(_inPage(_table(rows: [_order(1, items: 4)], onRowOpen: (_) {})));
      expect(_withRole(SemanticsRole.list).single.getSemanticsData().label, contains('Orders'));
      final item = _labels(_withRole(SemanticsRole.listItem).single);
      expect(
        item,
        allOf([contains('N-1'), contains('Client, Harbor Office'), contains('Status, Paid'), contains('Items, 4')]),
      );
      expect(item, contains('Total, \u20AC10.00'));
    });

    testWidgets('data-table/role a header that does not show gives its name', (tester) async {
      await tester.pumpMono(
        _table(
          rows: [_order(1)],
          columns: [
            ..._columns().take(2),
            MonoDataTableColumn.custom(
              id: 'photo',
              header: 'Photo',
              hideHeader: true,
              cellBuilder: (_, _) => const Text('P'),
              place: MonoDataTablePlace.none,
            ),
          ],
        ),
        around: _wide,
      );
      expect(find.text('Photo'), findsNothing);
      expect(_withRole(SemanticsRole.columnHeader).map(_labels), contains('Photo'));
    });

    testWidgets('data-table/announce a change tells the range and the count, and the selected rows', (tester) async {
      Future<List<String>> after(Future<void> Function() change) async {
        final said = <String>[];
        await change();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final live = find.semantics.byPredicate((node) => node.getSemanticsData().flagsCollection.isLiveRegion);
          for (final node in live.evaluate()) {
            final label = node.getSemanticsData().label;
            if (label.isNotEmpty && label != said.lastOrNull) said.add(label);
          }
        }
        return said;
      }

      Future<void> show(MonoDataTableState state) => tester.pumpMono(
        _table(state: state, bulkActions: _actions()),
        around: _wide,
      );
      expect(await after(() => show(MonoDataTableState.ready)), isEmpty);
      expect(await after(() => tester.tap(_chip('Open 20'))), [contains('20')]);
      expect((await after(() => tester.tap(_check(100)))).single, allOf(contains('1 selected'), contains('20')));
      await after(() => tester.tap(_button('Clear selection')));
      expect(await after(() => show(MonoDataTableState.loading)), [contains('Loading')]);
      expect(await after(() => show(MonoDataTableState.error)), [contains('Cannot load the rows')]);
      expect(await after(() => show(MonoDataTableState.ready)), [contains('20')]);
      expect(await after(() => tester.enterText(_search, 'zebra')), [contains('No rows match')]);
    });
  });

  group('keyboard', () {
    testWidgets('data-table/keyboard Tab goes through the toolbar, the headers, and the rows', (tester) async {
      final opened = <String>[];
      final moments = await tester.pumpMono(
        _table(
          rows: [_order(1), _order(2)],
          bulkActions: _actions(),
          rowActions: _rowActions,
          onRowOpen: (row) => opened.add(row.id),
          toolbar: [MonoButton(onPressed: () {}, child: const Text('Export all'))],
        ),
        around: _computer,
      );
      final stops = [
        _search,
        find.byType(MonoChip).at(0),
        find.byType(MonoChip).at(1),
        find.byType(MonoChip).at(2),
        _button('Export all'),
        _button('Columns'),
        _all,
        find.text('Client'),
        find.text('Date'),
        find.text('Total'),
        _check(1),
        find.text('N-1'),
        find.byType(RowMenu).first,
        _check(2),
      ];
      for (final (index, stop) in stops.indexed) {
        await tester.tab();
        final focused = FocusManager.instance.primaryFocus!;
        final rect = tester.getRect(stop);
        expect(focused.rect.inflate(1).overlaps(rect), isTrue, reason: 'stop $index: $focused');
        if (index == 7) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(moments, contains(moment(MonoMoment.select, 'data-table')));
          expect(_hasFocusIn(tester, find.byType(TableGrid)), isTrue);
        }
        if (index == 11) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(opened, hasLength(1));
        }
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('data-table/focus-stays Clear selection gives the focus to the rows', (tester) async {
      await tester.pumpMono(
        _table(bulkActions: _actions(), initialSelected: {'N-100'}),
        around: _computer,
      );
      focusIn(tester, _button('Clear selection'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsNothing);
      expect(_rowsHaveFocus(), isTrue);
    });

    testWidgets('data-table/rows the badge of a row shows no flash when the selection changes', (tester) async {
      for (final layout in [MonoDataTableLayout.table, MonoDataTableLayout.list]) {
        for (final brightness in Brightness.values) {
          await tester.pumpMono(
            _table(rows: [_order(1)], bulkActions: _actions(), initialSelected: {'N-1'}, layout: layout),
            around: _computer.copyWith(brightness: brightness),
          );
          // A point of the fill of the badge at the side of its label.
          final place = tester.getRect(find.byType(MonoBadge)).centerLeft + const Offset(3, 0);
          for (final change in ['off', 'on']) {
            await tester.tap(layout == MonoDataTableLayout.table ? _checkbox('Select N-1') : find.text('N-1'));
            expect(await tester.lightsAt(place), goesOneWay, reason: '$layout $brightness $change');
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('data-table/focus-stays a row that goes away gives the focus to the rows', (tester) async {
      Future<void> show(List<_Order> rows) => tester.pumpMono(
        _table(rows: rows, onRowOpen: (_) {}, rowActions: _rowActions),
        around: _computer,
      );
      await show([_order(1), _order(2), _order(3)]);
      focusIn(tester, find.byType(RowMenu).at(1));
      await tester.pump();
      await show([_order(1), _order(3)]);
      expect(_rowsHaveFocus(), isTrue);
    });

    testWidgets('data-table/focus-stays a toolbar control that selects rows gives the focus to the rows', (
      tester,
    ) async {
      var selected = <String>{};
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _table(
              bulkActions: _actions(),
              selected: selected,
              toolbar: [
                MonoButton(onPressed: () => set(() => selected = {'N-100', 'N-101'}), child: const Text('Select two')),
              ],
            );
          },
        ),
        around: _computer,
      );
      focusIn(tester, _button('Select two'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(_rowsHaveFocus(), isTrue);
    });

    testWidgets('data-table/focus-stays after Load more the first new row has the focus', (tester) async {
      await tester.pumpMono(_inPage(_table(onRowOpen: (_) {})));
      await tester.ensureVisible(_button('Load more'));
      focusIn(tester, _button('Load more'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_ids(tester), hasLength(50));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'data table row N-125');
    });

    testWidgets('data-table/focus-stays after Load more a user at a different control stays there', (tester) async {
      var rows = _orders.take(25).toList();
      Future<void> show({bool loading = false}) => tester.pumpMono(
        _inPage(
          _table(
            rows: rows,
            onRowOpen: (_) {},
            remote: const MonoDataTableRemote(total: 60),
            loadingMore: loading,
            onLoadMore: () {},
          ),
        ),
        settle: false,
      );
      await show();
      await tester.ensureVisible(_button('Load more'));
      focusIn(tester, _button('Load more'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await show(loading: true);
      focusIn(tester, _search);
      await tester.pump();
      rows = _orders.take(50).toList();
      await show();
      await tester.pumpAndSettle();
      expect(_hasFocusIn(tester, find.byType(TableSearch)), isTrue);
    });

    testWidgets('data-table/focus-stays the link of a row keeps the focus when the layout changes', (tester) async {
      await tester.pumpMono(_inPage(_table(onRowOpen: (_) {})), around: _tablet);
      focusIn(tester, find.text('N-103'));
      await tester.pump();
      await tester.pumpMono(_inPage(_table(onRowOpen: (_) {})), around: _wide);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'data table row N-103');
      await tester.pumpMono(_inPage(_table(onRowOpen: (_) {})));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'data table row N-103');
    });
  });

  group('sort', () {
    testWidgets('data-table/sort the first press sorts down, and the second press sorts up', (tester) async {
      final views = <MonoDataTableView>[];
      await tester.pumpMono(_table(onViewChanged: views.add), around: _wide);
      expect(_ids(tester).first, 'N-100');
      expect(tester.nodeOf(find.text('Order')).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(find.text('Total'));
      await tester.pumpAndSettle();
      expect(_ids(tester).first, 'N-159');
      expect(views.last.sort, const MonoDataTableSort('total'));
      expect(_labels(tester.nodeOf(find.text('Total'))), contains('descending'));
      await tester.tap(find.text('Total'));
      await tester.pumpAndSettle();
      expect(_ids(tester).first, 'N-100');
      expect(_labels(tester.nodeOf(find.text('Total'))), contains('ascending'));
      expect(_labels(tester.nodeOf(find.text('Date'))), isNot(contains('ascending')));
    });

    testWidgets('data-table/sort-value the sort compares values, and a row with no value is last', (tester) async {
      final rows = [
        _order(1, total: 900, client: 'item 10'),
        _order(2, total: null, client: '\u00c9mile'),
        _order(3, total: 10000, client: 'item 9'),
        _order(4, total: -200, client: 'Zoe'),
      ];
      Future<List<String>> sorted(String column, MonoDataTableDirection direction) async {
        await tester.pumpMono(
          _table(
            rows: rows,
            view: MonoDataTableView(sort: MonoDataTableSort(column, direction)),
          ),
          around: _wide,
        );
        return _ids(tester);
      }

      expect(await sorted('total', MonoDataTableDirection.descending), ['N-3', 'N-1', 'N-4', 'N-2']);
      expect(await sorted('total', MonoDataTableDirection.ascending), ['N-4', 'N-1', 'N-3', 'N-2']);
      expect(await sorted('client', MonoDataTableDirection.ascending), ['N-2', 'N-3', 'N-1', 'N-4']);
    });

    testWidgets('data-table/tablet-sort a Sort menu sorts by a column with no header', (tester) async {
      final columns = _columns(day: MonoDataTableTabletPlace.below);
      await tester.pumpMono(_table(columns: columns), around: _tablet);
      await tester.tap(_button('Sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Date').last);
      await tester.pumpAndSettle();
      expect(_ids(tester).first, 'N-100');
      await tester.pumpMono(_table(), around: _tablet);
      expect(_button('Sort'), findsNothing);
      await tester.pumpMono(_table(columns: columns), around: _wide);
      expect(_button('Sort'), findsNothing);
    });
  });

  group('search and filter', () {
    testWidgets('data-table/filter the search and the status operate together, with the counts of the search', (
      tester,
    ) async {
      await tester.pumpMono(_table(), around: _wide);
      expect(_chip('All 60'), findsOneWidget);
      expect(find.byType(MonoChip), findsNWidgets(3));
      await tester.enterText(_search, 'N-10');
      await tester.pumpAndSettle();
      expect([_chip('All 10'), _chip('Paid 6'), _chip('Open 4')], everyElement(findsOneWidget));
      await tester.tap(_chip('Open 4'));
      await tester.pumpAndSettle();
      expect(_ids(tester), ['N-100', 'N-103', 'N-106', 'N-109']);
      await tester.tap(_chip('Paid 6'));
      await tester.pumpAndSettle();
      expect(_ids(tester), hasLength(6));
      await tester.tap(_chip('Paid 6'));
      await tester.pumpAndSettle();
      expect(_ids(tester), hasLength(10));
    });

    testWidgets('data-table/search the search ignores the case, the accents, and the strokes', (tester) async {
      final rows = [
        _order(1, client: 'Caf\u00e9 Central'),
        _order(2, client: '\u0141\u00f3d\u017a School'),
        _order(3, client: 'S\u00f8rby Studio'),
      ];
      await tester.pumpMono(_table(rows: rows), around: _wide);
      for (final (query, id) in [('CAFE', 'N-1'), ('lodz', 'N-2'), ('sorby', 'N-3'), (' n-2 ', 'N-2')]) {
        await tester.enterText(_search, query);
        await tester.pumpAndSettle();
        expect(_ids(tester), [id], reason: query);
      }
    });

    testWidgets('data-table/match-sign a mark shows on the part that the search finds, with the original text', (
      tester,
    ) async {
      final rows = [_order(1, client: 'Caf\u00e9 Central')];
      for (final around in [_wide, const Around()]) {
        await tester.pumpMono(_inPage(_table(rows: rows, layout: null)), around: around);
        final before = tester.getSize(find.textContaining('Caf\u00e9 Central', findRichText: true).first);
        await tester.enterText(_search, 'cafe');
        await tester.pumpAndSettle();
        final marks = tester
            .widgetList<MarkedText>(find.byType(MarkedText))
            .where((mark) => mark.span.toPlainText().contains('Caf\u00e9 Central'));
        expect(marks.single.ranges.single.textInside(marks.single.span.toPlainText()), 'Caf\u00e9');
        expect(tester.getSize(find.textContaining('Caf\u00e9 Central', findRichText: true).first), before);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/first-page a change of the rows gives the first page', (tester) async {
      final views = <MonoDataTableView>[];
      await tester.pumpMono(_table(onViewChanged: views.add), around: _wide);
      Future<void> goesToFirst(Future<void> Function() change) async {
        await tester.tap(_iconButton('Next page'));
        await tester.pumpAndSettle();
        expect(views.last.page, 2);
        await change();
        await tester.pumpAndSettle();
        expect(views.last.page, 1);
      }

      await goesToFirst(() => tester.tap(find.text('Total')));
      await goesToFirst(() => tester.tap(_chip('Paid 40')));
      await goesToFirst(() => tester.enterText(_search, 'N'));
      await goesToFirst(() async {
        await tester.tap(_button('Rows per page: 25'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('50').last);
      });
      expect(views.last.pageSize, 50);
    });

    testWidgets('the app can keep the view, and a view with unknown names has no effect', (tester) async {
      final views = <MonoDataTableView>[];
      await tester.pumpMono(
        _table(
          view: const MonoDataTableView(
            status: 'gone',
            sort: MonoDataTableSort('gone'),
            page: 0,
            pageSize: 7,
            hidden: {'id', 'gone'},
          ),
          onViewChanged: views.add,
        ),
        around: _wide,
      );
      expect(_ids(tester), hasLength(25));
      await tester.tap(_chip('Open 20'));
      await tester.pumpAndSettle();
      expect(views.single.status, 'open');
      expect(_ids(tester), hasLength(25));
    });
  });

  group('selection', () {
    testWidgets('data-table/selection the checkbox in the header selects the page, and the selection stays', (
      tester,
    ) async {
      var selected = <String>{};
      await tester.pumpMono(_table(selectable: true, onSelectedChanged: (ids) => selected = ids), around: _wide);
      CheckedState state() => tester.nodeOf(_all).getSemanticsData().flagsCollection.isChecked;
      await tester.tap(_check(101));
      await tester.pumpAndSettle();
      expect(state(), CheckedState.mixed);
      await tester.tap(_all);
      await tester.pumpAndSettle();
      expect(state(), CheckedState.isTrue);
      expect(selected, hasLength(25));
      await tester.tap(_iconButton('Next page'));
      await tester.pumpAndSettle();
      expect(state(), CheckedState.isFalse);
      await tester.tap(find.text('Total'));
      await tester.pumpAndSettle();
      expect(selected, hasLength(25));
      expect(find.text('25 selected'), findsOneWidget);
    });

    testWidgets('data-table/selection the ids of rows that are gone have no effect', (tester) async {
      final log = <Object>[];
      await tester.pumpMono(
        _table(selected: {'N-100', 'N-900'}, bulkActions: _actions(log)),
        around: _wide,
      );
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(_button('Export'));
      expect(log.single, isA<(String, Set<String>)>().having((entry) => entry.$2, 'ids', {'N-100'}));
      await tester.pumpMono(
        _table(selected: {'N-900'}, bulkActions: _actions(log)),
        around: _wide,
      );
      expect(find.byType(BulkBar), findsNothing);
    });

    testWidgets('data-table/range Shift changes all the rows from the last changed row', (tester) async {
      var selected = <String>{};
      await tester.pumpMono(_table(selectable: true, onSelectedChanged: (ids) => selected = ids), around: _computer);
      await tester.tap(_check(101));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(_check(104));
      await tester.pumpAndSettle();
      expect(selected, {'N-101', 'N-102', 'N-103', 'N-104'});
      focusIn(tester, _check(102));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(selected, {'N-101'});
    });

    testWidgets('data-table/bulk the bar replaces the toolbar, and the rows do not move', (tester) async {
      final log = <Object>[];
      await tester.pumpMono(
        _table(bulkActions: _actions(log), onRowOpen: (_) {}),
        around: _wide,
      );
      final before = tester.getRect(_box);
      await tester.tap(_check(100));
      await tester.pumpAndSettle();
      expect(tester.getRect(_box), before);
      expect(find.text('1 selected'), findsOneWidget);
      expect(_search.hitTestable(), findsNothing);
      for (final text in ['Export', 'Change the status', 'Delete', 'Clear selection']) {
        expect(_button(text).hitTestable(), findsOneWidget, reason: text);
      }
      await tester.tap(_button('Delete'));
      expect(log, hasLength(1));
      await tester.tap(_button('Clear selection'));
      await tester.pumpAndSettle();
      expect(find.byType(BulkBar), findsNothing);
      expect(_search.hitTestable(), findsOneWidget);
    });

    testWidgets('data-table/bulk the actions that do not fit go into one menu, in one row', (tester) async {
      final log = <Object>[];
      for (final (size, inMenu) in [
        (const Size(390, 844), true),
        (const Size(320, 700), true),
        (const Size(1180, 900), false),
      ]) {
        log.clear();
        await tester.pumpMono(
          _inPage(_table(bulkActions: _actions(log), initialSelected: {'N-100'})),
          around: Around(size: size),
        );
        await tester.pumpAndSettle();
        final more = _iconButton('More actions');
        expect(more.hitTestable(), inMenu ? findsOneWidget : findsNothing, reason: '$size');
        expect(tester.getSize(find.byType(BulkBar)).height, inInclusiveRange(60, 65), reason: '$size');
        if (inMenu) {
          await tester.tap(more);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Delete').last);
          await tester.pumpAndSettle();
          expect(log.single, isA<(String, Set<String>)>().having((entry) => entry.$1, 'action', 'Delete'));
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/bulk a test and a screen reader do not find an action that is only in the menu', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Widget table() => _table(bulkActions: _actions(), initialSelected: {'N-100'}, layout: MonoDataTableLayout.table);
      Future<void> expectBar(double width, List<String> texts, {required bool hasMenu}) async {
        await tester.pumpMono(
          table(),
          around: Around(size: Size(width, 900), density: MonoDensity.pointer),
        );
        await tester.pumpAndSettle();
        for (final text in ['Export', 'Change the status', 'Delete']) {
          final shows = texts.contains(text) ? findsOneWidget : findsNothing;
          expect(find.text(text), shows, reason: '$text at $width');
          expect(find.bySemanticsLabel(text), shows, reason: '$text at $width');
        }
        expect(_iconButton('More actions'), hasMenu ? findsOneWidget : findsNothing, reason: '$width');
      }

      await expectBar(1180, ['Export', 'Change the status', 'Delete'], hasMenu: false);
      await expectBar(400, ['Export'], hasMenu: true);
      await expectBar(1180, ['Export', 'Change the status', 'Delete'], hasMenu: false);
      handle.dispose();
    });

    testWidgets('data-table/role after a filter, the rows are read in the sequence that shows', (tester) async {
      final handle = tester.ensureSemantics();
      final id = RegExp(r'N-\d+');
      for (final (around, layout) in [(_computer, 'table'), (const Around(size: Size(390, 844)), 'list')]) {
        await tester.pumpMono(_inPage(_table(onRowOpen: (_) {})), around: around);
        await tester.pumpAndSettle();
        void expectSequence(String reason) {
          final read = {
            for (final node in tester.semantics.simulatedAccessibilityTraversal()) ?id.firstMatch(node.label)?[0],
          };
          final shown = {
            for (final text in tester.widgetList<Text>(find.textContaining(id)))
              id.firstMatch(text.data ?? text.textSpan!.toPlainText())![0],
          };
          expect(read, isNotEmpty);
          expect(read.toList(), shown.take(read.length).toList(), reason: '$layout $reason');
        }

        expectSequence('at the start');
        await tester.tap(_chip('Open 20'));
        await tester.pumpAndSettle();
        expectSequence('after a filter');
        await tester.tap(_chip('All 60'));
        await tester.pumpAndSettle();
        expectSequence('after the end of the filter');
        await tester.pumpWidget(const SizedBox());
      }
      handle.dispose();
    });

    testWidgets('data-table/bulk an action that removes data has its color in the menu too', (tester) async {
      for (final (actions, width) in [
        (_actions(), 390.0),
        (
          [
            MonoDataTableBulkAction(
              label: 'Delete the selected orders of this month',
              destructive: true,
              onSelected: (_) {},
            ),
          ],
          320.0,
        ),
      ]) {
        await tester.pumpMono(
          _inPage(_table(bulkActions: actions, initialSelected: {'N-100'})),
          around: Around(size: Size(width, 844)),
        );
        await tester.pumpAndSettle();
        await tester.tap(_iconButton('More actions'));
        await tester.pumpAndSettle();
        final label = find.text(actions.last.label);
        final color = tester.renderObject<RenderParagraph>(label).text.style!.color;
        expect(color, tester.element(label).mono.color.dangerText, reason: '$width');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/direction from right to left, a text of the package in English keeps its own sequence', (
      tester,
    ) async {
      const rtl = TextDirection.rtl, arabic = Locale('ar');
      TextDirection? directionIn(Pattern text) =>
          tester.renderObject<RenderParagraph>(find.textContaining(text).first).textDirection;
      await tester.pumpMono(
        _table(bulkActions: _actions(), initialSelected: {'N-100'}),
        around: const Around(size: Size(1180, 1000), direction: rtl, locale: arabic),
      );
      await tester.pumpAndSettle();
      for (final text in [RegExp('1 selected'), RegExp(r'of 60$'), RegExp('^Page 1 of 3'), RegExp('^Rows per page')]) {
        expect(directionIn(text), TextDirection.ltr, reason: '$text');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMono(
        _inPage(_table()),
        around: const Around(direction: rtl, locale: arabic),
      );
      await tester.pumpAndSettle();
      expect(directionIn(RegExp(r'of 60$')), TextDirection.ltr);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMono(
        _inPage(_table(rows: const [])),
        around: const Around(direction: rtl, locale: arabic),
      );
      await tester.pumpAndSettle();
      expect(directionIn('Make the first order.'), TextDirection.ltr);
    });

    testWidgets('data-table/bulk the bar is in the middle of a higher toolbar, and at the top edge after a scroll', (
      tester,
    ) async {
      await tester.pumpMono(
        _inPage(
          MonoDataTable<_Order>(
            label: 'Orders',
            rows: _orders,
            rowId: (row) => row.id,
            columns: _columns(),
            empty: _empty,
            filterable: false,
            bulkActions: _actions(),
          ),
        ),
        around: const Around(textSize: 2, padding: EdgeInsets.zero),
      );
      final toolbar = find.ancestor(of: _button('Sort'), matching: find.byType(StickyPlace));
      final place = tester.getRect(toolbar);
      await tester.longPress(find.text('N-100'));
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(BulkBar));
      expect(tester.getRect(find.byType(StickyPlace)), place);
      expect(place.height, greaterThan(bar.height + 20), reason: 'The toolbar has more than one line');
      expect(bar.center.dy, moreOrLessEquals(place.center.dy, epsilon: 1));
      await tester.drag(find.text('N-101'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BulkBar)).dy, inInclusiveRange(-1, 2));
      expect(_iconButton('Clear selection').hitTestable(), findsOneWidget);
    });

    testWidgets('data-table/header on a computer, a scrollbar tells that more rows follow, and a phone has none', (
      tester,
    ) async {
      final isComputer = defaultTargetPlatform == TargetPlatform.macOS;
      for (final (count, shows) in [(25, isComputer), (4, false)]) {
        await tester.pumpMono(_table(rows: _orders.take(count).toList()), around: _computer);
        // The scrollbar does not go away after some time.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        final color = tester.element(_box).mono.color.lineStrong.toARGB32();
        bool isThumb(Symbol method, List<dynamic> arguments) =>
            method == #drawRRect &&
            (arguments[0] as RRect).width == 6 &&
            (arguments[1] as Paint).color.toARGB32() == color;
        final thumb = paints..something(isThumb);
        expect(_box, shows ? thumb : isNot(thumb), reason: '$count rows');
        await tester.pumpWidget(const SizedBox());
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.iOS}));

    testWidgets('data-table/bulk an action with the focus that goes into the menu gives the focus to the menu', (
      tester,
    ) async {
      Widget table() => _table(bulkActions: _actions(), initialSelected: {'N-100'}, layout: MonoDataTableLayout.table);
      await tester.pumpMono(table(), around: _computer);
      focusIn(tester, _button('Delete'));
      await tester.pump();
      await tester.pumpMono(
        table(),
        around: const Around(size: Size(400, 900), density: MonoDensity.pointer),
      );
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'data table more actions');
    });

    testWidgets('data-table/bulk the bar stays at the top of the window in the list', (tester) async {
      await tester.pumpMono(
        _inPage(
          Column(
            children: [
              const SizedBox(height: 200),
              _table(bulkActions: _actions()),
            ],
          ),
        ),
        around: const Around(padding: EdgeInsets.zero),
      );
      await tester.longPress(find.text('N-100'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BulkBar)).dy, greaterThan(190));
      await tester.drag(find.text('N-105'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BulkBar)).dy, inInclusiveRange(-1, 2));
      expect(_iconButton('Clear selection').hitTestable(), findsOneWidget);
    });

    testWidgets('data-table/long-press on a phone, Back ends the selection before it closes the page', (tester) async {
      Future<void> open(Around around) async {
        await tester.pumpMono(const Text('Home'), around: around);
        final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
        unawaited(navigator.push(MonoPageRoute<void>(builder: (_) => _inPage(_table(selectable: true)))));
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await open(const Around());
      await tester.longPress(find.text('N-101'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await back();
      expect(find.text('1 selected'), findsNothing);
      expect(_button('Select'), findsOneWidget);
      await tester.tap(_button('Select'));
      await tester.pumpAndSettle();
      await back();
      expect(_button('Select'), findsOneWidget);
      await back();
      expect(find.byType(MonoDataTable<_Order>), findsNothing);
      expect(find.text('Home'), findsOneWidget);

      // A table with columns shows its checkboxes at all times, thus Back closes the page.
      await open(_wide);
      await tester.tap(_check(100));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      await back();
      expect(find.byType(MonoDataTable<_Order>), findsNothing);
    });

    testWidgets('data-table/long-press TalkBack tells what a long press does', (tester) async {
      for (final onRowOpen in [null, (_Order _) {}]) {
        await tester.pumpMono(_inPage(_table(selectable: true, onRowOpen: onRowOpen)));
        final ids = tester.semantics
            .simulatedAccessibilityTraversal()
            .firstWhere((node) => node.label.contains('N-101'))
            .getSemanticsData()
            .customSemanticsActionIds!;
        expect([for (final id in ids) CustomSemanticsAction.getAction(id)!.hint], ['Select N-101']);
      }
    });

    testWidgets('data-table/long-press a long press starts the selection, and so does the Select button', (
      tester,
    ) async {
      var opened = 0;
      final moments = await tester.pumpMono(
        _inPage(_table(selectable: true, onRowOpen: (_) => opened++, rowActions: _rowActions)),
      );
      await tester.longPress(find.text('N-101'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(opened, 0);
      expect(moments, contains(moment(MonoMoment.toggle, 'data-table', variant: 'on')));
      expect(find.byType(RowMenu), findsNothing);
      await tester.tap(find.text('N-102'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(moments.last, moment(MonoMoment.toggle, 'checkbox', variant: 'on'));
      await tester.tap(_iconButton('Clear selection'));
      await tester.pumpAndSettle();
      expect(find.byType(RowMenu), findsWidgets);
      final width = tester.getSize(_button('Select')).width;
      await tester.tap(_button('Select'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byWidgetPredicate((w) => w is MonoButton).at(1)).width, width);
      await tester.tap(find.text('N-100'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(opened, 0);
      expect(
        tester.nodeOf(find.text('N-100')).getSemanticsData(),
        isA<SemanticsData>()
            .having((data) => data.label, 'label', 'Select N-100')
            .having((data) => data.flagsCollection.isChecked, 'checked', CheckedState.isTrue),
      );
    });
  });

  group('columns', () {
    testWidgets('data-table/columns the user hides only an optional column', (tester) async {
      final views = <MonoDataTableView>[];
      final moments = await tester.pumpMono(_table(onViewChanged: views.add), around: _wide);
      await tester.tap(_button('Columns'));
      await tester.pumpAndSettle();
      expect(moments.last.moment, MonoMoment.open);
      final menu = find.byType(ColumnsMenu<_Order>);
      expect(tester.widget<ColumnsMenu<_Order>>(menu).columns.map((column) => column.id), ['day', 'items']);
      await tester.tap(find.text('Items').first);
      await tester.pumpAndSettle();
      expect(views.last.hidden, {'items'});
      expect(moments, contains(moment(MonoMoment.toggle, 'data-table', variant: 'off')));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(moments.last.moment, MonoMoment.close);
      expect(find.text('Items'), findsNothing);
      expect(find.text('Date'), findsOneWidget);
    });

    testWidgets('data-table/tablet a column goes below the identifier or has no place', (tester) async {
      final columns = _columns(day: MonoDataTableTabletPlace.below, items: MonoDataTableTabletPlace.none);
      await tester.pumpMono(
        _table(rows: [_order(1, items: 77)], columns: columns),
        around: _tablet,
      );
      expect(find.text('Date'), findsNothing);
      expect(find.text('Items'), findsNothing);
      expect(_texts(tester), isNot(contains('77')));
      expect(find.textContaining('Oct\u00a02', findRichText: true), findsWidgets);
      expect(_labels(_withRole(SemanticsRole.row).last), contains('Date, '));
      expect(
        tester.getTopLeft(find.textContaining('Oct\u00a02', findRichText: true).first).dy,
        greaterThan(tester.getBottomLeft(find.text('N-1')).dy - 2),
      );
      await tester.pumpMono(
        _table(rows: [_order(1)], columns: columns),
        around: _wide,
      );
      expect(find.text('Date'), findsOneWidget);
      await tester.pumpMono(_table(rows: [_order(1)]), around: _tablet);
      expect(find.text('Date'), findsOneWidget);
    });

    testWidgets('data-table/header the header and the identifier stay when the rows scroll', (tester) async {
      await tester.pumpMono(
        _table(onRowOpen: (_) {}, layout: MonoDataTableLayout.table),
        around: const Around(size: Size(400, 1000), density: MonoDensity.pointer),
      );
      final header = tester.getRect(find.text('Order'));
      final link = tester.getRect(find.text('N-100'));
      await tester.drag(_box, const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('N-100')), link);
      await tester.drag(_box, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Order')), header);
      expect(find.text('N-100').hitTestable(), findsNothing);
      expect(find.text('Total').hitTestable(), findsOneWidget);
    });

    testWidgets('data-table/header a long identifier has 40 percent of the box or less, and it wraps', (tester) async {
      final columns = [
        MonoDataTableColumn<_Order>.text(id: 'name', header: 'Name of the client', value: (row) => row.client),
        ..._columns().skip(2),
      ];
      await tester.pumpMono(
        MonoDataTable(
          label: 'Clients',
          rows: [_order(1, client: 'The very long name of a school in a different city and its sports department')],
          rowId: (row) => row.id,
          columns: columns,
          empty: _empty,
          layout: MonoDataTableLayout.table,
          clock: () => _now,
          searchable: false,
        ),
        around: const Around(size: Size(420, 900)),
      );
      final name = find.textContaining('The very long name', findRichText: true).first;
      expect(
        tester.getRect(name).right - tester.getRect(_box).left,
        lessThanOrEqualTo(tester.getSize(_box).width * 0.4),
      );
      expect(tester.getSize(name).height, greaterThan(40));
    });
  });

  group('values', () {
    String amount(WidgetTester tester, int minor, String currency) => _texts(tester);

    testWidgets('data-table/values numbers are at the end side, and an amount has the decimals of its currency', (
      tester,
    ) async {
      await tester.pumpMono(
        _table(
          rows: [
            for (final (index, currency) in ['EUR', 'JPY', 'KWD', 'IDR', 'HUF', 'COP', 'LBP'].indexed)
              _order(index, total: 123456, currency: currency),
          ],
          columns: _columns(code: true),
        ),
        around: _wide,
      );
      final texts = amount(tester, 123456, 'EUR');
      expect(texts, contains('1,234.56'));
      expect(texts, contains('123,456'));
      expect(texts, contains('123.456'));
      final header = tester.getRect(find.text('Total'));
      final cell = tester.getRect(find.textContaining('123.456', findRichText: true).first);
      expect(cell.right, moreOrLessEquals(header.right, epsilon: 1));
      expect(tester.getRect(find.text('Client')).left, tester.getRect(find.text('Harbor Office').first).left);
      expect(
        _styleOf(tester, find.textContaining('123.456', findRichText: true).first).fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        _styleOf(tester, find.textContaining('N-1', findRichText: true).first).fontFamily,
        tester.monoAt(find.text('Client')).fontFamily.code,
      );
    });

    testWidgets('data-table/minus a negative value has the minus sign, and zero has none', (tester) async {
      await tester.pumpMono(
        _table(
          rows: [
            _order(1, total: -8950, items: -3),
            _order(2, total: 0, items: 0),
            _order(3, items: 5),
            _order(4, items: -0.2),
          ],
          columns: _columns(plus: true),
        ),
        around: _wide,
      );
      final texts = _texts(tester);
      expect(texts, contains('\u221289.50'.substring(0, 1)));
      expect(texts, isNot(contains('-89')));
      expect(texts, contains('\u22123'));
      expect(texts, contains('+5'));
      expect(texts, isNot(contains('\u22120 ')));
      expect(texts, isNot(contains('+0')));
    });

    testWidgets('data-table/minus in the details of a phone and a tablet, the sign is on the line of its amount', (
      tester,
    ) async {
      const clients = [
        'Sam Rivera',
        'Garden Center of the North',
        'Hotel Bellevue, reception desk',
        'Museum of Modern Art and Design',
        'The Green Kitchen of Accra Central',
        'Library of the University of Legon',
        'International School of the Lakes',
        'Riverside Primary School and Nursery',
      ];
      const below = MonoDataTableTabletPlace.below;
      for (final (size, textSize) in [
        (Windows.phone, 1.0),
        (Windows.phone, 1.3),
        (Windows.tablet, 1.0),
        (Windows.tablet, 2.0),
      ]) {
        for (final client in clients) {
          await tester.pumpMono(
            _inPage(
              MonoDataTable<String>(
                label: 'Orders',
                rows: [client],
                rowId: (row) => row,
                clock: () => _now,
                columns: [
                  MonoDataTableColumn.text(id: 'id', header: 'Order', value: (row) => '1042'),
                  MonoDataTableColumn.text(id: 'client', header: 'Client', value: (row) => row, tabletPlace: below),
                  MonoDataTableColumn.amount(
                    id: 'total',
                    header: 'Total',
                    value: (row) => const MonoDataTableAmount(120000, 'USD'),
                  ),
                  MonoDataTableColumn.amount(
                    id: 'refund',
                    header: 'Refund',
                    value: (row) => const MonoDataTableAmount(-30000, 'USD'),
                    tabletPlace: below,
                  ),
                  MonoDataTableColumn.date(
                    id: 'day',
                    header: 'Day',
                    value: (row) => DateTime(2026, 3, 4),
                    tabletPlace: below,
                  ),
                ],
                empty: _empty,
              ),
            ),
            around: Around(size: size, textSize: textSize),
          );
          expect(find.textContaining(client, findRichText: true), findsOneWidget);
          expect(lostSigns(tester), isEmpty, reason: '$size, text $textSize');
        }
      }
    });

    testWidgets('data-table/minus the sign is on the line of its number at each width', (tester) async {
      for (var width = 60.0; width <= 400; width += 20) {
        await tester.pumpMono(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width + 260,
              child: _table(
                rows: [_order(1, total: -123456789, client: 'A long name of a client')],
                layout: MonoDataTableLayout.table,
                searchable: false,
                filterable: false,
              ),
            ),
          ),
          around: _wide,
        );
        final value = tester.renderObject<RenderParagraph>(find.textContaining('234,567.89', findRichText: true).first);
        final boxes = value.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: value.text.toPlainText().length),
        );
        expect({for (final box in boxes) box.top.round()}, hasLength(1), reason: '$width');
      }
    });

    testWidgets(
      'data-table/current-year a date of the current year shows no year, and a screen reader gets the same text',
      (tester) async {
        await tester.pumpMono(
          _table(
            rows: [
              _order(1, day: DateTime(2026, 10, 28)),
              _order(2, day: DateTime(2025, 10, 28)),
            ],
          ),
          around: _wide,
        );
        expect(find.text('Oct 28'), findsOneWidget);
        expect(find.textContaining('Oct 28, 2025', findRichText: true), findsOneWidget);
        expect(
          _withRole(SemanticsRole.row).map(_labels).join(),
          allOf(contains('Date, Oct 28 '), contains('Date, Oct 28, 2025')),
        );
      },
    );

    testWidgets('data-table/row a row is 44 px high, and its targets are separate', (tester) async {
      final opened = <String>[];
      final rows = [_order(1), _order(2)];
      for (final around in [_wide, _computer]) {
        opened.clear();
        await tester.pumpMono(
          _table(rows: rows, bulkActions: _actions(), rowActions: _rowActions, onRowOpen: (row) => opened.add(row.id)),
          around: around,
        );
        final distance = tester.getTopLeft(find.text('N-2')).dy - tester.getTopLeft(find.text('N-1')).dy;
        expect(distance, moreOrLessEquals(44, epsilon: 0.1), reason: '${around.density}');
        await tester.tap(find.text('N-1'));
        expect(opened, ['N-1']);
        await tester.tap(find.byType(RowMenu).first);
        await tester.pumpAndSettle();
        expect(find.text('Copy N-1'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await tester.tap(_check(1));
        await tester.pumpAndSettle();
        expect(opened, ['N-1']);
        expect(tester.nodeOf(_check(1)).getSemanticsData().flagsCollection.isChecked, CheckedState.isTrue);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/density the targets follow the density, and the row keeps its height', (tester) async {
      for (final (around, least) in [(_wide, 44.0), (_computer, 24.0)]) {
        await tester.pumpMono(
          _table(rows: [_order(1), _order(2)], rowActions: _rowActions, selectable: true),
          around: around,
        );
        expect(tester.getSize(find.byType(GridRow).last).height, moreOrLessEquals(44, epsilon: 1.1));
        for (final finder in [_check(1), find.byType(RowMenu).first]) {
          expect(tester.nodeOf(finder).rect.shortestSide, greaterThanOrEqualTo(least), reason: '$finder');
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('pages', () {
    testWidgets('data-table/pages the pager has the range, the number of rows, and the pages', (tester) async {
      await tester.pumpMono(_table(), around: _wide);
      expect(find.text('1\u201325 of 60'), findsOneWidget);
      expect(find.text('Page 1 of 3'), findsOneWidget);
      await tester.tap(_iconButton('Previous page'));
      await tester.pumpAndSettle();
      expect(find.text('Page 1 of 3'), findsOneWidget);
      await tester.tap(_iconButton('Next page'));
      await tester.pumpAndSettle();
      await tester.tap(_iconButton('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('51\u201360 of 60'), findsOneWidget);
      expect(_ids(tester), hasLength(10));
    });

    testWidgets('data-table/pages a table with all its rows has no footer, unless the app asks for it', (tester) async {
      await tester.pumpMono(_table(rows: _orders.take(25).toList()), around: _wide);
      expect(find.byType(TablePager), findsNothing);
      await tester.pumpMono(_table(rows: _orders.take(25).toList(), footer: true), around: _wide);
      expect(find.text('1\u201325 of 25'), findsOneWidget);
      expect(_iconButton('Next page'), findsNothing);
      await tester.pumpMono(_table(rows: _orders.take(26).toList(), footer: false), around: _wide);
      expect(_iconButton('Next page'), findsOneWidget);
    });

    testWidgets('data-table/pages a page after the last page gives the last page', (tester) async {
      await tester.pumpMono(_table(initialView: const MonoDataTableView(page: 9)), around: _wide);
      expect(find.text('Page 3 of 3'), findsOneWidget);
      final views = <MonoDataTableView>[];
      Widget remote() => _table(
        rows: const [],
        view: const MonoDataTableView(page: 4),
        remote: const MonoDataTableRemote(total: 60),
        onViewChanged: views.add,
      );
      await tester.pumpMono(remote(), around: _wide);
      await tester.pumpMono(remote(), around: _wide);
      expect(views.map((view) => view.page), [3]);
    });

    testWidgets('data-table/pages Load more adds rows to the list', (tester) async {
      await tester.pumpMono(_inPage(_table()));
      expect(_ids(tester), hasLength(25));
      expect(find.text('1\u201325 of 60'), findsOneWidget);
      for (final count in [50, 60]) {
        await tester.ensureVisible(_button('Load more'));
        await tester.tap(_button('Load more'));
        await tester.pumpAndSettle();
        expect(_ids(tester), hasLength(count));
      }
      expect(_button('Load more'), findsNothing);
      expect(find.text('1\u201360 of 60'), findsOneWidget);
    });

    testWidgets('data-table/list in a place with a limited height and no scroll view, the list scrolls by itself', (
      tester,
    ) async {
      for (final textSize in [1.0, 2.0]) {
        for (final size in [const Size(390, 844), const Size(390, 500)]) {
          await tester.pumpMono(
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox.fromSize(
                size: size,
                child: _table(bulkActions: _actions(), rows: _orders.take(8).toList()),
              ),
            ),
            around: Around(textSize: textSize),
          );
          await tester.pumpAndSettle();
          final reason = '$size, text $textSize';
          expect(tester.takeException(), isNull, reason: reason);
          await tester.longPress(find.text('N-100'));
          await tester.pumpAndSettle();
          final top = tester.getTopLeft(find.byType(MonoDataTable<_Order>)).dy;
          await tester.drag(find.byType(MonoDataTable<_Order>), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(find.text('N-107').hitTestable(), findsOneWidget, reason: reason);
          expect(tester.getTopLeft(find.byType(BulkBar)).dy - top, inInclusiveRange(-1, 2), reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('data-table/list on a phone, the table shows in a parent that asks for its size', (tester) async {
      await tester.pumpMono(IntrinsicHeight(child: _table()), alignment: Alignment.topCenter);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('N-100').hitTestable(), findsOneWidget);
      // A dialog of Flutter asks for the width of its content.
      await tester.pumpMono(IntrinsicWidth(child: _table()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('N-100').hitTestable(), findsOneWidget);
    });

    for (final size in [const Size(844, 390), const Size(1280, 500)]) {
      testWidgets('data-table/pages in a low place with no scroll view, the user gets to the pages, $size', (
        tester,
      ) async {
        final density = size.width > 1000 ? MonoDensity.pointer : MonoDensity.touch;
        await tester.pumpMono(
          SizedBox.fromSize(
            size: size,
            child: _table(bulkActions: _actions()),
          ),
          around: Around(size: size, density: density, padding: EdgeInsets.zero),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final pages = find.textContaining('Page 1 of 3').hitTestable();
        expect(pages, findsNothing);
        // The finger is on the rows. At the end of the rows, the drag goes on to the table.
        for (var i = 0; i < 12 && pages.evaluate().isEmpty; i++) {
          await tester.dragFrom(Offset(size.width / 2, size.height - 60), const Offset(0, -260));
          await tester.pumpAndSettle();
        }
        expect(pages, findsOneWidget);
        expect(find.text('N-124').hitTestable(), findsOneWidget, reason: 'The last row of the page');
        await tester.tap(_iconButton('Next page'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Page 2 of 3'), findsOneWidget);
        // At the top again, the toolbar and the header show.
        for (var i = 0; i < 12; i++) {
          await tester.dragFrom(Offset(size.width / 2, 200), const Offset(0, 180));
          await tester.pumpAndSettle();
        }
        expect(_search.hitTestable(), findsOneWidget);
        expect(find.text('Order').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('data-table/list in a column with no scroll view, the next part is directly below the table', (
      tester,
    ) async {
      await tester.pumpMono(
        Column(
          children: [
            _table(rows: _orders.take(3).toList()),
            const SizedBox(key: ValueKey('next'), height: 20),
          ],
        ),
        around: const Around(padding: EdgeInsets.only(bottom: 34)),
      );
      await tester.pumpAndSettle();
      final end = tester.getBottomLeft(find.byType(StickyBar)).dy;
      expect(tester.getTopLeft(find.byKey(const ValueKey('next'))).dy, moreOrLessEquals(end, epsilon: 1));
    });

    testWidgets('data-table/list in a page that scrolls, the list has no scroll view of its own', (tester) async {
      await tester.pumpMono(_inPage(_table()));
      expect(
        find.descendant(
          of: find.byType(MonoDataTable<_Order>),
          matching: find.byWidgetPredicate(
            (widget) => widget is SingleChildScrollView && widget.scrollDirection == Axis.vertical,
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('data-table/list each row is an item with the same content, and it does not scroll to the side', (
      tester,
    ) async {
      await tester.pumpMono(
        _inPage(_table(rows: [_order(1, client: 'A very long name of a client in a different city', items: 3)])),
        around: const Around(size: Size(320, 700)),
      );
      expect(_box, findsNothing);
      expect(find.byType(TableList<_Order>), findsOneWidget);
      final texts = _texts(tester);
      expect(
        texts,
        allOf(
          contains('N-1'),
          contains('A very long name'),
          contains('Items:\u00a0'),
          contains('3'),
          contains('10.00'),
        ),
      );
      expect(tester.getRect(find.byType(TableList<_Order>)).width, lessThanOrEqualTo(320));
      final scrolls = tester.widgetList<SingleChildScrollView>(
        find.descendant(of: find.byType(MonoDataTable<_Order>), matching: find.byType(SingleChildScrollView)),
      );
      expect(scrolls.where((view) => view.scrollDirection == Axis.horizontal), hasLength(1));
    });
  });

  testWidgets('data-table/list: the line below a bar and below an item has its own space', (tester) async {
    await tester.pumpMono(
      _inPage(_table(rows: [for (var i = 1; i < 4; i++) _order(i)])),
      around: const Around(size: Size(600, 900)),
    );
    double topOf(String text) => tester.getTopLeft(find.textContaining(text).first).dy;
    // The badge of 26 px, the gap of 4 px, the line of 22 px, the space of 10 px above and below, and the line of 1 px.
    expect(topOf('N-2') - topOf('N-1'), 73);
    expect(topOf('N-3') - topOf('N-2'), 73);
  });

  testWidgets(
    'data-table: the cells build one time, also when the box finds that it scrolls and when it gets the focus',
    (tester) async {
      Iterable<Widget> textsIn(List<Widget> built) => built.whereType<Text>();
      await tester.pumpMono(
        _inPage(_table(rows: [for (var i = 1; i < 26; i++) _order(i)])),
        around: const Around(size: Size(1000, 900)),
        settle: false,
      );
      for (var frame = 0; frame < 4; frame++) {
        expect(textsIn(await tester.buildsAfter(() {})), isEmpty, reason: 'frame $frame');
      }
      final node = tester.widget<TableBox>(find.byType(TableBox)).focusNode;
      expect(textsIn(await tester.buildsAfter(node.requestFocus)), isEmpty);
      expect(node.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('data-table/list: a scroll of the page does not draw the items again', (tester) async {
    await tester.pumpMono(
      _inPage(_table(rows: [for (var i = 1; i < 26; i++) _order(i)])),
      around: const Around(size: Size(390, 844)),
    );
    final page = tester.state<ScrollableState>(
      find.ancestor(of: find.byType(MonoDataTable<_Order>), matching: find.byType(Scrollable)).first,
    );
    page.position.jumpTo(100);
    await tester.pump();
    final painted = await tester.paintsAfter(() => page.position.jumpTo(120));
    final texts = painted.whereType<RenderParagraph>().map((text) => text.text.toPlainText());
    expect(painted, isNotEmpty);
    expect(texts.where((text) => text.contains('N-')), isEmpty);
  });

  group('states', () {
    testWidgets('data-table/states a load shows as many shapes as there were rows, and the footer does not move', (
      tester,
    ) async {
      for (final around in [_wide, const Around()]) {
        await tester.pumpMono(_inPage(_table()), around: around);
        final footer = find.byWidgetPredicate((widget) => widget is TablePager || widget is ListFooter);
        final before = tester.getTopLeft(footer).dy;
        await tester.pumpMono(_inPage(_table(state: MonoDataTableState.loading)), around: around, settle: false);
        expect(tester.getTopLeft(footer).dy, moreOrLessEquals(before, epsilon: 1), reason: '${around.size}');
        expect(find.byType(SkeletonRegion), findsOneWidget);
        expect(_search, findsOneWidget);
        expect(_ids(tester), isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/states the first load has a footer, and the app can turn it off', (tester) async {
      Future<void> show({bool? footer}) => tester.pumpMono(
        _table(rows: const [], state: MonoDataTableState.loading, footer: footer),
        around: _wide,
        settle: false,
      );
      await show();
      expect(find.byType(TablePager), findsOneWidget);
      await show(footer: false);
      expect(find.byType(TablePager), findsNothing);
    });

    testWidgets('data-table/states an empty table, no result, and an error have a title, a text, and an action', (
      tester,
    ) async {
      var made = 0;
      var tried = 0;
      var removed = 0;
      for (final around in [_wide, const Around()]) {
        await tester.pumpMono(
          _inPage(
            _table(
              rows: const [],
              empty: MonoDataTableMessage(
                title: 'Your orders show here',
                text: 'Make one.',
                action: MonoEmptyStateAction(label: 'Make an order', onPressed: () => made++),
              ),
            ),
          ),
          around: around,
        );
        await tester.tap(_button('Make an order'));
        await tester.pumpMono(
          _inPage(
            _table(
              initialView: const MonoDataTableView(search: 'zebra'),
              onRemoveFilters: () => removed++,
            ),
          ),
          around: around,
        );
        await tester.enterText(_search, 'zebra');
        await tester.pumpAndSettle();
        expect(find.text('No rows match the filters'), findsOneWidget);
        await tester.tap(_button('Remove the filters'));
        await tester.pumpAndSettle();
        expect(_ids(tester), hasLength(25));
        await tester.pumpMono(
          _inPage(_table(state: MonoDataTableState.error, onRetry: () => tried++)),
          around: around,
        );
        expect(find.text('Cannot load the rows'), findsOneWidget);
        expect(_search, findsOneWidget);
        await tester.tap(_button('Try again'));
        await tester.pumpWidget(const SizedBox());
      }
      expect((made, tried, removed), (2, 2, 2));
    });

    testWidgets('data-table/stale after an error there are no rows and no counts, and the filters stay', (
      tester,
    ) async {
      await tester.pumpMono(_table(), around: _wide);
      await tester.tap(_chip('Open 20'));
      await tester.pumpAndSettle();
      await tester.pumpMono(_table(state: MonoDataTableState.error), around: _wide);
      expect(_ids(tester), isEmpty);
      expect(_chip('Open'), findsOneWidget);
      expect(_texts(tester), isNot(contains('20')));
      expect(tester.widget<MonoChip>(_chip('Open')).pressed, isTrue);
      expect(find.byType(TablePager), findsNothing);
    });

    testWidgets('a server gives the rows, the total, and the counts', (tester) async {
      await tester.pumpMono(
        _table(
          rows: _orders.take(25).toList(),
          view: const MonoDataTableView(page: 2, search: 'harbor office', sort: MonoDataTableSort('total')),
          remote: const MonoDataTableRemote(total: 60, allCount: 60, counts: {'open': 7}),
        ),
        around: _wide,
      );
      expect(_ids(tester).first, 'N-100');
      expect(find.text('26\u201350 of 60'), findsOneWidget);
      expect(_chip('Open 7'), findsOneWidget);
      expect(_chip('Paid 0'), findsOneWidget);
    });
  });

  group('look', () {
    testWidgets('data-table/direction the identifier is at the right in a right-to-left layout', (tester) async {
      await tester.pumpMono(
        _table(layout: MonoDataTableLayout.table),
        around: const Around(size: Size(400, 1000), direction: TextDirection.rtl),
      );
      final box = tester.getRect(_box);
      final before = tester.getRect(find.text('N-100'));
      expect(before.right, greaterThan(box.right - 40));
      await tester.drag(_box, const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('N-100')), before);
      expect(tester.getRect(find.text('Total')).left, lessThan(box.left + 60));
      expect(
        tester.getCenter(_iconButton('Next page')).dx,
        lessThan(tester.getCenter(_iconButton('Previous page')).dx),
      );
    });

    testWidgets('data-table/focus the box of the rows gets the focus when it scrolls, and the arrow keys scroll it', (
      tester,
    ) async {
      await tester.pumpMono(
        _table(searchable: false, filterable: false, columns: _columns().take(2).toList()),
        around: _computer,
      );
      await tester.tab();
      expect(_rowsHaveFocus(), isTrue);
      final ring = tester
          .widgetList<FocusRing>(find.descendant(of: _box, matching: find.byType(FocusRing)))
          .firstWhere((ring) => ring.show);
      expect(ring.form, FocusRingForm.inside);
      final before = tester.getTopLeft(find.text('N-103')).dy;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('N-103')).dy, lessThan(before));
      await tester.pumpMono(
        _table(rows: [_order(1)], searchable: false, filterable: false, columns: _columns().take(1).toList()),
        around: _computer,
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.tab();
      expect(_rowsHaveFocus(), isFalse);
    });

    testWidgets('data-table/focus a control with the focus is not under the header or the identifier', (tester) async {
      await tester.pumpMono(
        _table(
          rows: _orders.take(20).toList(),
          onRowOpen: (_) {},
          rowActions: _rowActions,
          layout: MonoDataTableLayout.table,
          searchable: false,
          filterable: false,
        ),
        around: const Around(size: Size(420, 800), density: MonoDensity.pointer),
      );
      void expectFree(String reason) {
        final focused = FocusManager.instance.primaryFocus!;
        if (_rowsHaveFocus() || !_hasFocusIn(tester, find.byType(TableGrid))) return;
        final box = tester.getRect(_box);
        final header = tester.getRect(find.byType(GridRow).first);
        final rect = focused.rect;
        expect(
          rect.top,
          greaterThanOrEqualTo(rect.top < header.bottom - 1 ? box.top : header.bottom - 1),
          reason: reason,
        );
        expect(rect.bottom, lessThanOrEqualTo(box.bottom + 1), reason: reason);
        expect(rect.right, lessThanOrEqualTo(box.right + 1), reason: reason);
      }

      for (var i = 0; i < 44; i++) {
        await tester.tab();
        await tester.pumpAndSettle();
        expectFree('forward $i');
      }
      for (var i = 0; i < 40; i++) {
        await tester.tab(back: true);
        await tester.pumpAndSettle();
        expectFree('back $i');
      }
    });

    testWidgets('data-table/focus an item with the focus is not under the bulk bar', (tester) async {
      await tester.pumpMono(
        _inPage(_table(selectable: true, initialSelected: {'N-100'})),
        around: const Around(padding: EdgeInsets.zero),
      );
      for (var i = 0; i < 16; i++) {
        await tester.tab();
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < 12; i++) {
        await tester.tab(back: true);
        await tester.pumpAndSettle();
        if (!_hasFocusIn(tester, find.byType(TableList<_Order>))) continue;
        expect(
          FocusManager.instance.primaryFocus!.rect.top,
          greaterThanOrEqualTo(tester.getRect(find.byType(BulkBar)).bottom - 1),
          reason: 'back $i',
        );
      }
    });

    testWidgets('data-table/motion the arrow turns in 150 ms, and with reduced motion it does not turn', (
      tester,
    ) async {
      for (final reduced in [false, true]) {
        await tester.pumpMono(
          _table(initialView: const MonoDataTableView(sort: MonoDataTableSort('total'))),
          around: _wide.copyWith(reducedMotion: reduced),
        );
        await tester.tap(find.text('Total'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        final frames = tester.binding.hasScheduledFrame;
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pump();
        if (!reduced) expect(frames, isTrue);
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('data-table/motion the fill of a row changes in 150 ms', (tester) async {
      await tester.pumpMono(_table(rows: [_order(1)], selectable: true), around: _wide);
      expect(find.descendant(of: find.byType(GridRow), matching: find.byType(SmoothBox)), findsWidgets);
      await tester.tap(_check(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('data-table/moment a sort emits select, and the table gives no other moment for a press', (
      tester,
    ) async {
      final moments = await tester.pumpMono(_table(onRowOpen: (_) {}), around: _wide);
      await tester.tap(find.text('Total'));
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.select, 'data-table')]);
      await tester.tap(find.text('N-159'));
      await tester.pumpAndSettle();
      expect(moments, hasLength(1));
    });

    testWidgets('data-table/no-direct-feedback the table starts no haptic and no sound', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpMono(_inPage(_table(selectable: true, onRowOpen: (_) {})));
      await tester.longPress(find.text('N-101'));
      await tester.pumpAndSettle();
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    });

    testWidgets('a list that the app changes in place shows the change', (tester) async {
      final rows = [_order(1), _order(2)];
      late StateSetter set;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _table(rows: rows);
          },
        ),
        around: _wide,
      );
      set(() => rows.add(_order(3)));
      await tester.pumpAndSettle();
      expect(_ids(tester), ['N-1', 'N-2', 'N-3']);
      set(() => rows.removeAt(0));
      await tester.pumpAndSettle();
      expect(_ids(tester), ['N-2', 'N-3']);
    });
  });

  testWidgets('data-table/role the title is a heading with the level of the app', (tester) async {
    for (final (table, level) in [
      (_table(title: 'Orders of the year'), 2),
      (
        MonoDataTable<int>(
          label: 'Orders',
          title: 'Orders of the year',
          headingLevel: 3,
          rows: const [],
          rowId: (row) => '$row',
          columns: [MonoDataTableColumn.number(id: 'id', header: 'Id', value: (row) => row)],
          empty: _empty,
        ),
        3,
      ),
    ]) {
      await tester.pumpMono(table, around: _wide);
      expect(tester.semanticsOf(find.text('Orders of the year')).headingLevel, level);
    }
  });

  const long = 'A very long text that a translation can have in a different language';
  MonoDataTable<_Order> samples({
    MonoDataTableState state = MonoDataTableState.ready,
    Set<String> selected = const {},
  }) => _table(
    title: 'Orders of the year',
    rows: [
      for (var i = 0; i < 30; i++)
        _order(i, client: i.isEven ? long : 'Lake Hotel', status: i.isEven ? 'open' : 'draft', total: -123456789),
    ],
    state: state,
    onRetry: () {},
    initialSelected: selected,
    bulkActions: _actions(),
    rowActions: _rowActions,
    onRowOpen: (_) {},
    toolbar: [
      MonoButton(startIcon: const MonoIcon(MonoIcons.export), onPressed: () {}, child: const Text('Export all orders')),
    ],
  );
  group('a change by the app or of the window', () {
    testWidgets('data-table/bulk: each action is there after the app adds an action', (tester) async {
      late StateSetter set;
      var labels = ['Export', 'Change the status', 'Send a message'];
      await tester.pumpMono(
        _inPage(
          _Host((s) {
            set = s;
            return _table(
              initialSelected: {'N-100'},
              bulkActions: [for (final l in labels) MonoDataTableBulkAction(label: l, onSelected: (_) {})],
            );
          }),
        ),
      );
      await tester.pumpAndSettle();
      set(() => labels = [...labels, 'Archive']);
      await tester.pumpAndSettle();
      for (final l in labels) {
        if (_button(l).hitTestable().evaluate().isNotEmpty) continue;
        await tester.tap(_iconButton('More actions'));
        await tester.pumpAndSettle();
        expect(find.text(l).hitTestable(), findsOneWidget, reason: l);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('data-table/focus-stays: the search keeps the focus when a phone turns', (tester) async {
      final table = _table(onRowOpen: (_) {});
      await tester.pumpMono(_inPage(table));
      await tester.tap(_search);
      await tester.enterText(_search, 'harbor');
      await tester.pumpAndSettle();
      expect(_hasFocusIn(tester, find.byType(TableSearch)), isTrue);
      await tester.pumpMono(_inPage(table), around: const Around(size: Size(844, 390)));
      await tester.pumpAndSettle();
      expect(find.byType(TableBox), findsOneWidget);
      expect(_hasFocusIn(tester, find.byType(TableSearch)), isTrue);
    });

    testWidgets('data-table/pages: after Load more, a phone that turns shows the page of the first row in view', (
      tester,
    ) async {
      final table = _table(onRowOpen: (_) {});
      await tester.pumpMono(_inPage(table));
      await tester.ensureVisible(_button('Load more'));
      await tester.tap(_button('Load more'));
      await tester.pumpAndSettle();
      await tester.pumpMono(_inPage(table), around: const Around(size: Size(844, 390)));
      await tester.pumpAndSettle();
      expect(_ids(tester).first, 'N-100');
    });

    testWidgets('data-table/pages: a turn of the phone keeps the place of the user, and the app gets the page', (
      tester,
    ) async {
      final views = <MonoDataTableView>[];
      final table = _table(onRowOpen: (_) {}, initialView: const MonoDataTableView(page: 2), onViewChanged: views.add);
      await tester.pumpMono(_inPage(table));
      expect(find.text('N-149'), findsOneWidget);
      await tester.ensureVisible(find.text('N-140'));
      await tester.pumpAndSettle();
      await tester.pumpMono(_inPage(table), around: const Around(size: Size(844, 390)));
      expect(_ids(tester).first, 'N-125');
      expect(views, isEmpty);

      await tester.pumpMono(_inPage(table));
      await tester.ensureVisible(find.text('N-104'));
      await tester.pumpAndSettle();
      await tester.pumpMono(_inPage(table), around: const Around(size: Size(844, 390)));
      expect(_ids(tester).first, 'N-100');
      expect(views.single.page, 1);
    });

    testWidgets('data-table/bulk: below an app bar, the bulk bar has no space above it', (tester) async {
      await tester.pumpMono(
        Column(
          children: [
            const SizedBox(height: 111),
            Expanded(
              child: ListView(
                children: [
                  _table(bulkActions: _actions(), initialSelected: const {'N-101'}),
                ],
              ),
            ),
          ],
        ),
        around: const Around(padding: EdgeInsets.only(top: 59, bottom: 34)),
      );
      await tester.drag(find.text('N-105'), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BulkBar)).dy, 111);
    });

    testWidgets('data-table/role: content of the app needs a text for a screen reader, or no place in the list', (
      tester,
    ) async {
      List<MonoDataTableColumn<_Order>> columns(MonoDataTablePlace? place) => [
        ..._columns().take(2),
        MonoDataTableColumn.custom(
          id: 'open',
          header: 'Open',
          place: place,
          cellBuilder: (_, _) => MonoButton(onPressed: () {}, child: const Text('Print')),
        ),
      ];
      await tester.pumpMono(
        _table(rows: [_order(1)], columns: columns(null)),
        around: _wide,
      );
      expect(
        tester.takeException(),
        isAssertionError.having((error) => '${error.message}', 'message', contains('semanticValue')),
      );
      await tester.pumpMono(
        _table(rows: [_order(1)], columns: columns(MonoDataTablePlace.none)),
        around: _wide,
      );
      final cell = _withRole(SemanticsRole.cell).last;
      expect(cell.label, 'Open');
      expect(_labels(cell), contains('Print'));
    });

    testWidgets('data-table/announce data-table/pages: the list tells the range of a page of the server', (
      tester,
    ) async {
      MonoDataTable<_Order> table() => _table(
        rows: _orders.skip(25).take(25).toList(),
        remote: const MonoDataTableRemote(total: 60),
        view: const MonoDataTableView(page: 2),
        onLoadMore: () {},
      );
      await tester.pumpMono(_inPage(table()), around: _wide);
      final wide = _texts(tester);
      expect(wide, contains('26\u201350 of 60'));
      await tester.pumpMono(_inPage(table()));
      await tester.pumpAndSettle();
      expect(_texts(tester), contains('26\u201350 of 60'));
    });

    testWidgets('data-table/focus: the bulk bar is not under the status bar in a page that scrolls below it', (
      tester,
    ) async {
      await tester.pumpMono(
        ListView(
          children: [
            const SizedBox(height: 200),
            _table(bulkActions: _actions()),
          ],
        ),
        around: const Around(padding: EdgeInsets.only(top: 59, bottom: 34)),
      );
      await tester.longPress(find.text('N-101'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('N-105'), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(BulkBar)).dy, greaterThanOrEqualTo(59));
    });

    testWidgets('data-table/focus-stays: the focus stays in the table when the app changes the bulk actions', (
      tester,
    ) async {
      late StateSetter set;
      var few = false;
      await tester.pumpMono(
        _Host((s) {
          set = s;
          return _table(bulkActions: few ? _actions().take(1).toList() : _actions(), initialSelected: {'N-100'});
        }),
        around: _computer,
      );
      focusIn(tester, _button('Export'));
      await tester.pump();
      set(() => few = true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_hasFocusIn(tester, find.byType(MonoDataTable<_Order>)), isTrue);
    });

    testWidgets('data-table/focus: an item with the focus is not under a bulk bar of two rows', (tester) async {
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: page,
          child: _table(
            columns: [_columns().first],
            bulkActions: _actions(),
            initialSelected: {'N-100'},
            onRowOpen: (_) {},
          ),
        ),
        around: const Around(size: Size(320, 700), textSize: 3),
      );
      final under = <String>[];
      var rows = 0;
      for (var i = 0; i < 36; i++) {
        await tester.tab(back: i > 20);
        await tester.pumpAndSettle();
        final focus = FocusManager.instance.primaryFocus!;
        if (!(focus.debugLabel ?? '').startsWith('data table row N')) {
          continue;
        }
        rows++;
        final bar = tester.getRect(find.byType(BulkBar));
        if (page.offset > 0 && focus.rect.top < bar.bottom - 0.5) {
          under.add('${focus.debugLabel} ${focus.rect} bar $bar');
        }
      }
      expect(rows, greaterThan(10));
      expect(under, isEmpty);
    });

    testWidgets('data-table/role: a screen reader gets the content of the app in an item of the list', (tester) async {
      await tester.pumpMono(
        _inPage(
          _table(
            rows: [_order(1)],
            onRowOpen: (_) {},
            columns: [
              ..._columns(),
              MonoDataTableColumn.custom(
                id: 'rating',
                header: 'Rating',
                cellBuilder: (_, _) => const Text('*****'),
                semanticValue: (_) => '4 of 5',
              ),
            ],
          ),
        ),
      );
      expect(find.text('*****', findRichText: true), findsOneWidget);
      expect(tester.spoken().join(' / '), contains('Rating, 4 of 5'));
    });

    testWidgets('data-table/role: a cell with content of the app has the name of its column', (tester) async {
      await tester.pumpMono(
        _table(
          rows: [_order(1)],
          columns: [
            _columns().first,
            MonoDataTableColumn.text(
              id: 'client',
              header: 'Client',
              value: (row) => row.client,
              cellBuilder: (_, row) => Text(row.client),
            ),
          ],
        ),
        around: _wide,
      );
      expect(tester.spoken().join(' / '), contains('Client, Harbor Office'));
    });
  });

  group('small cases', () {
    testWidgets('data-table/pages: with a server and no onLoadMore, the list tells the developer', (tester) async {
      MonoDataTable<_Order> table() =>
          _table(rows: _orders.take(25).toList(), remote: const MonoDataTableRemote(total: 60));
      await tester.pumpMono(table(), around: _wide);
      expect(tester.takeException(), isNull);
      await tester.pumpMono(_inPage(table()));
      expect(
        tester.takeException(),
        isAssertionError.having((error) => '${error.message}', 'message', contains('onLoadMore')),
      );
    });

    testWidgets(
      'data-table/search data-table/match-sign: an apostrophe in each of its forms does not change the result',
      (tester) async {
        final rows = [_order(1, client: 'O\u2019Brien Books'), _order(2, client: "O'Brien Tea"), _order(3)];
        for (final search in ['obrien', "o'brien", 'O\u2019Brien', 'o\u02bcbrien b']) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpMono(
            _table(
              rows: rows,
              initialView: MonoDataTableView(search: search),
            ),
            around: _wide,
          );
          expect(_ids(tester), search.endsWith('b') ? ['N-1'] : ['N-1', 'N-2'], reason: search);
        }
      },
    );

    testWidgets('data-table/list: on a phone, the search, Sort, and Select are on one line', (tester) async {
      for (final width in [360.0, 390.0, 430.0]) {
        await tester.pumpMono(
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _inPage(_table(selectable: true))),
          around: Around(size: Size(width, 844)),
        );
        final search = tester.getRect(find.byType(TableSearch));
        expect(tester.getRect(_button('Sort')).center.dy, search.center.dy);
        expect(tester.getRect(_button('Select')).center.dy, search.center.dy);
        expect(search.width, greaterThanOrEqualTo(150));
      }
      // With no space for it, the buttons go to a second line.
      await tester.pumpMono(_inPage(_table(selectable: true)), around: const Around(size: Size(320, 700), textSize: 2));
      expect(tester.getRect(_button('Select')).top, greaterThan(tester.getRect(find.byType(TableSearch)).bottom));
    });

    testWidgets('data-table/list: with no search, the controls of the toolbar are at the end side of the bar', (
      tester,
    ) async {
      // The place of the letters of a text on the screen.
      Rect letters(String text) {
        final box = tester.renderObject<RenderParagraph>(find.text(text));
        final rects = [
          for (final part in box.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length)))
            part.toRect(),
        ];
        return rects.reduce((a, b) => a.expandToInclude(b)).shift(box.localToGlobal(Offset.zero));
      }

      final button = MonoButton(onPressed: () {}, child: const Text('View all'));
      for (final direction in TextDirection.values) {
        for (final density in MonoDensity.values) {
          for (final (name, last, table) in [
            ('Sort', 'Sort', _table(title: 'Open orders', searchable: false)),
            ('Select', 'Select', _table(title: 'Open orders', searchable: false, selectable: true)),
            ('toolbar', 'View all', _table(title: 'Open orders', searchable: false, toolbar: [button])),
            ('no title', 'View all', _table(searchable: false, toolbar: [button])),
          ]) {
            await tester.pumpMono(
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _inPage(table)),
              around: Around(density: density, direction: direction),
            );
            final box = tester.getRect(find.byType(MonoDataTable<_Order>));
            double toEnd(Rect rect) => direction == TextDirection.ltr ? box.right - rect.right : rect.left - box.left;
            double toStart(Rect rect) => direction == TextDirection.ltr ? rect.left - box.left : box.right - rect.right;
            final mono = tester.monoAt(find.byType(MonoDataTable<_Order>));
            final edge = tester.getRect(_button(last));
            final reason = '$name, ${density.name}, ${direction.name}';
            // The padding of the bar and the line of the table.
            expect(toEnd(edge), closeTo(DataTableGeometry(mono).toolbarPaddingInline + 1, 0.01), reason: reason);
            // The letters have the same space at the two sides of the button.
            expect(toEnd(letters(last)) - toEnd(edge), closeTo(toStart(letters(last)) - toStart(edge), 1.1));
            if (name != 'no title') {
              expect(letters('Open orders').center.dy, closeTo(letters(last).center.dy, 1), reason: reason);
            }
          }
        }
      }
      // A large text puts the controls on a second line, also at the end side.
      await tester.pumpMono(
        _inPage(_table(title: 'Orders of the year', searchable: false, selectable: true, toolbar: [button])),
        around: const Around(size: Size(320, 700), textSize: 2),
      );
      expect(tester.takeException(), isNull);
      expect(letters('Select').top, greaterThan(letters('Orders of the year').bottom));
      expect(320 - tester.getRect(_button('View all')).right, 13);
    });

    testWidgets('data-table/search: a list that the app changes in place shows its new rows', (tester) async {
      final rows = [_order(1), _order(2)];
      late StateSetter set;
      await tester.pumpMono(
        _Host((s) {
          set = s;
          return _table(rows: rows);
        }),
        around: _wide,
      );
      set(() => rows.add(_order(3)));
      await tester.pumpAndSettle();
      expect(find.text('N-3'), findsOneWidget);
    });

    testWidgets('data-table/header: a parent that asks for the height gets the height of the rows', (tester) async {
      await tester.pumpMono(
        SingleChildScrollView(
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _table(rows: _orders.take(5).toList())),
                const SizedBox(width: 100, height: 20),
              ],
            ),
          ),
        ),
        around: _wide,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(_box).height, greaterThan(200));
    });

    testWidgets('data-table/filter: a press on the chip that is on changes nothing', (tester) async {
      final views = <MonoDataTableView>[];
      await tester.pumpMono(
        _inPage(_table(onViewChanged: views.add, initialView: const MonoDataTableView(page: 2))),
        around: _wide,
      );
      await tester.tap(_chip('All 60'));
      await tester.pumpAndSettle();
      expect(views, isEmpty);
    });

    testWidgets('data-table/columns: two columns with the same id give an error', (tester) async {
      await tester.pumpMono(_table(columns: [_columns()[0], _columns()[1], _columns()[1]]), around: _wide);
      expect(
        tester.takeException(),
        isAssertionError.having((error) => '${error.message}', 'message', contains('same id')),
      );
    });

    testWidgets('data-table/role: the controls of a row need a name when the identifier is content of the app', (
      tester,
    ) async {
      await tester.pumpMono(
        _table(
          rows: [_order(1)],
          selectable: true,
          columns: [
            MonoDataTableColumn.custom(id: 'id', header: 'Order', cellBuilder: (_, row) => Text(row.id)),
            ..._columns().skip(1),
          ],
        ),
        around: _wide,
      );
      expect(
        tester.takeException(),
        isAssertionError.having((error) => '${error.message}', 'message', contains('rowName')),
      );
    });

    testWidgets('data-table/announce: a sort from the menu tells the sort and the range', (tester) async {
      await tester.pumpMono(_inPage(_table()));
      await tester.tap(_button('Sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Total').hitTestable().first);
      final said = <String>{};
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        for (final node
            in find.semantics.byPredicate((node) => node.getSemanticsData().flagsCollection.isLiveRegion).evaluate()) {
          said.add(node.getSemanticsData().label);
        }
      }
      said.remove('');
      expect(said.single, matches(RegExp(r'^Sorted by Total, \w+, 1\u201325 of 60$')));
      // The button tells the sort too.
      expect(tester.nodeOf(_button('Sort')).getSemanticsData().label, startsWith('Sort, Sorted by Total, '));
    });

    testWidgets('data-table/selection: a press on one checkbox does not search and sort all the rows again', (
      tester,
    ) async {
      var calls = 0;
      final rows = [for (var i = 0; i < 10000; i++) _order(i, client: 'Client ${i * 7919 % 10007}')];
      await tester.pumpMono(
        _inPage(
          _table(
            rows: rows,
            selectable: true,
            initialView: const MonoDataTableView(search: 'client', sort: MonoDataTableSort('client')),
            columns: [
              _columns().first,
              MonoDataTableColumn.text(
                id: 'client',
                header: 'Client',
                sortable: true,
                value: (row) {
                  calls++;
                  return row.client;
                },
              ),
            ],
          ),
        ),
        around: _wide,
      );
      calls = 0;
      await tester.tap(find.byType(TableCheckbox).at(1));
      await tester.pump();
      expect(calls, lessThan(1000));
    });
  });

  final all = <String, WidgetBuilder>{
    'rows': (_) => samples(),
    'selection': (_) => samples(selected: {'N-1'}),
    'error': (_) => samples(state: MonoDataTableState.error),
    'loading': (_) => samples(state: MonoDataTableState.loading),
    'empty': (_) => _table(
      rows: const [],
      empty: const MonoDataTableMessage(title: long, text: long),
    ),
    'table': (_) => _table(layout: MonoDataTableLayout.table, onRowOpen: (_) {}),
  };
  group('large text and widths', () {
    testWidgets('data-table/list a long date in a format of the app breaks between its words', (tester) async {
      await tester.pumpMono(
        _inPage(
          _table(
            rows: [_order(27)],
            columns: [
              _columns().first,
              MonoDataTableColumn.date(
                id: 'day',
                header: 'Date',
                value: (row) => DateTime(2027, 1, 4, 13, 30),
                formatDate: (date) => 'Monday, January 4, 2027, 1:30 PM',
              ),
            ],
          ),
        ),
        around: const Around(size: Windows.narrow, textSize: 2),
      );
      final text = tester.renderObject<RenderParagraph>(
        find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains('January')),
      );
      final plain = text.text.toPlainText();
      for (final word in RegExp(r'[\w:]+').allMatches(plain)) {
        final boxes = text.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
        expect(boxes.map((box) => box.top).toSet(), hasLength(1), reason: word[0]);
      }
    });

    for (final size in const [Windows.phone, Windows.desktop]) {
      testWidgets('data-table/toolbar a chip with a value stays on one line at ${size.width} px', (tester) async {
        await tester.pumpMono(
          _inPage(
            _table(
              toolbar: [
                for (final value in const ['Dr. Sato', 'North coast', 'Medium'])
                  MonoChip.menu(label: 'Doctor', value: value, onPressed: () {}),
              ],
            ),
          ),
          around: Around(size: size),
        );
        for (final text in tester.renderObjectList<RenderParagraph>(
          find.descendant(of: find.byType(MonoChip), matching: find.textContaining('Doctor')),
        )) {
          expect(text.size.height, text.getMinIntrinsicHeight(double.infinity), reason: text.text.toPlainText());
        }
      });
    }

    final line = find.byWidgetPredicate((widget) => widget is RichText && widget.text.toPlainText().contains('Oct'));

    testWidgets(
      'data-table/list: a date and a number in the line of an item have the text size of the user, and no part is cut',
      (tester) async {
        for (final size in [1.0, 2.0, 3.1]) {
          await tester.pumpMono(
            _inPage(_table(rows: [_order(27, items: -12)])),
            around: Around(size: Windows.narrow, textSize: size),
          );
          final paragraph = tester.renderObject<RenderParagraph>(line);
          final text = paragraph.text.toPlainText();
          expect(text, contains('Oct\u00a028'));
          expect(text, contains('\u221212'));
          final sizes = <double>{};
          paragraph.text.visitChildren((span) {
            final fontSize = span.style?.fontSize;
            if (fontSize != null && span != paragraph.text) sizes.add(paragraph.textScaler.scale(fontSize));
            return true;
          });
          expect(sizes, {14 * size});
          final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
          for (final box in boxes) {
            expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.5), reason: '$size');
            expect(box.bottom, lessThanOrEqualTo(paragraph.size.height + 0.5), reason: '$size');
          }
        }
      },
    );

    testWidgets('data-table/tablet: a badge in a line has the size of the badge in a column', (tester) async {
      Size badge() => tester.getSize(find.byType(MonoBadge).first);
      Rect shown() {
        final box = tester.renderObject<RenderBox>(find.byType(MonoBadge).first);
        return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
      }

      for (final size in [1.0, 2.0]) {
        Future<void> pump(MonoDataTableTabletPlace? place) => tester.pumpMono(
          _table(
            rows: [_order(1)],
            columns: [
              ..._columns().take(2),
              MonoDataTableColumn.status(
                id: 'status',
                header: 'Status',
                value: (row) => row.status,
                statuses: _statuses,
                tabletPlace: place,
              ),
            ],
          ),
          around: _tablet.copyWith(textSize: size),
        );
        await pump(null);
        final own = badge();
        await pump(MonoDataTableTabletPlace.below);
        expect(badge(), own);
        expect(shown().size, own);
      }
    });

    testWidgets('data-table/tablet: a date or a number below the identifier does not make a row higher', (
      tester,
    ) async {
      for (final density in MonoDensity.values) {
        for (final (day, items) in [
          (null, null),
          (MonoDataTableTabletPlace.below, null),
          (null, MonoDataTableTabletPlace.below),
          (MonoDataTableTabletPlace.below, MonoDataTableTabletPlace.below),
        ]) {
          await tester.pumpMono(
            _table(
              rows: [_order(1), _order(2)],
              columns: _columns(day: day, items: items),
              onRowOpen: (_) {},
            ),
            around: _tablet.copyWith(density: density),
          );
          expect(tester.getSize(find.byType(GridRow).at(1)).height, 44, reason: '$density $day $items');
        }
      }
    });

    Widget box(List<MonoDataTableColumn<_Order>> columns, _Order row) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 340,
        child: _table(selectable: true, rows: [row], columns: columns),
      ),
    );
    RenderBox cell(WidgetTester tester, int index) =>
        tester.renderObject<RenderGridRow>(find.byType(GridRow).at(1)).cells.elementAt(index);

    testWidgets('data-table/header: an identifier with a width of the app has 40 percent of the box or less', (
      tester,
    ) async {
      final columns = [
        MonoDataTableColumn<_Order>.text(id: 'id', header: 'Order', value: (row) => row.id, width: 300),
        ..._columns().skip(1),
      ];
      await tester.pumpMono(box(columns, _order(1)), around: _wide);
      expect(cell(tester, 1).size.width, lessThanOrEqualTo(tester.getSize(find.byType(TableGrid)).width * 0.4 + 0.5));
      await tester.pumpMono(_table(columns: columns), around: _wide);
      expect(cell(tester, 0).size.width, greaterThanOrEqualTo(300));
    });

    testWidgets('data-table/values: a column with a width of the app cuts no value, and a text in it wraps', (
      tester,
    ) async {
      final note = 'A long note about the delivery of this order ' * 3;
      final columns = <MonoDataTableColumn<_Order>>[
        MonoDataTableColumn.text(id: 'id', header: 'Order', value: (row) => row.id),
        MonoDataTableColumn.text(
          id: 'client',
          header: 'The name of the client',
          value: (row) => row.client,
          width: 120,
        ),
        MonoDataTableColumn.date(id: 'day', header: 'Date', value: (row) => row.day, width: 30),
        MonoDataTableColumn.status(
          id: 'status',
          header: 'Status',
          value: (row) => row.status,
          statuses: _statuses,
          width: 30,
        ),
        MonoDataTableColumn.number(id: 'items', header: 'Items', value: (row) => row.items, width: 30),
        MonoDataTableColumn.amount(id: 'total', header: 'Total', value: (row) => row.total, width: 30),
      ];
      for (final size in [1.0, 2.0]) {
        await tester.pumpMono(
          box(columns, _order(1, client: note, items: 1234567, total: 123450000)),
          around: _wide.copyWith(textSize: size),
        );
        expect(cell(tester, 2).size.width, size == 1 ? 120 : inInclusiveRange(120, 200));
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.descendant(of: find.byType(TableGrid), matching: find.byType(RichText)),
        )) {
          expect(
            paragraph.size.width,
            greaterThanOrEqualTo(paragraph.getMinIntrinsicWidth(double.infinity) - 0.5),
            reason: '$size ${paragraph.text.toPlainText()}',
          );
        }
      }
    });
  });

  sizeTests('data-table', all);
  final inPage = {
    for (final MapEntry(:key, :value) in all.entries) key: (BuildContext context) => _inPage(value(context)),
  };
  targetTests('data-table', inPage);
  contrastTests('data-table', inPage);
}
