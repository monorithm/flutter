import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'App shell',
  group: GalleryGroup.navigation,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'From 1024 px: the sidebar',
        children: [_Frame(width: 1100, child: _Shell('A window of 1100 px'))],
      ),
      GallerySection(
        title: 'From 768 to 1023 px: the rail',
        children: [_Frame(width: 800, child: _Shell('A window of 800 px'))],
      ),
      GallerySection(
        title: 'Below 768 px: the tab bar, and a detail screen',
        children: [
          _Frame.phone(child: _Shell('A window of a phone')),
          _Frame.phone(child: _Shell('A detail screen of a phone', detail: true)),
        ],
      ),
    ],
  ),
);

const _groups = [
  MonoDestinationGroup(
    label: 'Sell',
    destinations: [
      MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
      MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.receipt), count: 12),
      MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.tag)),
      MonoDestination(label: 'Payouts', icon: MonoIcon(MonoIcons.wallet), inTabBar: false),
    ],
  ),
  MonoDestinationGroup(
    label: 'Page',
    destinations: [
      MonoDestination(label: 'Messages', icon: MonoIcon(MonoIcons.message), hasDot: true),
      MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
      MonoDestination(label: 'Settings', icon: MonoIcon(MonoIcons.settings), inTabBar: false),
    ],
  ),
];
final _names = [
  for (final group in _groups)
    for (final destination in group.destinations) destination.label,
];

/// A part of the page with its own window, because the width of the window selects the layout.
class _Frame extends StatelessWidget {
  const _Frame({required double this.width, required this.child});

  /// A window of 360 px. In a page with less space, it has the width of the page, thus the two sides show.
  const _Frame.phone({required this.child}) : width = null;

  final double? width;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _frame(context, Size(width ?? math.min(360, constraints.maxWidth - 2), 560)),
  );

  Widget _frame(BuildContext context, Size size) {
    final mono = context.mono;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      primary: false,
      child: Container(
        width: size.width + 2,
        height: size.height + 2,
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(1),
        decoration: BoxDecoration(color: mono.color.bg, borderRadius: BorderRadius.circular(mono.radius.md)),
        // The line is above the content, thus the corners show.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(mono.radius.md),
          border: Border.all(color: mono.color.line),
        ),
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(size: size, padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero, viewInsets: EdgeInsets.zero),
          child: child,
        ),
      ),
    );
  }
}

class _Shell extends StatefulWidget {
  const _Shell(this.window, {this.detail = false});

  final String window;
  final bool detail;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final search = MonoIconButton(label: 'Search', icon: const MonoIcon(MonoIcons.search), onPressed: () {});
    final header = MonoAppBar.header(
      start: const MonoAppShellToggle(),
      end: [
        search,
        MonoAvatarButton(name: 'Alex Kim', onPressed: () {}),
      ],
      child: MonoBreadcrumb(
        items: [
          MonoBreadcrumbItem(label: 'Sales', onPressed: () {}),
          MonoBreadcrumbItem(label: _names[_index]),
        ],
      ),
    );
    void select(int index) => setState(() => _index = index);
    if (widget.detail) {
      return MonoAppShell.router(
        label: 'Sample',
        contentLabel: widget.window,
        groups: _groups,
        currentIndex: _index,
        onSelected: select,
        detail: true,
        header: header,
        // The page has its own bar, thus the bar moves with it.
        child: Builder(
          builder: (context) => _content(
            context,
            _index,
            appBar: MonoAppBar.detail(
              title: 'Order 1024',
              backTo: 'Orders',
              onBack: () {},
              end: [MonoIconButton(label: 'More actions', icon: const MonoIcon(MonoIcons.more), onPressed: () {})],
            ),
          ),
        ),
      );
    }
    return MonoAppShell(
      label: 'Sample',
      contentLabel: widget.window,
      groups: _groups,
      currentIndex: _index,
      onSelected: select,
      header: header,
      phoneHeaderBuilder: (context, index) => MonoAppBar.primary(title: _names[index], end: [search]),
      builder: _content,
    );
  }

  Widget _content(BuildContext context, int index, {Widget? appBar}) => MonoPageBody(
    appBar: appBar,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x4,
      children: [
        MonoPageHead(
          title: _names[index],
          text: 'One line of text about this page.',
          actions: [MonoButton(variant: MonoButtonVariant.outline, onPressed: () {}, child: const Text('Export'))],
        ),
        MonoKeyValueList(
          items: [
            for (var row = 0; row < 24; row++)
              widget.detail
                  ? MonoKeyValueItem('Item ${row + 1}', '${row % 4 + 2} pieces')
                  : MonoKeyValueItem('Order ${1048 - row}', '${row % 4 + 2} items'),
          ],
        ),
      ],
    ),
  );
}
