import 'dart:math' as math;
import 'dart:ui' show SemanticsInputType;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_after.dart';
import '../../base/field_frame.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../chip/chip.dart';
import '../icon_button/icon_button.dart';
import '../menu/menu.dart';
import '../menu/menu_list.dart';
import 'data_table_column.dart';
import 'data_table_view.dart';
import 'table_bar.dart';

/// The search field. It has the look of a text field, but only a screen reader reads its label: the icon and the place show
/// its use.
class TableSearch extends StatefulWidget {
  /// Makes the field.
  const TableSearch({
    super.key,
    required this.label,
    required this.placeholder,
    required this.value,
    required this.onChanged,
  });

  /// The name.
  final String label;

  /// The example in an empty field.
  final String? placeholder;

  /// The text of the view.
  final String value;

  /// Gets each new text.
  final ValueChanged<String> onChanged;

  @override
  State<TableSearch> createState() => _TableSearchState();
}

class _TableSearchState extends State<TableSearch> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  final FocusNode _node = FocusNode(debugLabel: 'data table search');
  bool _hovered = false;

  @override
  void didUpdateWidget(TableSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _controller.text) return;
    _controller.value = TextEditingValue(
      text: widget.value,
      selection: TextSelection.collapsed(offset: widget.value.length),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      label: widget.label,
      inputType: SemanticsInputType.search,
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: TextEntry(
          controller: _controller,
          focusNode: _node,
          placeholder: widget.placeholder,
          keyboardType: TextInputType.webSearch,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: widget.onChanged,
          onTapOutside: (_) => _node.unfocus(),
          frame: (context, entry) => ListenableBuilder(
            listenable: _node,
            builder: (context, child) => FieldBox(
              focused: _node.hasFocus,
              hovered: _hovered,
              start: ExcludeSemantics(child: MonoIcon(MonoIcons.search, color: this.context.mono.color.fgMuted)),
              child: child!,
            ),
            child: entry,
          ),
        ),
      ),
    ),
  );
}

/// The chips of the statuses. One status applies at a time, and the first chip shows all the rows.
class StatusFilter extends StatelessWidget {
  /// Makes the chips.
  const StatusFilter({
    super.key,
    required this.label,
    required this.statuses,
    required this.value,
    required this.all,
    required this.counts,
    required this.onChanged,
  });

  /// The name of the group: the header of the status column.
  final String label;

  /// The statuses with a chip.
  final List<MonoDataTableStatus> statuses;

  /// The status that applies.
  final String? value;

  /// The count of all the rows, or null when the table does not know it.
  final int? all;

  /// The count of the rows of each status, or null when the table does not know them.
  final Map<String, int>? counts;

  /// Gets the new status.
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(String text, int? count, {required bool isOn, required String? next}) => MonoChip(
      key: ValueKey((next,)),
      label: text,
      count: count,
      pressed: isOn,
      onChanged: (_) {
        final status = isOn ? null : next;
        if (status != value) onChanged(status);
      },
    );
    return MonoChipGroup(
      label: label,
      children: [
        chip(MonoLocalizations.of(context).dataTableAll, all, isOn: value == null, next: null),
        for (final status in statuses)
          chip(
            status.filterLabel ?? status.label,
            counts == null ? null : counts![status.value] ?? 0,
            isOn: value == status.value,
            next: status.value,
          ),
      ],
    );
  }
}

/// The Sort menu: each column that can sort, in the two directions.
class SortMenu<T> extends StatelessWidget {
  /// Makes the menu.
  const SortMenu({super.key, required this.columns, required this.sort, required this.onChanged});

  /// The columns that can sort.
  final List<MonoDataTableColumn<T>> columns;

  /// The sort.
  final MonoDataTableSort? sort;

