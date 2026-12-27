import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/check_mark.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/key_sign.dart';
import '../../base/list_navigator.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'menu_items.dart';

/// The item that gets the focus at the open.
enum MenuStart {
  /// No item, after a press with a pointer. The first arrow key goes to an item.
  none,

  /// The first item.
  first,

  /// The last item, after the up arrow.
  last,
}

/// Gives the moments of the menu below it to a different component, for example to a data table that has a menu as its part.
class MenuSource extends InheritedWidget {
  /// Sets the component of the moments.
  const MenuSource({super.key, required this.source, required super.child});

  /// The id of the contract, for example `data-table`.
  final String source;

  /// The component at [context]. The default is `menu`.
  static String of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MenuSource>()?.source ?? 'menu';

  @override
  bool updateShouldNotify(MenuSource oldWidget) => source != oldWidget.source;
}

/// The items of a menu, for the menu and for its sheet.
class MenuList extends StatefulWidget {
  /// Makes the list.
  const MenuList({
    super.key,
    required this.label,
    required this.sections,
    this.destructive,
    this.inSheet = false,
    this.showsShortcuts = false,
    required this.start,
    required this.focusNode,
    required this.onSelected,
    this.onTab,
  });

  /// The name of the menu.
  final String label;

  /// The groups.
  final List<MonoMenuSection> sections;

  /// The last item.
  final MonoMenuItem? destructive;

  /// True for the action sheet: the items are buttons with a gap.
  final bool inSheet;

  /// True shows the keys of the items.
  final bool showsShortcuts;

  /// The item that gets the focus when [focusNode] gets it.
  final MenuStart start;

  /// The focus of the menu.
  final FocusNode focusNode;

  /// Gets the item that the user selected.
  final ValueChanged<MenuEntry> onSelected;

  /// Called at Tab. Null: Tab moves the focus in the list.
  final void Function({required bool back})? onTab;

  @override
  State<MenuList> createState() => _MenuListState();
}

/// The items of a group. The index is that of the group in the list of the app, which also has the groups with no item.
typedef _Group = ({int index, String? label, List<MenuEntry> entries});

class _MenuListState extends State<MenuList> {
  final ListNavigator _navigator = ListNavigator(loop: true);
  final Map<Object, FocusNode> _nodes = {};
  List<Object> _ids = const [];
  bool _hasStarted = false;
  // The last place of the mouse, and the item that it moved on after the last key.
  Offset? _mouse;
  Object? _pointed;

  @override
  void initState() {
    super.initState();
    assert(
      widget.destructive != null || widget.sections.any((section) => entriesOf(section).isNotEmpty),
      'The menu "${widget.label}" has no item. Disable its trigger, or do not show it.',
    );
    _navigator.addListener(_onActive);
    widget.focusNode.addListener(_onFocus);
    _onFocus();
  }

  @override
  void didUpdateWidget(MenuList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    _navigator.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// The menu gets the focus at the open. After a key, it gives the focus to an item.
  void _onFocus() {
    if (_hasStarted || !widget.focusNode.hasPrimaryFocus) return;
    _hasStarted = true;
    switch (widget.start) {
      case MenuStart.none:
        break;
      case MenuStart.first:
        _navigator.first();
      case MenuStart.last:
        _navigator.last();
    }
  }

  void _onActive() {
    final active = _navigator.active;
    if (active == null) return;
    final node = _nodes[_ids[active]]!;
    if (node.hasPrimaryFocus) return;
    node.requestFocus();
    // The list does not cut the focus ring, which is around the item.
    if (node.context?.findRenderObject() case final RenderBox item?) {
      final focus = context.mono.focus;
      item.showOnScreen(rect: (Offset.zero & item.size).inflate(focus.ringOffset + focus.ringWidth));
    }
  }

  void _setPointed(Object? id) {
    if (_pointed != id) setState(() => _pointed = id);
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyUpEvent) _setPointed(null);
    if (event.logicalKey == LogicalKeyboardKey.tab && widget.onTab != null) {
      if (event is KeyDownEvent) widget.onTab!(back: HardwareKeyboard.instance.isShiftPressed);
      return KeyEventResult.handled;
    }
    return _navigator.onKey(event, typeahead: true);
  }

