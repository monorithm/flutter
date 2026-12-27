import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Data table', group: GalleryGroup.display, builder: (context) => const _Samples());

typedef _Invoice = ({String id, String client, DateTime day, String status, int items, MonoDataTableAmount? total});

const _clients = [
  'Harbor Office',
  'Caf\u00e9 Central',
  'Green Field School',
  'River Clinic',
  'North Library',
  'Garden Studio',
  'City Museum',
  'Lake Hotel',
];
const _statuses = ['paid', 'sent', 'open', 'late', 'draft'];

/// The time of the samples, thus the pictures of the page are always the same.
final _now = DateTime(2026, 11, 2);

final List<_Invoice> _invoices = [
  for (var i = 0; i < 128; i++)
    (
      id: 'INV-${1128 - i}',
      client: _clients[(i * 5) % _clients.length],
      day: DateTime(2026, 10 - i ~/ 28, 28 - i % 28),
      status: _statuses[(i * 7) % 5],
      items: (i * 3) % 9 + 1,
      total: i % 17 == 4 ? null : MonoDataTableAmount((i * 7919) % 90000 + 1250, 'EUR'),
    ),
];

/// Two years, a credit, and names with other letters: search for "lodz" or "sorby".
final List<_Invoice> _credits = [
  for (final (index, (client, day, minor)) in [
    ('Caf\u00e9 Central', DateTime(2026, 10, 28), 124000),
    ('\u0141\u00f3d\u017a Textile School', DateTime(2026, 10, 5), -8950),
    ('S\u00f8rby Studio', DateTime(2026, 1, 2), 32000),
    ('North Library', DateTime(2025, 12, 30), 45750),
    ('Garden Studio', DateTime(2025, 10, 28), -2100),
  ].indexed)
    (
      id: 'INV-${1128 - index}',
      client: client,
      day: day,
      status: _statuses[index],
      items: index + 1,
      total: MonoDataTableAmount(minor, 'EUR'),
    ),
];

/// [forTablet]: the date goes below the invoice, and the number of items has no place.
List<MonoDataTableColumn<_Invoice>> _columns({bool forTablet = false, bool optional = true}) => [
  MonoDataTableColumn.text(id: 'id', header: 'Invoice', value: (row) => row.id),
  MonoDataTableColumn.text(id: 'client', header: 'Client', value: (row) => row.client),
  MonoDataTableColumn.date(
    id: 'day',
    header: 'Date',
    value: (row) => row.day,
    sortable: true,
    optional: optional,
    tabletPlace: forTablet ? MonoDataTableTabletPlace.below : null,
  ),
  MonoDataTableColumn.status(
    id: 'status',
    header: 'Status',
    value: (row) => row.status,
    statuses: const [
      MonoDataTableStatus(value: 'paid', label: 'Paid', tone: MonoTone.success),
      MonoDataTableStatus(value: 'sent', label: 'Sent', tone: MonoTone.highlight),
      MonoDataTableStatus(value: 'open', label: 'Open', tone: MonoTone.info),
      MonoDataTableStatus(value: 'late', label: 'Payment is late', filterLabel: 'Late', tone: MonoTone.warning),
      MonoDataTableStatus.outline(value: 'draft', label: 'Draft', hasFilter: false),
    ],
  ),
  MonoDataTableColumn.number(
    id: 'items',
    header: 'Items',
    value: (row) => row.items,
    optional: optional,
    tabletPlace: forTablet ? MonoDataTableTabletPlace.none : null,
  ),
  MonoDataTableColumn.amount(id: 'total', header: 'Total', value: (row) => row.total, sortable: true),
];

class _Samples extends StatelessWidget {
  const _Samples();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Table(
        label: 'Invoices',
        hasActions: true,
        toolbar: [
          MonoButton(startIcon: const MonoIcon(MonoIcons.export), onPressed: () {}, child: const Text('Export')),
        ],
      ),
      SizedBox(height: context.mono.space.x8),
      const GallerySection(title: 'The app keeps the selection', children: [_Selection()]),
      GallerySection(
        title: 'The tablet layout',
        children: [
          _Table(
            label: 'Invoices, tablet layout',
            layout: MonoDataTableLayout.tablet,
            rows: _credits,
            search: 'o',
            hasActions: true,
          ),
        ],
      ),
      const GallerySection(
        title: 'The list layout',
        children: [_Table(label: 'Invoices, list layout', layout: MonoDataTableLayout.list, hasActions: true)],
      ),
      GallerySection(
        title: 'With a title and one page',
        children: [
          MonoDataTable(
            label: 'Recent invoices',
            title: 'Recent invoices',
            rows: _invoices.take(4).toList(),
            rowId: (row) => row.id,
            columns: _columns(optional: false),
            searchable: false,
            clock: () => _now,
            empty: _empty,
            onRowOpen: (_) {},
          ),
        ],
      ),
      const GallerySection(
        title: 'Loading',
        children: [_Table(label: 'Invoices, loading', rows: [], state: MonoDataTableState.loading)],
      ),
      const GallerySection(
        title: 'Empty',
        children: [_Table(label: 'Invoices, empty', rows: [])],
      ),
      const GallerySection(
        title: 'No result',
        children: [_Table(label: 'Invoices, no result', search: 'zebra')],
      ),
      const GallerySection(title: 'Error', children: [_Failing()]),
    ],
  );
}