  /// Gets the new sort.
  final ValueChanged<MonoDataTableSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    return MonoMenu(
      label: words.dataTableSort,
      groups: [
        MonoMenuChoiceGroup<MonoDataTableSort>(
          value: sort,
          onChanged: onChanged,
          items: [
            for (final column in columns)
              for (final direction in MonoDataTableDirection.values.reversed)
                MonoMenuChoice(
                  value: MonoDataTableSort(column.id, direction),
                  label: words.dataTableSortOption(column.header, sortWord(words, direction)),
                ),
          ],
        ),
      ],
      builder: (context, controller) => MonoButton(
        onPressed: controller.toggle,
        semanticLabel: joinSpoken(context, [
          words.dataTableSort,
          if (columns.where((column) => column.id == sort?.column).firstOrNull case final column?)
            words.dataTableSortedBy(column.header, sortWord(words, sort!.direction)),
        ]),
        child: Text(words.dataTableSort),
      ),
    );
  }
}

/// The Columns menu: the user hides and shows the optional columns.
class ColumnsMenu<T> extends StatelessWidget {
  /// Makes the menu.
  const ColumnsMenu({super.key, required this.columns, required this.hidden, required this.onChanged});

  /// The columns that the user can hide.
  final List<MonoDataTableColumn<T>> columns;

  /// The ids of the hidden columns.
  final Set<String> hidden;

  /// Gets the new ids of the hidden columns.
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final words = MonoLocalizations.of(context);
    return MenuSource(
      source: 'data-table',
      child: MonoMenu(
        label: words.dataTableColumns,
        groups: [
          MonoMenuOptionGroup<String>(
            items: [for (final column in columns) MonoMenuChoice(value: column.id, label: column.header)],
            values: {
              for (final column in columns)
                if (!hidden.contains(column.id)) column.id,
            },
            onChanged: (id, isOn) => onChanged(isOn ? hidden.difference({id}) : {...hidden, id}),
          ),
        ],
        builder: (context, controller) => MonoButton(
          startIcon: const MonoIcon(MonoIcons.settings),
          onPressed: controller.toggle,
          child: Text(words.dataTableColumns),
        ),
      ),
    );
  }
}

/// The word of a direction.
String sortWord(MonoLocalizations words, MonoDataTableDirection direction) => switch (direction) {
  MonoDataTableDirection.ascending => words.dataTableAscending,
  MonoDataTableDirection.descending => words.dataTableDescending,
};

/// The bulk bar: the number of the selected rows, the actions, and Clear selection.
class BulkBar extends StatefulWidget {
  /// Makes the bar.
  const BulkBar({
    super.key,
    required this.selected,
    required this.actions,
    required this.onClear,
    required this.isList,
    required this.home,
  });

  /// The ids of the selected rows.
  final Set<String> selected;

  /// The actions.
  final List<MonoDataTableBulkAction> actions;

  /// Ends the selection.
  final VoidCallback onClear;

  /// True for the list layout.
  final bool isList;

  /// The rows. They get the focus of an action that goes away.
  final FocusNode home;

  @override
  State<BulkBar> createState() => _BulkBarState();
}

class _BulkBarState extends State<BulkBar> {
  final FocusNode _menu = FocusNode(debugLabel: 'data table more actions');
  List<FocusNode> _nodes = const [];
  int _fit = 0;

  @override
  void initState() {
    super.initState();
    _setNodes();
    _fit = widget.actions.length;
  }

  @override
  void didUpdateWidget(BulkBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final actions = widget.actions;
    // With the same number, the labels can have a new language.
    if (oldWidget.actions.length != actions.length) {
      _setNodes([for (final action in oldWidget.actions) action.label]);
      // The bar tells the number that fits after its layout, but only when this number is new.
      _fit = math.min(_fit, actions.length);
    }
  }