  /// Gives an id to each item, thus the item with the focus keeps it when the app changes the list. A choice has its value,
  /// because its label can change at the press.
  void _setItems(List<_Group> groups) {
    final entries = [for (final group in groups) ...group.entries];
    final counts = <String, int>{};
    final ids = <Object>[
      for (final group in groups)
        for (final entry in group.entries)
          if (entry.value case final value?)
            (group.index, value)
          else
            (entry.label, counts.update(entry.label, (count) => count + 1, ifAbsent: () => 0)),
    ];
    final hadItem = _navigator.active != null;
    _ids = ids;
    _navigator.setItems(entries.length, labelOf: (index) => entries[index].label, idOf: (index) => ids[index]);
    for (final id in ids) {
      _nodes.putIfAbsent(id, () => FocusNode(debugLabel: 'menu item'));
    }
    // The item with the focus went away. The menu gets the focus, not a different item: Enter must not start it.
    if (hadItem && _navigator.active == null) widget.focusNode.requestFocus();
    final gone = _nodes.keys.where((id) => !ids.contains(id)).toList();
    if (gone.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final id in gone) {
        if (!_ids.contains(id)) _nodes.remove(id)?.dispose();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = MenuGeometry(mono);
    final inSheet = widget.inSheet;
    final side = inSheet ? geometry.sheetPadding : geometry.menuPadding;
    final gap = inSheet ? geometry.sheetGap : 0.0;
    final groups = [
      for (final (index, section) in widget.sections.indexed)
        (index: index, label: section.label, entries: entriesOf(section)),
      if (widget.destructive case final item?)
        (index: widget.sections.length, label: null, entries: [MenuEntry.of(item)]),
    ].where((group) => group.entries.isNotEmpty).toList();
    _setItems(groups);

    var position = 0;
    final parts = <Widget>[];
    for (final (:index, :label, :entries) in groups) {
      if (parts.isNotEmpty) {
        parts.add(
          Padding(
            padding: EdgeInsets.symmetric(vertical: geometry.separatorMargin),
            child: SizedBox(
              height: geometry.separatorHeight,
              child: ColoredBox(color: mono.color.lineSubtle),
            ),
          ),
        );
      }
      final items = Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            if (label != null)
              ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    geometry.groupLabelPaddingSide,
                    geometry.groupLabelPaddingTop,
                    geometry.groupLabelPaddingSide,
                    geometry.groupLabelPaddingBottom,
                  ),
                  child: DirectedText(
                    label,
                    style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted),
                  ),
                ),
              ),
            for (final entry in entries) _item(entry, position++, isDestructive: index == widget.sections.length),
          ],
        ),
      );
      parts.add(
        label == null ? items : Semantics(container: true, explicitChildNodes: true, label: label, child: items),
      );
    }
    final list = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: parts,
    );
    // The menu with its name is in the part with the focus, thus a screen reader starts at the name.
    return Focus(
      focusNode: widget.focusNode,
      skipTraversal: true,
      includeSemantics: false,
      // An item gives its keys to the list first.
      onKeyEvent: (node, event) => node.hasPrimaryFocus ? _onKey(event) : KeyEventResult.ignored,
      child: inSheet
          ? list
          : Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.menu,
              label: widget.label,
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.symmetric(vertical: side),
                child: IntrinsicWidth(child: list),
              ),
            ),
    );
  }

  Widget _item(MenuEntry entry, int index, {required bool isDestructive}) {
    final inSheet = widget.inSheet;
    final id = _ids[index];
    final node = _nodes[id]!;
    final shortcut = widget.showsShortcuts ? entry.shortcut : null;
    final isChoice = entry.checked != null;
    final control = Pressable(
      source: 'menu',
      onPressed: entry.onSelected == null ? null : () => widget.onSelected(entry),
      moment: null,
      focusNode: node,
      // In a menu, Tab closes it. In a sheet, Tab goes from item to item.
      skipTraversal: !inSheet && _navigator.active != index,
      onFocusChange: (focused) {
        if (focused && index < _ids.length) _navigator.active = index;
      },
      onKeyEvent: (_, event) => _onKey(event),
      target: false,
      label: entry.label,
      value: shortcut,
      hint: entry.reason,
      // Only a browser has a role for the item of a menu. A phone tells that it is a button.
      role: entry.isOption || (kIsWeb && !inSheet) ? PressRole.none : PressRole.button,
      semanticsRole: inSheet
          ? null
          : entry.isOption
          ? SemanticsRole.menuItemCheckbox
          : isChoice
          ? SemanticsRole.menuItemRadio
          : SemanticsRole.menuItem,
      checked: inSheet && !entry.isOption ? null : entry.checked,
      inGroup: inSheet || !isChoice || entry.isOption ? null : true,
      selected: inSheet && !entry.isOption ? entry.checked : null,
      builder: (context, state) => _MenuRow(
        entry: entry,
        state: state,
        showsRing: state.ring && _pointed != id,
        shortcut: shortcut,
        isDestructive: isDestructive,
      ),
    );
    return MouseRegion(
      key: ValueKey(id),
      onEnter: (event) => _mouse = event.position,
      // One item is active: the one that the mouse moves on gets the focus. A menu that opens or scrolls below a mouse at
      // rest does not move the focus.
      onHover: (event) {
        _mouse = event.position;
        _setPointed(id);
        node.requestFocus();
      },
      onExit: (event) {
        if (event.position == _mouse || !node.hasPrimaryFocus) return;
        _navigator.active = null;
        widget.focusNode.requestFocus();
      },
      child: control,
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.entry,
    required this.state,
    required this.showsRing,
    required this.shortcut,
    required this.isDestructive,
  });

  final MenuEntry entry;
  final PressState state;
  final bool showsRing;
  final String? shortcut;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = MenuGeometry(mono);
    final isChecked = !entry.isOption && (entry.checked ?? false);
    final active = isDestructive ? color.dangerSoft : color.selected;
    final fill = state.pressed && !isDestructive
        ? color.pressed
        : state.pressed || state.focused
        ? active
        : active.withValues(alpha: 0);
    Widget content = Row(
      children: [
        if (entry.isOption)
          Padding(
            padding: EdgeInsetsDirectional.only(end: CheckboxGeometry(mono).rowGap),
            child: ExcludeSemantics(child: CheckMark(value: entry.checked)),
          ),
        if (entry.icon case final icon?)
          ExcludeSemantics(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: geometry.iconGap),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: isDestructive ? color.dangerText : color.fgMuted),
                child: IconSize(size: mono.size.icon, child: icon),
              ),
            ),
          ),
        Expanded(
          child: DirectedText(
            entry.label,
            style: textStyleOf(
              context,
              MonoTextSize.body,
              color: isDestructive
                  ? color.dangerText
                  : isChecked
                  ? color.fgStrong
                  : color.fg,
              weight: isChecked ? mono.fontWeight.strong : mono.fontWeight.regular,
            ),
          ),
        ),
        if (shortcut case final shortcut?)
          Padding(
            padding: EdgeInsetsDirectional.only(start: geometry.shortcutGap),
            child: KeySign([shortcut]),
          ),
        if (isChecked)
          Padding(
            padding: EdgeInsetsDirectional.only(start: geometry.shortcutGap),
            child: MonoIcon(MonoIcons.check, size: mono.size.icon, color: color.accent),
          ),
      ],
    );
    // The fill and the ring of the focus stay clear.
    if (!state.enabled) content = Opacity(opacity: mono.opacity.disabled, child: content);
    return FocusRing(
      show: showsRing,
      radius: mono.radius.sm,
      child: SmoothBox(
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(mono.radius.sm)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: mono.size.controlMd),
          child: Padding(
            // A label of two lines does not touch the edges of the item.
            padding: EdgeInsets.symmetric(horizontal: geometry.itemPadding, vertical: geometry.menuPadding),
            child: content,
          ),
        ),
      ),
    );
  }
}
