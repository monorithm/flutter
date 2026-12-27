import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

/// The page of the command menu.
final page = GalleryPage(title: 'Command menu', group: GalleryGroup.overlays, builder: (context) => const _Page());

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  String _last = 'No command yet';

  MonoCommand _command(
    String label, {
    required MonoIconData icon,
    String? detail,
    String? shortcut,
    List<String> keywords = const [],
    VoidCallback? onSelected,
  }) => MonoCommand(
    id: label,
    label: label,
    icon: MonoIcon(icon),
    detail: detail,
    shortcut: shortcut,
    keywords: keywords,
    onSelected: onSelected ?? () => setState(() => _last = label),
  );

  List<MonoCommandGroup> get _groups => [
    MonoCommandGroup(
      label: 'Pages',
      commands: [
        _command('Orders', icon: MonoIcons.receipt, detail: '3 new', keywords: ['Sales']),
        _command('Products', icon: MonoIcons.box, keywords: ['Stock', 'Items']),
        _command('Customers', icon: MonoIcons.user, keywords: ['People']),
        _command('Payment methods', icon: MonoIcons.cash, detail: 'Settings'),
      ],
    ),
    MonoCommandGroup(
      label: 'Actions',
      commands: [
        _command('Create a product', icon: MonoIcons.plus, shortcut: 'C'),
        _command('Export the orders', icon: MonoIcons.export, detail: 'Options', shortcut: 'E'),
        _command('Delete the drafts', icon: MonoIcons.delete, onSelected: () => unawaited(_delete())),
      ],
    ),
  ];

  /// The user cannot undo this action, thus a dialog confirms it.
  Future<void> _delete() async {
    final isConfirmed = await showMonoDialog(
      context: context,
      variant: MonoDialogVariant.destructive,
      title: 'Delete the drafts?',
      description: 'You cannot undo this action.',
      confirmLabel: 'Delete drafts',
      cancelLabel: 'Keep drafts',
    );
    if (isConfirmed && mounted) setState(() => _last = 'Delete the drafts');
  }

  /// A sample server. Its answer needs 600 ms.
  Future<List<MonoCommandGroup>> _search(String query, Future<void> cancelled) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return [
      MonoCommandGroup(
        label: 'Orders',
        commands: [
          for (var i = 1; i <= 3; i++)
            _command('Order $query-$i', icon: MonoIcons.receipt, detail: i.isEven ? 'Sam Rivera' : 'Alex Kim'),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'The menu with a button, Control K or Command K, and the key "/"',
        children: [
          MonoCommandMenu(
            groups: _groups,
            builder: (context, controller) => MonoButton(
              variant: MonoButtonVariant.secondary,
              onPressed: controller.open,
              child: const Text('Search or do an action'),
            ),
          ),
          Text('Last command: $_last'),
        ],
      ),
      GallerySection(
        title: 'The commands of a server',
        children: [
          MonoCommandMenu(
            groups: _groups,
            onSearch: _search,
            keys: MonoCommandKeys.none,
            label: 'Order search',
            placeholder: 'Search the orders',
            builder: (context, controller) => MonoButton(
              variant: MonoButtonVariant.secondary,
              onPressed: controller.open,
              child: const Text('Search the orders'),
            ),
          ),
        ],
      ),
    ],
  );
}