final _empty = MonoDataTableMessage(
  icon: const MonoIcon(MonoIcons.box),
  title: 'Your invoices show here',
  text: 'Make the first invoice for a client.',
  action: MonoEmptyStateAction(label: 'Make an invoice', onPressed: () {}),
);

class _Table extends StatelessWidget {
  const _Table({
    required this.label,
    this.rows,
    this.state = MonoDataTableState.ready,
    this.layout,
    this.search = '',
    this.hasActions = false,
    this.toolbar = const [],
    this.onRetry,
  });

  final String label;
  final List<_Invoice>? rows;
  final MonoDataTableState state;
  final MonoDataTableLayout? layout;
  final String search;
  final bool hasActions;
  final List<Widget> toolbar;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => MonoDataTable<_Invoice>(
    label: label,
    rows: rows ?? _invoices,
    rowId: (row) => row.id,
    columns: _columns(forTablet: layout == MonoDataTableLayout.tablet),
    state: state,
    empty: _empty,
    onRetry: onRetry,
    clock: () => _now,
    searchLabel: 'Search invoices',
    searchPlaceholder: 'Client or number',
    initialView: MonoDataTableView(search: search, sort: const MonoDataTableSort('day')),
    layout: layout,
    toolbar: toolbar,
    onRowOpen: (_) {},
    // The bar shows the actions that fit. The others are in its menu, for example on a phone.
    bulkActions: [
      if (hasActions) ...[
        MonoDataTableBulkAction(label: 'Export selected', icon: const MonoIcon(MonoIcons.export), onSelected: (_) {}),
        MonoDataTableBulkAction(label: 'Change the status', onSelected: (_) {}),
        MonoDataTableBulkAction(label: 'Delete', destructive: true, onSelected: (_) {}),
      ],
    ],
    rowActions: !hasActions
        ? null
        : (row) => MonoDataTableRowActions(
            items: [
              MonoMenuItem(label: 'Duplicate', onSelected: () {}),
              MonoMenuItem(label: 'Share link', onSelected: () {}),
            ],
            destructive: MonoMenuItem(label: 'Delete ${row.id}', onSelected: () {}),
          ),
  );
}

/// The app keeps the ids of the selected rows. With no actions, `selectable` turns the selection on.
class _Selection extends StatefulWidget {
  const _Selection();

  @override
  State<_Selection> createState() => _SelectionState();
}

class _SelectionState extends State<_Selection> {
  Set<String> _selected = {'INV-1127'};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: context.mono.space.x3,
    children: [
      MonoDataTable(
        label: 'Invoices to send',
        rows: _invoices.take(5).toList(),
        rowId: (row) => row.id,
        columns: _columns(),
        empty: _empty,
        clock: () => _now,
        searchable: false,
        filterable: false,
        selectable: true,
        selected: _selected,
        onSelectedChanged: (selected) => setState(() => _selected = selected),
        initialView: const MonoDataTableView(sort: MonoDataTableSort('day')),
        onRowOpen: (_) {},
      ),
      MonoText(
        'The app has these invoices: ${_selected.isEmpty ? 'none' : _selected.join(', ')}',
        size: MonoTextSize.small,
        color: MonoTextColor.secondary,
      ),
    ],
  );
}

class _Failing extends StatefulWidget {
  const _Failing();

  @override
  State<_Failing> createState() => _FailingState();
}

class _FailingState extends State<_Failing> {
  MonoDataTableState _state = MonoDataTableState.error;
  Timer? _load;

  @override
  void dispose() {
    _load?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Table(
    label: 'Invoices, error',
    state: _state,
    onRetry: () {
      setState(() => _state = MonoDataTableState.loading);
      _load = Timer(const Duration(milliseconds: 1200), () => setState(() => _state = MonoDataTableState.ready));
    },
  );
}
