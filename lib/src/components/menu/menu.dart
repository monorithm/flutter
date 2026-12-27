import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/anchored_surface.dart';
import '../../base/last_input.dart';
import '../../base/popup_host.dart';
import '../../components/bottom_sheet/sheet_route.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import 'menu_items.dart';
import 'menu_list.dart';

export '../../base/popup_host.dart' show MonoOverlayContainer;
export 'menu_items.dart'
    show MonoMenuChoice, MonoMenuChoiceGroup, MonoMenuGroup, MonoMenuItem, MonoMenuOptionGroup, MonoMenuSection;

/// The actions of an item, for example of a row or a card, or the values of a filter chip.
///
/// The menu opens 4 px from its trigger. On a phone, it opens as a sheet at the bottom edge with the same items.
///
/// [builder] makes the trigger: a button, an icon button, an avatar button, or a menu chip. The trigger opens the menu with
/// `onPressed: controller.toggle`. While the menu is open, it keeps its hover look. A null `onPressed` disables the trigger,
/// and the menu does not open. Disable the trigger, or do not show it, when the menu has no item.
///
/// ```dart
/// MonoMenu(
///   label: 'Item actions',
///   items: [
///     MonoMenuItem(label: 'Edit', icon: const MonoIcon(MonoIcons.edit), shortcut: 'E', onSelected: _edit),
///     MonoMenuItem(label: 'Duplicate', icon: const MonoIcon(MonoIcons.copy), onSelected: _copy),
///   ],
///   destructive: MonoMenuItem(label: 'Delete item', icon: const MonoIcon(MonoIcons.delete), onSelected: _delete),
///   builder: (context, controller) => MonoIconButton(
///     label: 'Item actions',
///     icon: const MonoIcon(MonoIcons.more),
///     onPressed: controller.toggle,
///   ),
/// )
/// ```
class MonoMenu extends StatefulWidget {
  /// Makes the menu of the control that [builder] makes. Give [items], or [groups].
  const MonoMenu({
    super.key,
    required this.label,
    this.items = const [],
    this.groups = const [],
    this.destructive,
    this.container,
    this.controller,
    this.onOpenChanged,
    required this.builder,
  }) : assert(items.length == 0 || groups.length == 0, 'Give the items or the groups, not the two.');

  /// The name of the menu for a screen reader. It is equal to the name of the trigger, for example "Product actions".
  final String label;

  /// The actions of a menu with one group.
  final List<MonoMenuItem> items;

  /// The groups. A separator divides them. A [MonoMenuChoiceGroup] selects one value.
  final List<MonoMenuSection> groups;

  /// The action that removes something, for example "Delete product". It is the last item, after a separator.
  final MonoMenuItem? destructive;

  /// The place of the menu. Null: a sheet on a phone and in a window of less than 768 px, else next to the trigger. An open
  /// menu keeps its place.
  final MonoOverlayContainer? container;

  /// Opens and closes the menu from a different place.
  final MonoOverlayController? controller;

  /// Tells that the menu opened or closed. The moments open and close come first.
  ///
  /// It also tells the close when the app removes an open menu, for example together with its row or its page.
  final ValueChanged<bool>? onOpenChanged;

  /// Builds the trigger.
  final Widget Function(BuildContext context, MonoOverlayController controller) builder;

  @override
  State<MonoMenu> createState() => _MonoMenuState();
}

class _MonoMenuState extends State<MonoMenu> {
  final GlobalKey<PopupHostState> _host = GlobalKey();
  final FocusNode _focus = FocusNode(debugLabel: 'menu');
  bool _fromEnd = false;
  int _opens = 0;

  @override
  void dispose() {
    disposeAfterFrame(_focus);
    super.dispose();
  }

  /// The arrow keys open the menu too, as a press does. A disabled trigger does nothing.
  KeyEventResult _onTriggerKey(KeyEvent event, VoidCallback press) {
    final isUp = event.logicalKey == LogicalKeyboardKey.arrowUp;
    if (!isUp && event.logicalKey != LogicalKeyboardKey.arrowDown) return KeyEventResult.ignored;
    if (event is! KeyDownEvent || _host.currentState!.isOpen) return KeyEventResult.ignored;
    _fromEnd = isUp;
    press();
    return KeyEventResult.handled;
  }

  void _select(MenuEntry entry) {
    final host = _host.currentState!;
    // A second press while the menu closes does nothing.
    if (!host.isOpen) return;
    final source = MenuSource.of(context);
    if (entry.isOption) {
      emitMoment(context, MonoMoment.toggle, source: source, variant: entry.checked! ? 'off' : 'on');
      return entry.onSelected!();
    }
    emitMoment(context, MonoMoment.select, source: source);
    host.closeThen(entry.onSelected!);
  }

  MenuList _list(BuildContext context, {required bool inSheet}) => MenuList(
    // A menu can open again while it closes.
    key: ValueKey(_opens),
    label: widget.label,
    sections: widget.groups.isEmpty ? [MonoMenuGroup(items: widget.items)] : widget.groups,
    destructive: widget.destructive,
    inSheet: inSheet,
    showsShortcuts: !inSheet && MonoWindow.of(context).layout == MonoLayout.desktop,
    start: _fromEnd
        ? MenuStart.last
        : LastInput.isKey
        ? MenuStart.first
        : MenuStart.none,
    focusNode: _focus,
    onSelected: _select,
    onTab: inSheet ? null : _host.currentState!.leaveByTab,
  );

  @override
  Widget build(BuildContext context) {
    final geometry = MenuGeometry(context.mono);
    return PopupHost(
      key: _host,
      controller: widget.controller,
      source: MenuSource.of(context),
      label: widget.label,
      isMenu: true,
      container: widget.container,
      gap: geometry.menuOffset,
      minWidth: geometry.menuMinWidth,
      flipsAlign: true,
      consumesPressOutside: true,
      initialFocusNode: _focus,
      sheetFocusNode: _focus,
      onTriggerKey: _onTriggerKey,
      onOpenChanged: (open) {
        open ? _opens++ : _fromEnd = false;
        widget.onOpenChanged?.call(open);
      },
      surface: (context) {
        final mono = context.mono;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: mono.color.raised,
            borderRadius: BorderRadius.circular(mono.radius.lg),
            boxShadow: mono.shadow.overlay,
          ),
          child: _list(context, inSheet: false),
        );
      },
      sheet: (context) => SheetParts(
        padding: EdgeInsets.only(top: geometry.sheetHandleGap, bottom: geometry.sheetPadding),
        // Each item has the height for a finger, also in a small window of a computer.
        content: MonoTheme(
          density: MonoDensity.touch,
          child: Builder(builder: (context) => _list(context, inSheet: true)),
        ),
      ),
      builder: widget.builder,
    );
  }
}
