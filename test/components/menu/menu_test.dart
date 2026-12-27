import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/check_mark.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/key_sign.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_route.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/chip/chip.dart';
import 'package:monorithm_ui/src/components/dialog/dialog.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/menu/menu.dart';
import 'package:monorithm_ui/src/components/menu/menu_list.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/mac_text_input.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _tablet = Around(size: Windows.tablet);

void main() {
  late List<String> actions;
  setUp(() => actions = []);

  Finder menu() => find.byType(MenuList);
  Finder item(String label) => find
      .ancestor(
        of: find.descendant(of: menu(), matching: find.text(label)),
        matching: find.byType(FocusRing),
      )
      .first;
  Finder trigger() => find.byType(MonoIconButton);
  Finder surface() => find.ancestor(of: menu(), matching: find.byType(DecoratedBox)).first;
  BoxDecoration look(WidgetTester tester, String label) =>
      tester
              .widget<DecoratedBox>(find.descendant(of: item(label), matching: find.byType(DecoratedBox)).first)
              .decoration
          as BoxDecoration;
  TextStyle style(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.descendant(of: menu(), matching: find.text(text))).text.style!;
  // The item with the focus, or null.
  String? active(WidgetTester tester) {
    final place = FocusManager.instance.primaryFocus?.context;
    if (place?.findAncestorWidgetOfExactType<MenuList>() == null) return null;
    String? label;
    place!.visitAncestorElements((element) {
      if (element.widget case Semantics(:final properties) when properties.label != null) label = properties.label;
      return label == null;
    });
    return label == 'Item actions' ? null : label;
  }

  bool triggerHasFocus() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<MonoIconButton>() != null;

  List<MonoMenuItem> items() => [
    MonoMenuItem(
      label: 'Edit',
      icon: const MonoIcon(MonoIcons.edit),
      shortcut: 'E',
      onSelected: () => actions.add('edit'),
    ),
    MonoMenuItem(label: 'Duplicate', icon: const MonoIcon(MonoIcons.copy), onSelected: () => actions.add('duplicate')),
    const MonoMenuItem(
      label: 'Share link',
      icon: MonoIcon(MonoIcons.share),
      onSelected: null,
      disabledReason: 'Publish the item first',
    ),
  ];

  Widget itemMenu({
    List<MonoMenuItem>? list,
    List<MonoMenuSection> groups = const [],
    MonoOverlayContainer? container,
    ValueChanged<bool>? onOpenChanged,
    bool enabled = true,
  }) => MonoMenu(
    label: 'Item actions',
    items: groups.isEmpty ? list ?? items() : const [],
    groups: groups,
    destructive: MonoMenuItem(
      label: 'Delete item',
      icon: const MonoIcon(MonoIcons.delete),
      onSelected: () => actions.add('delete'),
    ),
    container: container,
    onOpenChanged: onOpenChanged,
    builder: (context, controller) => MonoIconButton(
      label: 'Item actions',
      icon: const MonoIcon(MonoIcons.more),
      onPressed: enabled ? controller.toggle : null,
      disabledReason: 'Select an item first',
    ),
  );

  // With [keeps], the state stays when a test shows the page again.
  Widget page(Widget child, {Alignment alignment = Alignment.topLeft, bool keeps = false}) => Align(
    key: keeps ? null : UniqueKey(),
    alignment: alignment,
    child: Padding(padding: const EdgeInsets.all(40), child: child),
  );

  Future<void> openByKey(WidgetTester tester, [LogicalKeyboardKey key = LogicalKeyboardKey.enter]) async {
    if (!triggerHasFocus()) await tester.tab();
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> openByPress(WidgetTester tester) async {
    await tester.click(trigger());
    await tester.pumpAndSettle();
  }

  group('at the trigger', () {
    testWidgets('menu/role menu/name: a button that tells what it opens, and a menu with its name and its items', (
      tester,
    ) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      expect(
        tester.getSemantics(trigger()),
        isSemantics(label: 'Item actions', isButton: true, isExpanded: false, value: 'Closed', hint: 'Opens a menu'),
      );
      await openByPress(tester);
      expect(tester.getSemantics(trigger()), isSemantics(isExpanded: true, value: 'Open', hint: 'Opens a menu'));
      final list = tester.semanticsOf(menu());
      expect(list.role, SemanticsRole.menu);
      expect(list.label, 'Item actions');
      for (final label in ['Edit', 'Duplicate', 'Share link', 'Delete item']) {
        expect(tester.semanticsOf(item(label)).role, SemanticsRole.menuItem);
        expect(tester.semanticsOf(item(label)).label, label);
        // VoiceOver knows no menu item.
        expect(tester.semanticsOf(item(label)).flagsCollection.isButton, isTrue);
      }
    });

    testWidgets('menu/item-name menu/group: one item with its shortcut, no icon, and a group with its name', (
      tester,
    ) async {
      await tester.pumpMono(
        page(
          itemMenu(
            groups: [
              MonoMenuGroup(label: 'Sample shop', items: items()),
              MonoMenuGroup(
                items: [MonoMenuItem(label: 'Show the history', onSelected: () {})],
              ),
            ],
          ),
        ),
        around: _desktop,
      );
      await openByPress(tester);
      expect(tester.spoken().skip(2), [
        'Sample shop',
        'Edit | E',
        'Duplicate',
        'Share link | Publish the item first',
        'Show the history',
        'Delete item',
      ]);
      final mono = tester.monoAt(menu());
      expect(style(tester, 'Sample shop').fontSize, mono.fontSize.caption);
      expect(style(tester, 'Sample shop').color, mono.color.fgMuted);
      final label = tester.getRect(find.text('Sample shop'));
      final box = tester.getRect(surface());
      expect(label.left - box.left, 4 + 8);
      expect(label.top - box.top, 4 + 6);
      expect(tester.getRect(item('Edit')).top - label.bottom, closeTo(4, 0.01));
    });

    testWidgets('menu/trigger: while the menu is open, the trigger keeps its hover look', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _tablet);
      BoxDecoration fill() =>
          tester
                  .widget<DecoratedBox>(find.descendant(of: trigger(), matching: find.byType(DecoratedBox)).first)
                  .decoration
              as BoxDecoration;
      final rest = fill().color;
      await tester.tap(trigger());
      await tester.pumpAndSettle();
      expect(fill().color, isNot(rest));
      await tester.tap(trigger());
      await tester.pumpAndSettle();
      expect(fill().color, rest);
    });

    testWidgets('menu/trigger-element: an avatar button and a menu chip open the menu and keep their name', (
      tester,
    ) async {
      final moments = await tester.pumpMono(
        page(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MonoMenu(
                label: 'Account',
                items: [MonoMenuItem(label: 'Sign out', onSelected: () => actions.add('out'))],
                builder: (context, menu) => MonoAvatarButton(name: 'Alex Kim', onPressed: menu.toggle),
              ),
              MonoMenu(
                label: 'Size',
                items: const [MonoMenuItem(label: 'Small', onSelected: null)],
                builder: (context, menu) => MonoChip.menu(label: 'Size', expanded: menu.isOpen, onPressed: menu.toggle),
              ),
            ],
          ),
        ),
        around: _desktop,
      );
      final name = tester.semanticsOf(find.byType(MonoAvatarButton)).label;
      await tester.click(find.byType(MonoAvatarButton));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byType(MonoAvatarButton)), isSemantics(label: name, isExpanded: true));
      await tester.click(item('Sign out'));
      await tester.pumpAndSettle();
      expect(actions, ['out']);
      expect(moments.where((event) => event.source == 'chip' || event.moment == MonoMoment.press), isEmpty);
      await tester.click(find.byType(MonoChip));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.descendant(of: find.byType(MonoChip), matching: find.byType(Pressable))),
        isSemantics(label: 'Size', isExpanded: true),
      );
      expect(tester.getRect(surface()).top - tester.getRect(find.byType(MonoChip)).bottom, 4);
    });

    testWidgets('menu/trigger-element menu/disabled-trigger: a trigger with a description of its own keeps it', (
      tester,
    ) async {
      final controls = <String, Widget Function(VoidCallback? onPressed)>{
        'a button': (onPressed) =>
            MonoButton(onPressed: onPressed, disabledReason: 'Sign in first', child: const Text('Actions')),
        'an icon button': (onPressed) => MonoIconButton(
          label: 'Actions',
          icon: const MonoIcon(MonoIcons.more),
          disabledReason: 'Sign in first',
          onPressed: onPressed,
        ),
        'an avatar': (onPressed) =>
            MonoAvatarButton(name: 'Actions', disabledReason: 'Sign in first', onPressed: onPressed),
        'a chip': (onPressed) =>
            MonoChip.menu(label: 'Actions', expanded: false, disabledReason: 'Sign in first', onPressed: onPressed),
      };
      for (final MapEntry(key: name, value: control) in controls.entries) {
        for (final enabled in [true, false]) {
          await tester.pumpMono(
            MonoMenu(
              label: 'Actions',
              items: items(),
              builder: (context, menu) => control(enabled ? menu.toggle : null),
            ),
            around: _desktop,
          );
          final node = tester.semanticsOf(find.byType(Pressable));
          expect((node.value, node.hint), ('Closed', enabled ? 'Opens a menu' : 'Sign in first'), reason: name);
        }
      }
    });

    testWidgets('menu/position menu/direction: 4 px below the trigger at its start edge, else above it', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final isLtr = direction == TextDirection.ltr;
        final around = Around(size: Windows.desktop, density: MonoDensity.pointer, direction: direction);
        await tester.pumpMono(page(itemMenu(), alignment: Alignment.center), around: around);
        await openByPress(tester);
        final box = tester.getRect(surface());
        final button = tester.getRect(trigger());
        expect(box.top - button.bottom, 4);
        expect(isLtr ? box.left : box.right, isLtr ? button.left : button.right);
        final icon = tester.getCenter(find.descendant(of: item('Edit'), matching: find.byType(MonoIcon)));
        final label = tester.getCenter(find.text('Edit'));
        final key = tester.getCenter(find.byType(KeySign));
        expect(icon.dx < label.dx, isLtr);
        expect(key.dx > label.dx, isLtr);
        await tester.pumpMono(page(itemMenu(), alignment: Alignment.bottomCenter), around: around);
        await openByPress(tester);
        expect(tester.getRect(trigger()).top - tester.getRect(surface()).bottom, 4);
      }
    });

    testWidgets('menu/position-flip: at the end edge of the window, the end edges align', (tester) async {
      await tester.pumpMono(page(itemMenu(), alignment: Alignment.topRight), around: _desktop);
      await openByPress(tester);
      expect(tester.getRect(surface()).right, tester.getRect(trigger()).right);
    });

    testWidgets('menu/position menu/direction: a wide trigger at the edge of the window keeps its start edge', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final isLtr = direction == TextDirection.ltr;
        await tester.pumpMono(
          Align(
            key: UniqueKey(),
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(width: 500, child: itemMenu()),
          ),
          around: _desktop.copyWith(direction: direction),
          alignment: null,
        );
        await openByPress(tester);
        final rect = tester.getRect(surface());
        expect(isLtr ? rect.left : Windows.desktop.width - rect.right, 8, reason: direction.name);
        // With no space at the side that it grows to, the menu aligns with the end edge.
        await tester.pumpMono(
          Align(
            key: UniqueKey(),
            alignment: AlignmentDirectional.topEnd,
            child: SizedBox(width: 200, child: itemMenu()),
          ),
          around: _desktop.copyWith(direction: direction),
          alignment: null,
        );
        await openByPress(tester);
        final other = tester.getRect(surface());
        expect(isLtr ? Windows.desktop.width - other.right : other.left, 8, reason: direction.name);
      }
    });

    testWidgets('menu/position-flip: the menu of a row that scrolls away stays in the window', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        ListView.builder(
          controller: scroll,
          itemCount: 200,
          itemBuilder: (context, i) => SizedBox(height: 60, child: Center(child: i == 3 ? itemMenu() : Text('Row $i'))),
        ),
        around: _desktop,
      );
      await openByKey(tester);
      final window = (Offset.zero & Windows.desktop).deflate(8);
      for (final offset in [120.0, 3000.0]) {
        scroll.jumpTo(offset);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The finders do not search in a row that the list keeps out of view, although its menu shows above the page.
        expect(find.text('Delete item', skipOffstage: false).hitTestable(), findsOne);
        expect(window.expandToInclude(tester.getRect(find.byType(MenuList, skipOffstage: false))), window);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(active(tester), 'Duplicate');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(actions, ['duplicate']);
      expect(find.byType(MenuList, skipOffstage: false), findsNothing);
      expect(triggerHasFocus(), isTrue);
    });

    testWidgets('menu/surface menu/density menu/item menu/target: the sizes and the colors', (tester) async {
      for (final (around, height, text, side, radius) in [
        (_desktop, 32.0, 14.0, 16.0, 12.0),
        (_tablet, 44.0, 16.0, 20.0, 14.0),
        (const Around(size: Windows.tablet, brightness: Brightness.light), 44.0, 16.0, 20.0, 14.0),
      ]) {
        await tester.pumpMono(page(itemMenu()), around: around);
        await openByPress(tester);
        final color = tester.monoAt(menu()).color;
        final box = tester.widget<DecoratedBox>(surface()).decoration as BoxDecoration;
        expect(box.color, color.raised);
        expect(box.boxShadow, tester.monoAt(menu()).shadow.overlay);
        expect(box.borderRadius, BorderRadius.circular(radius));
        expect(tester.getSize(surface()).width, 236);
        final row = tester.getRect(item('Edit'));
        expect(row.width, 236 - 8, reason: '4 px at each side');
        expect(row.height, height);
        expect(row.top - tester.getRect(surface()).top, 4);
        final icon = tester.getRect(find.descendant(of: item('Edit'), matching: find.byType(MonoIcon)));
        expect(icon.size, Size.square(side));
        expect(icon.left - row.left, 8);
        expect(tester.getRect(find.text('Edit')).left - icon.right, 6);
        expect(style(tester, 'Edit').fontSize, text);
        expect(style(tester, 'Edit').color, color.fg);
        expect(
          DefaultTextStyle.of(tester.element(find.descendant(of: item('Edit'), matching: find.byType(MonoIcon))))
              .style
              .color,
          color.fgMuted,
        );
        expect(look(tester, 'Edit').borderRadius, BorderRadius.circular(tester.monoAt(menu()).radius.sm));
        // The full item is the target.
        await tester.tapAt(row.bottomRight - const Offset(1, 1));
        await tester.pumpAndSettle();
        expect(actions.last, 'edit');
      }
    });

    testWidgets('menu/layer: the menu of a trigger in a sheet is above the sheet', (tester) async {
      await tester.pumpMono(
        Builder(
          builder: (context) => MonoButton(
            onPressed: () => showContentSheet<void>(
              context: context,
              source: 'bottom-sheet',
              label: 'Sheet',
              builder: (context) => SheetParts(content: itemMenu(container: MonoOverlayContainer.popover)),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.byType(MonoButton));
      await tester.pumpAndSettle();
      await openByPress(tester);
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(actions, ['duplicate']);
      expect(trigger(), findsOne, reason: 'The sheet stays open');
    });

    testWidgets('menu/wrap menu/no-truncate: a long label makes the menu wider, then it goes to a second line', (
      tester,
    ) async {
      const label = 'Show the full history of each change of this item';
      final long = [MonoMenuItem(label: label, shortcut: 'H', onSelected: () {})];
      await tester.pumpMono(page(itemMenu(list: long)), around: _desktop);
      await openByPress(tester);
      expect(tester.getSize(surface()).width, greaterThan(300));
      expect(tester.getSize(item(label)).height, 32);
      const narrow = Around(size: Size(320, 700));
      await tester.pumpMono(
        page(itemMenu(list: long, container: MonoOverlayContainer.popover)),
        around: narrow,
      );
      await openByPress(tester);
      expect(tester.getRect(surface()).left, greaterThanOrEqualTo(8));
      expect(tester.getRect(surface()).right, lessThanOrEqualTo(312));
      final text = tester.renderObject<RenderParagraph>(find.text(label));
      expect(text.didExceedMaxLines, isFalse);
      expect(text.size.height, greaterThan(40));
      expect(tester.getSize(item(label)).height, text.size.height + 8);
    });

    testWidgets('menu/shortcut menu/shortcut-look menu/shortcut-desktop: a key cap from 1024 px', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByPress(tester);
      final key = tester.getRect(find.byType(KeySign));
      final row = tester.getRect(item('Edit'));
      expect(key.height, greaterThanOrEqualTo(18));
      expect(key.width, greaterThanOrEqualTo(18));
      expect(row.right - key.right, 8);
      expect(key.left - tester.getRect(find.text('Edit')).right, greaterThanOrEqualTo(8));
      final cap = find.descendant(of: find.byType(KeySign), matching: find.byType(DecoratedBox));
      final mono = tester.monoAt(menu());
      expect((tester.widget<DecoratedBox>(cap).decoration as BoxDecoration).color, mono.color.selected);
      expect(style(tester, 'E').fontSize, 10.5);
      expect(style(tester, 'E').color, mono.color.fg2);
      await tester.pumpMono(page(itemMenu()), around: const Around(size: Size(1023, 700)));
      await openByPress(tester);
      expect(find.byType(KeySign), findsNothing);
      expect(tester.semanticsOf(item('Edit')).value, isEmpty);
    });

    testWidgets('menu/separator menu/skip: a line of 1 px to the edges, with no focus', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByPress(tester);
      final line = find.descendant(of: menu(), matching: find.byType(ColoredBox));
      expect(tester.widget<ColoredBox>(line).color, tester.monoAt(menu()).color.lineSubtle);
      expect(tester.getSize(line), Size(tester.getSize(surface()).width, 1));
      expect(tester.getRect(line).top - tester.getRect(item('Share link')).bottom, 4);
      expect(tester.getRect(item('Delete item')).top - tester.getRect(line).bottom, 4);
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pump();
      expect(active(tester), 'Delete item');
    });

    testWidgets('menu/separator: a group with no item shows no separator and no name', (tester) async {
      final empty = [
        const MonoMenuGroup(label: 'Shared', items: []),
        MonoMenuChoiceGroup<int>(items: const [], value: null, onChanged: (_) {}),
      ];
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(
          page(
            itemMenu(
              container: container,
              groups: [
                ...empty,
                MonoMenuGroup(
                  items: [MonoMenuItem(label: 'Edit', onSelected: () {})],
                ),
                ...empty,
              ],
            ),
          ),
          around: _desktop,
        );
        await openByPress(tester);
        final line = find.descendant(
          of: menu(),
          matching: find.byWidgetPredicate(
            (widget) => widget is ColoredBox && widget.color == tester.monoAt(menu()).color.lineSubtle,
          ),
        );
        expect(tester.getRect(line).top, greaterThan(tester.getRect(item('Edit')).bottom));
        expect(tester.getRect(line).bottom, lessThan(tester.getRect(item('Delete item')).top));
        expect(find.text('Shared'), findsNothing);
        if (container == MonoOverlayContainer.popover) {
          expect(tester.getRect(item('Edit')).top - tester.getRect(surface()).top, 4);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a menu that opens with no item gives an error to the developer', (tester) async {
      await tester.pumpMono(
        page(
          MonoMenu(
            label: 'Item actions',
            builder: (context, controller) => MonoIconButton(
              label: 'Item actions',
              icon: const MonoIcon(MonoIcons.more),
              onPressed: controller.toggle,
            ),
          ),
        ),
        around: _desktop,
      );
      expect(tester.takeException(), isNull, reason: 'The app can disable the trigger');
      await tester.tap(trigger());
      await tester.pump();
      expect(
        tester.takeException(),
        isAssertionError.having((error) => error.message, 'message', contains('"Item actions" has no item')),
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('menu/destructive menu/destructive-sign: the last item, after a separator, in the danger colors', (
      tester,
    ) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByPress(tester);
      final color = tester.monoAt(menu()).color;
      expect(style(tester, 'Delete item').color, color.dangerText);
      expect(
        DefaultTextStyle.of(tester.element(find.descendant(of: item('Delete item'), matching: find.byType(MonoIcon))))
            .style
            .color,
        color.dangerText,
      );
      expect(look(tester, 'Delete item').color!.a, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(look(tester, 'Delete item').color, color.dangerSoft);
      expect(tester.getRect(surface()).bottom - tester.getRect(item('Delete item')).bottom, 4);
    });
  });

  group('the keyboard', () {
    testWidgets('menu/keyboard: Enter, Space, and down go to the first item, and up to the last item', (tester) async {
      for (final (key, label) in [
        (LogicalKeyboardKey.enter, 'Edit'),
        (LogicalKeyboardKey.space, 'Edit'),
        (LogicalKeyboardKey.arrowDown, 'Edit'),
        (LogicalKeyboardKey.arrowUp, 'Delete item'),
      ]) {
        await tester.pumpMono(page(itemMenu()), around: _desktop);
        await openByKey(tester, key);
        expect(active(tester), label, reason: key.debugName);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('menu/arrow-keys menu/home-end: the focus goes round, and to the ends', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByKey(tester);
      for (final (key, label) in [
        (LogicalKeyboardKey.arrowDown, 'Duplicate'),
        (LogicalKeyboardKey.arrowDown, 'Share link'),
        (LogicalKeyboardKey.arrowDown, 'Delete item'),
        (LogicalKeyboardKey.arrowDown, 'Edit'),
        (LogicalKeyboardKey.arrowUp, 'Delete item'),
        (LogicalKeyboardKey.home, 'Edit'),
        (LogicalKeyboardKey.end, 'Delete item'),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(active(tester), label);
      }
    });

    testWidgets('menu/typeahead: typed characters go to the next item with this start, and no item goes away', (
      tester,
    ) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByKey(tester);
      for (final label in ['Duplicate', 'Delete item', 'Duplicate']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.pump(const Duration(milliseconds: 1100));
        expect(active(tester), label);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(active(tester), 'Delete item');
      expect(find.text('Edit'), findsOne);
      expect(actions, isEmpty);
    });

    testWidgets('menu/activate: Enter and Space start the action, and the focus goes back to the trigger', (
      tester,
    ) async {
      for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
        await tester.pumpMono(page(itemMenu()), around: _desktop);
        await openByKey(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(menu(), findsNothing);
        expect(triggerHasFocus(), isTrue);
      }
      expect(actions, ['duplicate', 'duplicate']);
    });

    testWidgets('menu/activate: a sheet that the action opens gets the focus, and gives it back to the trigger', (
      tester,
    ) async {
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(
          page(
            Builder(
              builder: (context) => itemMenu(
                container: container,
                list: [
                  MonoMenuItem(
                    label: 'Rename',
                    onSelected: () => showContentSheet<void>(
                      context: context,
                      source: 'dialog',
                      label: 'Rename the item',
                      builder: (context) => SheetParts(
                        content: MonoButton(onPressed: () => Navigator.pop(context), child: const Text('Save')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          around: _tablet,
        );
        await openByKey(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsOne);
        expect(triggerHasFocus(), isFalse, reason: '$container');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsNothing);
        expect(triggerHasFocus(), isTrue, reason: '$container');
      }
    });

    testWidgets('menu/activate: when the action removes the trigger, the focus stays near it', (tester) async {
      for (final byKey in [true, false]) {
        await tester.pumpMono(
          FocusHome(
            label: 'Items',
            child: _Rows(
              key: UniqueKey(),
              menu: (onDelete) => itemMenu(
                list: [MonoMenuItem(label: 'Remove', onSelected: onDelete)],
              ),
            ),
          ),
          around: _tablet,
        );
        if (byKey) {
          await openByKey(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        } else {
          await openByPress(tester);
          await tester.click(item('Remove'));
        }
        await tester.pumpAndSettle();
        expect(trigger(), findsNothing);
        final focus = FocusManager.instance.primaryFocus!;
        expect(focus, isNot(isA<FocusScopeNode>()));
        expect(focus.context!.findAncestorWidgetOfExactType<MonoButton>() != null, byKey);
      }
    });

    for (final (container, place) in [
      for (final container in MonoOverlayContainer.values)
        for (final place in ['page', 'sheet']) (container, place),
    ]) {
      testWidgets(
        'menu/confirm: after a press, a dialog removes the row of the menu, and Space presses no other control '
        '(${container.name}, in a $place)',
        (tester) async {
          final rows = ['One', 'Two', 'Three'];
          final list = StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                for (final row in rows)
                  MonoMenu(
                    key: ValueKey(row),
                    label: row,
                    container: container,
                    items: [
                      MonoMenuItem(
                        label: 'Remove',
                        onSelected: () async {
                          final isSure = await showMonoDialog(
                            context: context,
                            title: 'Remove the item?',
                            description: 'You cannot undo it.',
                            confirmLabel: 'Yes',
                            cancelLabel: 'No',
                          );
                          if (isSure) setState(() => rows.remove(row));
                        },
                      ),
                    ],
                    builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: Text(row)),
                  ),
              ],
            ),
          );
          await tester.pumpMono(
            place == 'page'
                ? list
                : Builder(
                    builder: (context) => MonoButton(
                      onPressed: () => showMonoSheet<void>(context: context, title: 'Cart', builder: (_) => list),
                      child: const Text('Open'),
                    ),
                  ),
            around: _tablet,
          );
          for (final name in [if (place == 'sheet') 'Open', 'Two', 'Remove', 'Yes']) {
            await tester.tap(find.text(name).last);
            await tester.pumpAndSettle();
          }
          expect(rows, ['One', 'Three']);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(menu(), findsNothing);
        },
      );
    }

    testWidgets('menu/role: a row of a list hides the trigger of an open menu, with no error for a screen reader', (
      tester,
    ) async {
      Widget build({required bool shows}) => ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(4),
            child: Visibility(visible: shows, maintainState: true, child: itemMenu()),
          ),
        ],
      );
      await tester.pumpMono(build(shows: true), around: _desktop);
      await openByKey(tester);
      expect(menu(), findsOneWidget);
      await tester.pumpMono(build(shows: false), around: _desktop);
      expect(tester.takeException(), isNull);
      expect(menu(), findsNothing);
    });

    for (final (way, opensByKey) in [('a key', true), ('a press', false)]) {
      testWidgets(
        'menu/phone: after $way, the app removes the row of a menu that is open as a sheet, and Tab goes on',
        (tester) async {
          Widget build({required bool has}) => page(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (has) itemMenu(container: MonoOverlayContainer.sheet),
                MonoButton(onPressed: () {}, child: const Text('Next')),
              ],
            ),
            keeps: true,
          );
          await tester.pumpMono(build(has: true), around: _tablet);
          opensByKey ? await openByKey(tester) : await openByPress(tester);
          expect(menu(), findsOneWidget);
          await tester.pumpMono(build(has: false), around: _tablet);
          expect(menu(), findsNothing);
          if (!opensByKey) await tester.tab();
          expect(focusedName, 'Next');
        },
      );
    }

    testWidgets('menu/escape: Escape closes with no action, and Tab goes to the next control', (tester) async {
      await tester.pumpMono(
        page(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              itemMenu(),
              MonoButton(onPressed: () {}, child: const Text('Next')),
            ],
          ),
        ),
        around: _desktop,
      );
      await openByKey(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
      expect(triggerHasFocus(), isTrue);
      await openByKey(tester);
      await tester.tab(back: true);
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
      expect(triggerHasFocus(), isTrue);
      await openByKey(tester);
      await tester.tab();
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoButton>(), isNotNull);
      expect(actions, isEmpty);
    });

    testWidgets('menu/escape: on macOS, Tab goes from the menu to a text field and back, also from an input method', (
      tester,
    ) async {
      await tester.pumpMono(
        page(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MonoTextField(label: 'Before'),
              itemMenu(),
              const MonoTextField(label: 'After'),
            ],
          ),
        ),
        around: _desktop,
      );
      for (final byCommand in [false, true]) {
        focusIn(tester, trigger());
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(menu(), findsOneWidget);
        await tester.step();
        expect((menu().evaluate().length, focusedName), (0, 'After'));
        await tester.step(back: true, byCommand: byCommand);
        expect(triggerHasFocus(), isTrue);
        await tester.step(back: true);
        expect(focusedName, 'Before');
        await tester.step(byCommand: byCommand);
        expect(triggerHasFocus(), isTrue);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('menu/escape: Tab goes to the next control also when the menu is above it', (tester) async {
      await tester.pumpMono(
        page(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              itemMenu(),
              SizedBox(height: Windows.desktop.height / 2),
              MonoButton(onPressed: () {}, child: const Text('Next')),
            ],
          ),
        ),
        around: _desktop,
      );
      await openByKey(tester);
      await tester.tab();
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoButton>(), isNotNull);
    });

    testWidgets('menu/focus: the item with the focus has the selected fill and the ring of the keyboard', (
      tester,
    ) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      await openByKey(tester);
      final mono = tester.monoAt(menu());
      expect(look(tester, 'Edit').color, mono.color.selected);
      expect(tester.widget<FocusRing>(item('Edit')).show, isTrue);
      expect(tester.widget<FocusRing>(item('Edit')).radius, mono.radius.sm);
      expect(tester.widget<FocusRing>(item('Duplicate')).show, isFalse);
    });

    testWidgets('menu/focus: a list that scrolls does not cut the ring of the item', (tester) async {
      await tester.pumpMono(
        page(
          itemMenu(
            list: [for (var i = 0; i < 30; i++) MonoMenuItem(label: 'Item $i', onSelected: () {})],
          ),
        ),
        around: const Around(size: Windows.landscape, density: MonoDensity.pointer),
      );
      await openByKey(tester);
      final view = tester.getRect(find.descendant(of: menu(), matching: find.byType(Scrollable)));
      for (final key in [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp]) {
        for (var i = 0; i < 31; i++) {
          final ring = tester.getRect(item(active(tester)!)).inflate(4);
          expect(view.expandToInclude(ring), view, reason: active(tester));
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('menu/focus menu/pointer: after a press, the menu has the focus and no item is active', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _tablet);
      await tester.tap(trigger());
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MenuList>(), isNotNull);
      expect(active(tester), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(actions, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(active(tester), 'Edit');
    });

    testWidgets('menu/trigger-focus: the ring of the button shows for the keyboard only', (tester) async {
      await tester.pumpMono(page(itemMenu()), around: _desktop);
      FocusRing ring() =>
          tester.widget<FocusRing>(find.descendant(of: trigger(), matching: find.byType(FocusRing)).first);
      await openByPress(tester);
      await openByPress(tester);
      expect(menu(), findsNothing);
      expect(ring().show, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(ring().show, isTrue);
    });
  });

  testWidgets('menu/trigger-tooltip: the icon button shows its name, but not while the menu is open', (tester) async {
    Finder tip(String text) => find.text(text);
    await tester.pumpMono(page(itemMenu()), around: _desktop);
    await tester.hover(trigger());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tip('Item actions'), findsOne);
    await tester.tapAt(tester.getCenter(trigger()));
    await tester.pumpAndSettle();
    expect(menu(), findsOne);
    expect(tip('Item actions'), findsNothing);
    await tester.pumpMono(page(itemMenu(enabled: false)), around: _desktop);
    await tester.pumpAndSettle();
    await tester.tab();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tip('Select an item first'), findsOne);
  });

  fingerAndMouse('menu/pointer: a press opens, a second press closes, and a press out does nothing more', (
    tester,
    press,
  ) async {
    var other = 0;
    final opens = <bool>[];
    await tester.pumpMono(
      page(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 300,
          children: [
            itemMenu(onOpenChanged: opens.add),
            MonoButton(onPressed: () => other++, child: const Text('Other')),
          ],
        ),
      ),
      around: _tablet,
    );
    await press(trigger());
    await tester.pumpAndSettle();
    expect(menu(), findsOne);
    await press(trigger());
    await tester.pumpAndSettle();
    expect(menu(), findsNothing);
    await press(trigger());
    await tester.pumpAndSettle();
    await press(find.text('Other'));
    await tester.pumpAndSettle();
    expect(menu(), findsNothing);
    expect(other, 0, reason: 'The first press only closes the menu');
    await press(trigger());
    await tester.pumpAndSettle();
    await press(item('Edit'));
    await tester.pumpAndSettle();
    expect(menu(), findsNothing);
    expect(actions, ['edit']);
    expect(opens, [true, false, true, false, true, false]);
  });

  testWidgets('menu/hover: the mouse makes one item active, and a finger shows only the pressed fill', (tester) async {
    await tester.pumpMono(page(itemMenu()), around: _desktop);
    await openByKey(tester);
    final color = tester.monoAt(menu()).color;
    final mouse = await tester.hover(item('Duplicate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(look(tester, 'Duplicate').color, isNot(color.selected));
    await tester.pump(const Duration(milliseconds: 80));
    expect(look(tester, 'Duplicate').color, color.selected);
    expect(look(tester, 'Edit').color!.a, 0);
    expect(tester.widget<FocusRing>(item('Duplicate')).show, isFalse);
    await mouse.moveTo(tester.getRect(surface()).bottomRight + const Offset(40, 40));
    await tester.pumpAndSettle();
    expect(look(tester, 'Duplicate').color!.a, 0);
    final finger = await tester.startGesture(tester.getCenter(item('Duplicate')));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pumpAndSettle();
    expect(look(tester, 'Duplicate').color, color.pressed);
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(actions, isEmpty);
  });

  group('a mouse that does not move', () {
    List<MonoMenuItem> many(int count) => [
      for (var i = 0; i < count; i++) MonoMenuItem(label: 'Item $i', onSelected: () => actions.add('$i')),
    ];
    // The items with the fill of the active item, and the items with a focus ring.
    List<List<String>> shown(WidgetTester tester) {
      final fill = tester.monoAt(menu()).color.selected;
      final labels = [
        for (final row in tester.widgetList<Text>(find.descendant(of: menu(), matching: find.byType(Text))))
          if (row.data case final label? when label.startsWith('Item')) label,
      ];
      return [
        [
          for (final label in labels)
            if (look(tester, label).color == fill) label,
        ],
        [
          for (final label in labels)
            if (tester.widget<FocusRing>(item(label)).show) label,
        ],
      ];
    }

    testWidgets('menu/keyboard menu/hover: an open below it gives the focus to the first item', (tester) async {
      await tester.pumpMono(page(itemMenu(list: many(8))), around: _desktop);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(100, 200));
      addTearDown(mouse.removePointer);
      await openByKey(tester);
      final below = [
        for (var i = 0; i < 8; i++)
          if (tester.getRect(item('Item $i')).contains(const Offset(100, 200))) 'Item $i',
      ].single;
      expect(below, isNot('Item 0'));
      expect(active(tester), 'Item 0');
      expect(shown(tester), [
        ['Item 0'],
        ['Item 0'],
      ]);
      // A movement of 1 px gives the focus to the item below the mouse, with no ring.
      await mouse.moveBy(const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(active(tester), below);
      expect(shown(tester), [
        [below],
        <String>[],
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(shown(tester), [
        ['Item 0'],
        ['Item 0'],
      ]);
      await mouse.moveTo(const Offset(900, 700));
      await tester.pumpAndSettle();
      expect(active(tester), 'Item 0', reason: 'The mouse left a different item');
    });

    testWidgets(
      'menu/arrow-keys menu/hover: a list that scrolls below it keeps the focus at the item of the keyboard',
      (tester) async {
        await tester.pumpMono(
          page(itemMenu(list: many(30))),
          around: const Around(size: Windows.landscape, density: MonoDensity.pointer),
        );
        await openByKey(tester);
        final mouse = await tester.hover(item('Item 2'));
        await tester.pumpAndSettle();
        expect(active(tester), 'Item 2');
        for (var i = 3; i < 25; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(active(tester), 'Item $i');
          expect(shown(tester), [
            ['Item $i'],
            ['Item $i'],
          ]);
        }
        // A wheel also scrolls the list below a mouse at rest. A press selects the item below it.
        final at = tester.getCenter(item('Item 24'));
        await mouse.moveTo(at);
        await tester.pumpAndSettle();
        tester.binding.handlePointerEvent(PointerScrollEvent(position: at, scrollDelta: const Offset(0, -320)));
        await tester.pumpAndSettle();
        expect(active(tester), 'Item 24');
        await mouse.moveBy(const Offset(0, 1));
        await tester.pumpAndSettle();
        expect(active(tester), 'Item 14');
      },
    );
  });

  testWidgets('menu/disabled: a disabled item gets the focus, tells its cause, and does nothing', (tester) async {
    final moments = await tester.pumpMono(page(itemMenu()), around: _desktop);
    await openByKey(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(active(tester), 'Share link');
    expect(
      tester.getSemantics(item('Share link')),
      isSemantics(label: 'Share link', hint: 'Publish the item first', isEnabled: false, isFocused: true),
    );
    expect(
      tester.widget<Opacity>(find.descendant(of: item('Share link'), matching: find.byType(Opacity))).opacity,
      tester.monoAt(menu()).opacity.disabled,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.click(item('Share link'));
    await tester.pumpAndSettle();
    expect(menu(), findsOne);
    expect(moments, [moment(MonoMoment.open, 'menu')]);
  });

  testWidgets('menu/disabled-trigger: it keeps the focus and tells its cause, and no key opens the menu', (
    tester,
  ) async {
    final moments = await tester.pumpMono(page(itemMenu(enabled: false)), around: _desktop);
    await tester.tab();
    expect(
      tester.getSemantics(trigger()),
      isSemantics(hint: 'Select an item first', isEnabled: false, isFocused: true),
    );
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp]) {
      await tester.sendKeyEvent(key);
    }
    await tester.click(trigger());
    await tester.pumpAndSettle();
    expect(menu(), findsNothing);
    expect(moments, isEmpty);
  });

  group('menu/choice:', () {
    Widget filter(String? value, ValueChanged<String> onChanged, {MonoOverlayContainer? container}) => page(
      MonoMenu(
        label: 'Size',
        container: container,
        groups: [
          MonoMenuChoiceGroup<String>(
            value: value,
            onChanged: onChanged,
            items: const [
              MonoMenuChoice(value: 's', label: 'Small'),
              MonoMenuChoice(value: 'm', label: 'Medium'),
              MonoMenuChoice(value: 'l', label: 'Large', enabled: false, disabledReason: 'No large items'),
            ],
          ),
        ],
        builder: (context, menu) => MonoChip.menu(label: 'Size', onPressed: menu.toggle),
      ),
    );
    Finder check() => find.descendant(
      of: menu(),
      matching: find.byWidgetPredicate((widget) => widget is MonoIcon && widget.icon == MonoIcons.check),
    );

    testWidgets('the value that applies has a check, and only a selection changes it', (tester) async {
      final values = <String>[];
      final moments = await tester.pumpMono(filter('m', values.add), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(check(), findsOne);
      expect(find.descendant(of: item('Medium'), matching: check()), findsOne);
      final mono = tester.monoAt(menu());
      expect(tester.widget<MonoIcon>(check()).color, mono.color.accent);
      expect(tester.getSize(check()), Size.square(mono.size.icon));
      expect(style(tester, 'Medium').fontWeight, mono.fontWeight.strong);
      expect(style(tester, 'Small').fontWeight, mono.fontWeight.regular);
      expect(tester.semanticsOf(item('Medium')).role, SemanticsRole.menuItemRadio);
      expect(tester.getSemantics(item('Medium')), isSemantics(isChecked: true, isInMutuallyExclusiveGroup: true));
      expect(tester.getSemantics(item('Small')), isSemantics(isChecked: false));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(values, isEmpty, reason: 'A disabled value');
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      expect(values, isEmpty, reason: 'The focus does not select');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(values, ['s']);
      expect(menu(), findsNothing);
      expect(moments, [
        moment(MonoMoment.open, 'menu'),
        moment(MonoMoment.select, 'menu'),
        moment(MonoMoment.close, 'menu'),
      ]);
    });

    testWidgets('the same value closes the menu with no change', (tester) async {
      final values = <String>[];
      await tester.pumpMono(filter('m', values.add), around: _desktop);
      await tester.click(find.byType(MonoChip));
      await tester.pumpAndSettle();
      await tester.click(item('Medium'));
      await tester.pumpAndSettle();
      expect(values, isEmpty);
      expect(menu(), findsNothing);
    });

    testWidgets('on iOS, a screen reader also gets the value that applies', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await tester.pumpMono(filter('m', (_) {}), around: _desktop);
      await tester.click(find.byType(MonoChip));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(item('Medium')), isSemantics(isChecked: true, isSelected: true));
      expect(tester.getSemantics(item('Small')), isSemantics(isChecked: false, isSelected: false));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('the sheet tells the value with the selected state', (tester) async {
      await tester.pumpMono(filter('m', (_) {}));
      await tester.tap(find.byType(MonoChip));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(item('Medium')), isSemantics(isButton: true, isSelected: true));
      expect(tester.getSemantics(item('Small')), isSemantics(isButton: true, isSelected: false));
      expect(check(), findsOne);
    });
  });

  group('a group of options', () {
    Widget columns(Set<String> values) => page(
      StatefulBuilder(
        builder: (context, setState) => MenuSource(
          source: 'data-table',
          child: MonoMenu(
            label: 'Columns',
            groups: [
              MonoMenuOptionGroup<String>(
                items: const [
                  MonoMenuChoice(value: 'date', label: 'Date'),
                  MonoMenuChoice(value: 'buyer', label: 'Buyer'),
                  MonoMenuChoice(value: 'total', label: 'Total', enabled: false, disabledReason: 'Always shown'),
                ],
                values: values,
                onChanged: (value, isOn) => setState(() => isOn ? values.add(value) : values.remove(value)),
              ),
            ],
            builder: (context, menu) => MonoChip.menu(label: 'Columns', onPressed: menu.toggle),
          ),
        ),
      ),
    );

    testWidgets('the menu stays open, each option has a checkbox, and the moments are of the parent', (tester) async {
      final values = {'date', 'total'};
      final moments = await tester.pumpMono(columns(values), around: _desktop);
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.open, 'data-table')]);
      bool? mark(String label) =>
          tester.widget<CheckMark>(find.descendant(of: item(label), matching: find.byType(CheckMark))).value;
      expect((mark('Date'), mark('Buyer')), (true, false));
      expect(
        tester.getTopLeft(find.text('Buyer')).dx -
            tester.getTopRight(find.descendant(of: item('Buyer'), matching: find.byType(CheckMark))).dx,
        10,
      );
      final node = tester.getSemantics(item('Date'));
      expect(node.role, SemanticsRole.menuItemCheckbox);
      expect(node, isSemantics(label: 'Date', isChecked: true));
      moments.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(menu(), findsOne);
      expect(active(tester), 'Buyer');
      expect(values, {'total', 'buyer'});
      expect((mark('Date'), mark('Buyer')), (false, true));
      expect(moments, [
        moment(MonoMoment.toggle, 'data-table', variant: 'off'),
        moment(MonoMoment.toggle, 'data-table', variant: 'on'),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
    });

    testWidgets('an option whose label changes at the press keeps the focus, also when a different group gets empty', (
      tester,
    ) async {
      var isOn = false;
      await tester.pumpMono(
        page(
          StatefulBuilder(
            builder: (context, setState) => itemMenu(
              groups: [
                MonoMenuGroup(
                  items: [if (!isOn) MonoMenuItem(label: 'Show the grid again', onSelected: () {})],
                ),
                MonoMenuOptionGroup<int>(
                  items: [
                    const MonoMenuChoice(value: 1, label: 'Lines'),
                    MonoMenuChoice(value: 2, label: isOn ? 'Grid is on' : 'Grid is off'),
                  ],
                  values: {if (isOn) 2},
                  onChanged: (_, value) => setState(() => isOn = value),
                ),
              ],
            ),
          ),
        ),
        around: _desktop,
      );
      await openByKey(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(active(tester), 'Grid is off');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(active(tester), 'Grid is on');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(active(tester), 'Lines');
    });

    testWidgets('the sheet has the same options', (tester) async {
      await tester.pumpMono(columns({'date'}));
      await tester.tap(find.byType(MonoChip));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(item('Date')), isSemantics(isChecked: true));
      await tester.tap(item('Buyer'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(item('Buyer')), isSemantics(isChecked: true));
    });
  });

  group('the action sheet', () {
    testWidgets('menu/action-sheet menu/tablet: a sheet below 768 px, else a menu with the touch density', (
      tester,
    ) async {
      for (final (size, isSheet) in [
        (Windows.phone, true),
        (const Size(767, 900), true),
        (const Size(768, 900), false),
        (Windows.tablet, false),
      ]) {
        await tester.pumpMono(page(itemMenu()), around: Around(size: size));
        await openByPress(tester);
        expect(tester.widget<MenuList>(menu()).inSheet, isSheet, reason: '$size');
        expect(tester.getSize(item('Edit')).height, 44);
        if (isSheet) expect(tester.getRect(menu()).bottom, closeTo(size.height - 8, 0.5));
      }
    });

    testWidgets('menu/action-sheet-items menu/surfaces: the same items in the same sequence', (tester) async {
      for (final container in MonoOverlayContainer.values) {
        await tester.pumpMono(page(itemMenu(container: container)), around: _tablet);
        await openByPress(tester);
        final labels = tester
            .widgetList<Text>(find.descendant(of: menu(), matching: find.byType(Text)))
            .map((text) => text.data);
        expect(labels, containsAllInOrder(['Edit', 'Duplicate', 'Share link', 'Delete item']));
        expect(find.descendant(of: menu(), matching: find.byType(MonoIcon)), findsNWidgets(4));
        expect(find.descendant(of: menu(), matching: find.byType(ColoredBox)), findsOne);
        await tester.tap(item('Duplicate'));
        await tester.pumpAndSettle();
      }
      expect(actions, ['duplicate', 'duplicate']);
    });

    testWidgets(
      'menu/action-sheet-look menu/action-sheet-rows: rows of 44 px with a gap of 2 px, above the safe area',
      (tester) async {
        // A small window of a computer has the same rows.
        for (final density in MonoDensity.values) {
          await tester.pumpMono(
            page(itemMenu()),
            around: Around(density: density, padding: const EdgeInsets.only(bottom: 34)),
          );
          await openByPress(tester);
          final row = tester.getRect(item('Edit'));
          expect(row.height, 44);
          expect(row.left, 8);
          expect(row.right, Windows.phone.width - 8);
          expect(tester.getRect(item('Duplicate')).top - row.bottom, 2);
          expect(tester.getRect(item('Delete item')).bottom, lessThanOrEqualTo(Windows.phone.height - 34));
          expect(tester.getRect(item('Delete item')).bottom, greaterThan(Windows.phone.height - 34 - 20));
        }
      },
    );

    testWidgets('menu/action-sheet-role: a dialog with the name of the menu, and the focus stays in it', (
      tester,
    ) async {
      await tester.pumpMono(page(itemMenu()));
      await openByKey(tester);
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map((node) => node.label),
        isNot(contains('Item actions')),
        reason: 'The page behind it is not there',
      );
      final dialog = find.ancestor(
        of: menu(),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.role == SemanticsRole.dialog,
        ),
      );
      expect(tester.widget<Semantics>(dialog).properties.label, 'Item actions');
      expect(active(tester), 'Edit');
      for (var i = 0; i < 6; i++) {
        await tester.tab();
        expect(triggerHasFocus(), isFalse);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(menu(), findsNothing);
      expect(triggerHasFocus(), isTrue);
    });

    testWidgets('menu/action-sheet-close: the scrim and a drag close it with no action, and the focus goes back', (
      tester,
    ) async {
      final moments = await tester.pumpMono(page(itemMenu()));
      for (final close in [
        () => tester.tapAt(const Offset(195, 300)),
        () => tester.fling(item('Edit'), const Offset(0, 300), 1500),
        () => tester.binding.handlePopRoute(),
      ]) {
        await tester.tap(trigger());
        await tester.pumpAndSettle();
        expect(menu(), findsOne);
        await close();
        await tester.pumpAndSettle();
        expect(menu(), findsNothing);
        expect(triggerHasFocus(), isTrue);
      }
      expect(actions, isEmpty);
      expect(moments.where((event) => event.moment == MonoMoment.close), hasLength(3));
      expect(moments.where((event) => event.moment == MonoMoment.press), isEmpty);
    });

    testWidgets('menu/action-sheet-motion menu/direction-motion: it comes from the bottom edge, or it only fades', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(page(itemMenu()), around: Around(direction: direction));
        await tester.tap(trigger());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final early = tester.getRect(menu());
        await tester.pumpAndSettle();
        expect(early.top, greaterThan(tester.getRect(menu()).top));
        expect(early.left, tester.getRect(menu()).left);
      }
      await tester.pumpMono(page(itemMenu()), around: const Around(reducedMotion: true));
      await tester.tap(trigger());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final early = tester.getRect(menu());
      await tester.pumpAndSettle();
      expect(early, tester.getRect(menu()));
    });
  });

  testWidgets('menu/container-change: an open menu stays open, and the trigger keeps the focus', (tester) async {
    await tester.pumpMono(page(itemMenu(), keeps: true), around: _tablet);
    await openByKey(tester);
    await tester.pumpMono(page(itemMenu(), keeps: true));
    expect(menu(), findsOne);
    expect(active(tester), 'Edit');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(triggerHasFocus(), isTrue);
    await tester.pumpMono(page(itemMenu(), keeps: true), around: _tablet);
    expect(triggerHasFocus(), isTrue);
    await tester.pumpMono(page(itemMenu(), keeps: true));
    await openByKey(tester);
    expect(tester.widget<MenuList>(menu()).inSheet, isTrue);
    await tester.pumpMono(page(itemMenu(), keeps: true), around: _tablet);
    expect(menu(), findsOne);
  });

  testWidgets('menu/motion menu/direction-motion: it grows from the corner of the trigger in 150 ms', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        page(itemMenu(), alignment: Alignment.center),
        around: Around(size: Windows.tablet, direction: direction),
      );
      await tester.tap(trigger());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      final early = tester.getRect(surface());
      await tester.pump(const Duration(milliseconds: 150));
      final full = tester.getRect(surface());
      expect(early.width, lessThan(full.width));
      expect(early.width, greaterThan(full.width * 0.97));
      final (a, b) = direction == TextDirection.ltr ? (early.left, full.left) : (early.right, full.right);
      expect(a, closeTo(b, 0.5));
      expect(full.top - early.top, inExclusiveRange(2, 4), reason: 'It starts nearer to the trigger');
      await tester.pumpAndSettle();
      expect(tester.getRect(surface()), full);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(menu(), findsOne);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expect(menu(), findsNothing);
    }
  });

  testWidgets('menu/motion-reduced: with reduced motion, it only fades', (tester) async {
    await tester.pumpMono(page(itemMenu()), around: const Around(size: Windows.tablet, reducedMotion: true));
    await tester.tap(trigger());
    await tester.pump();
    await expectNoMovement(tester, surface(), change: () async {});
    final fade = tester.widget<FadeTransition>(find.ancestor(of: menu(), matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, 1);
  });

  testWidgets('menu/moment menu/moment-trigger: open, then select before close, and no press', (tester) async {
    for (final size in [Windows.desktop, Windows.phone]) {
      final moments = await tester.pumpMono(page(itemMenu()), around: Around(size: size));
      await openByKey(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.open, 'menu')]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(moments, [
        moment(MonoMoment.open, 'menu'),
        moment(MonoMoment.select, 'menu'),
        moment(MonoMoment.close, 'menu'),
      ]);
    }
  });

  for (final container in MonoOverlayContainer.values) {
    testWidgets('menu/moment: the app removes an open menu, and gets its close (${container.name})', (tester) async {
      final controller = MonoOverlayController();
      addTearDown(controller.dispose);
      final opens = <bool>[];
      Widget build({required bool shows}) => shows
          ? MonoMenu(
              label: 'Item actions',
              controller: controller,
              container: container,
              onOpenChanged: opens.add,
              items: items(),
              builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Actions')),
            )
          : const SizedBox();
      final moments = await tester.pumpMono(build(shows: true), around: _tablet);
      controller.open();
      await tester.pumpAndSettle();
      expect(menu(), findsOne);
      await tester.pumpMono(build(shows: false), around: _tablet, moments: moments);
      expect(moments, [moment(MonoMoment.open, 'menu'), moment(MonoMoment.close, 'menu')]);
      expect(opens, [true, false]);
      expect(controller.isOpen, isFalse);
      // The menu comes back closed.
      await tester.pumpMono(build(shows: true), around: _tablet, moments: moments);
      expect(menu(), findsNothing);
      expect(moments, hasLength(2));
    });
  }

  testWidgets('a page that hides the part with the trigger closes the menu, and the focus stays near', (tester) async {
    Widget build({required bool shows}) => page(
      keeps: true,
      Column(
        children: [
          Visibility(visible: shows, maintainState: true, child: itemMenu()),
          MonoButton(onPressed: () {}, child: const Text('Next')),
        ],
      ),
    );
    final moments = await tester.pumpMono(build(shows: true), around: _desktop);
    await openByKey(tester);
    await tester.pumpMono(build(shows: false), around: _desktop, moments: moments);
    expect(moments, [moment(MonoMoment.open, 'menu'), moment(MonoMoment.close, 'menu')]);
    // Nothing of the menu stays in the tree.
    expect(find.byType(MenuList, skipOffstage: false), findsNothing);
    final focused = FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MonoButton>();
    expect((focused!.child as Text).data, 'Next');
  });

  testWidgets('menu/no-direct-feedback: the menu calls no service of the platform', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(page(itemMenu()), around: _desktop);
    calls.clear();
    await openByPress(tester);
    await tester.click(item('Edit'));
    await tester.pumpAndSettle();
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  // n/a menu/forced-colors: Flutter has no forced colors.
  // n/a menu/tv: the package has no TV app.
  // n/a menu/tv-focus: the package has no TV app.
  // n/a menu/car: the package has no app for a car.
  // n/a menu/xr: the package has no app for a headset.

  Widget listMenu(List<String> labels, ValueChanged<String> onChosen, [MonoOverlayContainer? container]) => page(
    keeps: true,
    MonoMenu(
      label: 'Item actions',
      container: container,
      items: [for (final label in labels) MonoMenuItem(label: label, onSelected: () => onChosen(label))],
      builder: (context, menu) =>
          MonoIconButton(label: 'Item actions', icon: const MonoIcon(MonoIcons.more), onPressed: menu.toggle),
    ),
  );
  for (final container in MonoOverlayContainer.values) {
    changingListTests(
      'menu ${container.name}',
      build: (items, onChosen) => listMenu(items, onChosen, container),
      open: openByKey,
      reach: (tester) => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown),
      around: _tablet,
    );
    backTests(
      'menu ${container.name}',
      page: (_) => itemMenu(container: container),
      open: openByPress,
      surface: menu,
      around: _tablet,
    );
    endTests(
      'menu ${container.name}',
      build: (_) => page(itemMenu(container: container)),
      act: (tester) async {
        await tester.tap(trigger());
        await tester.pump();
      },
      around: _tablet,
    );
  }

  testWidgets('a menu can open again while it closes', (tester) async {
    await tester.pumpMono(page(itemMenu()), around: _desktop);
    await openByKey(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(active(tester), 'Delete item');
  });

  testWidgets('the app can open the menu with its own controller', (tester) async {
    final controller = MonoOverlayController(isOpen: true);
    addTearDown(controller.dispose);
    await tester.pumpMono(
      page(
        MonoMenu(
          label: 'Item actions',
          controller: controller,
          items: items(),
          builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Actions')),
        ),
      ),
      around: _desktop,
    );
    expect(menu(), findsOne);
    controller.close();
    await tester.pumpAndSettle();
    expect(menu(), findsNothing);
  });

  final samples = <String, WidgetBuilder>{
    'open': (_) => MonoMenu(
      label: 'Item actions',
      controller: MonoOverlayController(isOpen: true),
      items: items(),
      builder: (context, menu) => MonoButton(onPressed: menu.toggle, child: const Text('Actions of the item')),
    ),
  };
  testWidgets('a choice group with two equal values or an unknown value tells the developer', (tester) async {
    MonoMenuChoiceGroup<String> group(String? value, List<String> values) => MonoMenuChoiceGroup(
      value: value,
      onChanged: (_) {},
      items: [for (final value in values) MonoMenuChoice(value: value, label: value)],
    );
    for (final (section, text) in [
      (group('a', const ['a', 'a']), 'have the same value'),
      (group('c', const ['a', 'b']), 'is not in the items'),
    ]) {
      expect(
        // ignore: invalid_use_of_protected_member
        () => section.entries,
        throwsA(isA<AssertionError>().having((error) => '${error.message}', 'message', contains(text))),
      );
    }
    // ignore: invalid_use_of_protected_member
    expect(group(null, const ['a', 'b']).entries, hasLength(2));
  });

  sizeTests('menu', samples);
  targetTests('menu', samples);
  contrastTests('menu', samples);
}

/// Two rows. The menu of the first row removes it.
class _Rows extends StatefulWidget {
  const _Rows({super.key, required this.menu});

  final Widget Function(VoidCallback onDelete) menu;

  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState extends State<_Rows> {
  bool _isThere = true;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_isThere) widget.menu(() => setState(() => _isThere = false)),
      MonoButton(onPressed: () {}, child: const Text('Second row')),
    ],
  );
}