  /// An action that stays keeps its node, thus it also keeps the focus.
  void _setNodes([List<String> before = const []]) {
    final old = [for (final (index, label) in before.indexed) (label: label, node: _nodes[index])];
    _nodes = [
      for (final action in widget.actions)
        switch (old.indexWhere((entry) => entry.label == action.label)) {
          -1 => FocusNode(debugLabel: 'data table action ${action.label}'),
          final index => old.removeAt(index).node,
        },
    ];
    // The focus goes to the rows at the end of the frame, and then the node can end.
    if (old.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final (label: _, :node) in old) {
        node.dispose();
      }
    });
  }

  @override
  void dispose() {
    _menu.dispose();
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// An action with the focus goes into the menu: the menu gets the focus.
  void _onFit(int fit) {
    if (!mounted || fit == _fit) return;
    final leaves = _nodes.skip(fit).any((node) => node.hasFocus);
    setState(() => _fit = fit);
    // The menu takes the focus only after this frame has it.
    if (leaves) WidgetsBinding.instance.addPostFrameCallback((_) => _menu.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final BulkBar(:selected, :actions, :onClear, :isList) = widget;
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final rest = actions.skip(_fit).toList();
    final removes = rest.where((action) => action.destructive).lastOrNull;
    MonoMenuItem item(MonoDataTableBulkAction action) =>
        MonoMenuItem(label: action.label, icon: action.icon, onSelected: () => action.onSelected(selected));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: words.dataTableBulkActions,
      child: FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(mono.color.accentSoft, mono.color.surface),
            border: Border(
              bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.line),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: geometry.toolbarMinHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: geometry.toolbarPaddingInline,
                vertical: geometry.toolbarPaddingBlock,
              ).copyWith(bottom: geometry.toolbarPaddingBlock + geometry.line),
              child: Center(
                heightFactor: 1,
                child: ActionFit(
                  gap: geometry.toolbarGap,
                  onFit: _onFit,
                  text: DirectedText(
                    words.dataTableSelectedCount(MonoFormats.of(context).number(selected.length), selected.length),
                    style: textStyleOf(
                      context,
                      MonoTextSize.body,
                      color: mono.color.fgStrong,
                      weight: mono.fontWeight.strong,
                      tabular: true,
                    ),
                  ),
                  actions: [
                    for (final (index, action) in actions.indexed)
                      FocusAfter(
                        key: ObjectKey(_nodes[index]),
                        home: widget.home,
                        accepts: (_) => false,
                        child: ExcludeFocus(
                          excluding: index >= _fit,
                          child: MonoButton(
                            focusNode: _nodes[index],
                            variant: action.destructive ? MonoButtonVariant.destructive : MonoButtonVariant.secondary,
                            startIcon: action.icon,
                            onPressed: () => action.onSelected(selected),
                            child: Text(action.label),
                          ),
                        ),
                      ),
                  ],
                  menu: ExcludeFocus(
                    excluding: rest.isEmpty,
                    child: MonoMenu(
                      label: words.dataTableMoreActions,
                      items: [
                        for (final action in rest)
                          if (action != removes) item(action),
                      ],
                      destructive: removes == null ? null : item(removes),
                      builder: (context, controller) => MonoIconButton(
                        label: words.dataTableMoreActions,
                        icon: const MonoIcon(MonoIcons.more),
                        variant: MonoIconButtonVariant.secondary,
                        focusNode: _menu,
                        onPressed: controller.toggle,
                      ),
                    ),
                  ),
                  end: isList
                      ? MonoIconButton(
                          label: words.dataTableClearSelection,
                          icon: const MonoIcon(MonoIcons.close),
                          onPressed: onClear,
                        )
                      : MonoButton(
                          variant: MonoButtonVariant.ghost,
                          onPressed: onClear,
                          child: Text(words.dataTableClearSelection),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The footer of the table layout: the range, the number of rows on a page, and the pages.
class TablePager extends StatelessWidget {
  /// Makes the footer.
  const TablePager({
    super.key,
    required this.range,
    required this.page,
    required this.pages,
    required this.pageSize,
    required this.pageSizes,
    required this.isSingle,
    required this.onPage,
    required this.onPageSize,
  });

  /// The rows that show.
  final String range;

  /// The page.
  final int page;

  /// The number of pages.
  final int pages;

  /// The number of rows on a page.
  final int pageSize;

  /// The numbers that the user can select.
  final List<int> pageSizes;

  /// True: all the rows show on the smallest page, thus only the range shows.
  final bool isSingle;

  /// Gets the new page.
  final ValueChanged<int> onPage;

  /// Gets the new number of rows on a page.
  final ValueChanged<int> onPageSize;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final style = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2, tabular: true);
    const arrow = MonoIcon(MonoIcons.chevronRight);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: geometry.pagerMinHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: geometry.toolbarPaddingInline, vertical: geometry.pagerPaddingBlock),
        child: Align(
          heightFactor: 1,
          alignment: AlignmentDirectional.centerStart,
          child: BarFlow(
            gap: geometry.pagerGap,
            children: [
              DirectedText(range, style: style),
              if (!isSingle)
                BarItem.end(
                  child: Wrap(
                    spacing: geometry.pagerControlGap,
                    runSpacing: geometry.pagerControlGap,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (pageSizes.length > 1)
                        MonoMenu(
                          label: words.dataTableRowsPerPage(formats.number(pageSize)),
                          groups: [
                            MonoMenuChoiceGroup<int>(
                              value: pageSize,
                              onChanged: onPageSize,
                              items: [
                                for (final size in pageSizes) MonoMenuChoice(value: size, label: formats.number(size)),
                              ],
                            ),
                          ],
                          builder: (context, controller) => MonoButton(
                            variant: MonoButtonVariant.ghost,
                            size: MonoButtonSize.sm,
                            onPressed: controller.toggle,
                            child: DirectedText(words.dataTableRowsPerPage(formats.number(pageSize))),
                          ),
                        ),
                      MonoIconButton(
                        label: words.dataTablePreviousPage,
                        // The icon mirrors in a right-to-left layout, and the turn then stays correct.
                        icon: const RotatedBox(quarterTurns: 2, child: arrow),
                        onPressed: page <= 1 ? null : () => onPage(page - 1),
                        disabledReason: words.dataTableFirstPageReason,
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: geometry.pagerControlGap),
                        child: DirectedText(
                          words.dataTablePage(formats.number(page), formats.number(pages)),
                          align: TextAlign.center,
                          style: style,
                        ),
                      ),
                      MonoIconButton(
                        label: words.dataTableNextPage,
                        icon: arrow,
                        onPressed: page >= pages ? null : () => onPage(page + 1),
                        disabledReason: words.dataTableLastPageReason,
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

/// The footer of the list layout: the range and Load more.
class ListFooter extends StatelessWidget {
  /// Makes the footer.
  const ListFooter({
    super.key,
    required this.range,
    required this.hasMore,
    required this.loading,
    required this.focusNode,
    required this.onLoadMore,
  });

  /// The rows that show.
  final String range;

  /// True: there are more rows.
  final bool hasMore;

  /// True while the next rows load.
  final bool loading;

  /// The node of the button.
  final FocusNode focusNode;

  /// Adds rows.
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    final words = MonoLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: geometry.toolbarPaddingInline, vertical: geometry.toolbarPaddingBlock),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.stateGap,
        children: [
          DirectedText(
            range,
            align: TextAlign.center,
            style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2, tabular: true),
          ),
          if (hasMore)
            MonoButton(
              focusNode: focusNode,
              loading: loading,
              loadingLabel: words.dataTableLoading,
              onPressed: onLoadMore,
              child: Text(words.dataTableLoadMore),
            ),
        ],
      ),
    );
  }
}

/// The message in place of the rows.
class TableMessage extends StatelessWidget {
  /// Makes the message.
  const TableMessage({super.key, required this.message, required this.isError});

  /// The texts and the action.
  final MonoDataTableMessage message;

  /// True shows the title in the color of an error.
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final MonoDataTableMessage(:title, :text, :icon, :action) = message;
    final mono = context.mono;
    final geometry = DataTableGeometry(mono);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: geometry.statePaddingInline, vertical: geometry.statePaddingBlock),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.stateGap,
        children: [
          if (icon != null)
            ExcludeSemantics(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: mono.color.fgMuted),
                child: IconSize(size: mono.size.iconLg, child: icon),
              ),
            ),
          DirectedText(
            title,
            align: TextAlign.center,
            style: textStyleOf(
              context,
              MonoTextSize.body,
              color: isError ? mono.color.dangerText : mono.color.fgStrong,
              weight: mono.fontWeight.strong,
            ),
          ),
          if (text != null)
            DirectedText(
              text,
              align: TextAlign.center,
              style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
            ),
          if (action != null)
            MonoButton(
              startIcon: action.startIcon,
              onPressed: action.onPressed,
              disabledReason: action.disabledReason,
              child: Text(action.label),
            ),
        ],
      ),
    );
  }
}
