import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/option_row.dart';
import 'package:monorithm_ui/src/components/command_menu/command_panel.dart';
import 'package:monorithm_ui/src/components/command_menu/command_row.dart';

import '../../common/common_tests.dart';

/// A desktop window with a mouse and a keyboard.
const desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);

/// The commands that the user did.
final List<String> done = [];

/// A command that writes its id to [done].
MonoCommand command(
  String label, {
  String? id,
  String? detail,
  String? shortcut,
  List<String> keywords = const [],
  VoidCallback? onSelected,
  bool hasIcon = true,
}) => MonoCommand(
  id: id ?? label,
  label: label,
  icon: hasIcon ? const MonoIcon(MonoIcons.star) : null,
  detail: detail,
  shortcut: shortcut,
  keywords: keywords,
  onSelected: onSelected ?? () => done.add(id ?? label),
);

/// Two groups of commands of a sample shop.
List<MonoCommandGroup> sampleGroups() => [
  MonoCommandGroup(
    label: 'Pages',
    commands: [
      command('Orders', detail: '3 new'),
      command('Products', keywords: ['Items', 'Stock']),
      command('Caf\u00e9 menu', detail: 'Pages'),
    ],
  ),
  MonoCommandGroup(
    label: 'Actions',
    commands: [
      command('Create a product', shortcut: 'C'),
      command('Export the orders', detail: 'Options', shortcut: 'E'),
    ],
  ),
];

/// A group with [count] commands.
List<MonoCommandGroup> manyGroups(int count) => [
  MonoCommandGroup(label: 'Pages', commands: [for (var i = 1; i <= count; i++) command('Page $i')]),
];

/// A page with a menu, its button, and a text field.
class Sample extends StatelessWidget {
  /// Shows the menu with [groups].
  const Sample({
    super.key,
    this.groups,
    this.onSearch,
    this.keys = MonoCommandKeys.all,
    this.controller,
    this.onOpenChanged,
    this.onCloseRequest,
    this.hasTrigger = true,
    this.before = const [],
  });

  /// The commands. Null gives [sampleGroups].
  final List<MonoCommandGroup>? groups;

  /// The server.
  final MonoCommandSearch? onSearch;

  /// The keys of the menu.
  final MonoCommandKeys keys;

  /// The controller of the app.
  final MonoOverlayController? controller;

  /// Tells an open and a close.
  final ValueChanged<bool>? onOpenChanged;

  /// Asks the app before the close.
  final bool Function()? onCloseRequest;

  /// True: a button opens the menu.
  final bool hasTrigger;

  /// The parts above the menu.
  final List<Widget> before;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ...before,
      MonoCommandMenu(
        groups: groups ?? sampleGroups(),
        onSearch: onSearch,
        keys: keys,
        controller: controller,
        onOpenChanged: onOpenChanged,
        onCloseRequest: onCloseRequest,
        builder: hasTrigger
            ? (context, controller) => MonoButton(onPressed: controller.open, child: const Text('Search'))
            : null,
      ),
    ],
  );
}

/// The open menu.
final Finder panel = find.byType(CommandPanel);

/// The input of the menu.
final Finder input = find.descendant(of: panel, matching: find.byType(EditableText));

/// The row of the command [label].
Finder row(String label) => find.byWidgetPredicate((widget) => widget is CommandRow && widget.command.label == label);

/// The parts and the keys of the menu.
extension MenuTester on WidgetTester {
  /// Presses Control K.
  Future<void> controlK({LogicalKeyboardKey key = LogicalKeyboardKey.controlLeft}) async {
    await sendKeyDownEvent(key);
    await sendKeyEvent(LogicalKeyboardKey.keyK);
    await sendKeyUpEvent(key);
    await pumpAndSettle();
  }

  /// Presses [key].
  Future<void> key(LogicalKeyboardKey key) async {
    await sendKeyEvent(key);
    await pumpAndSettle();
  }

  /// Types [text] into the input, in the place of the old text.
  Future<void> query(String text) async {
    await enterText(input, text);
    await pumpAndSettle();
  }

  /// The labels of the commands that the list shows, from the top.
  List<String> get labels => [for (final row in widgetList<CommandRow>(find.byType(CommandRow))) row.command.label];

  /// The label of the active command.
  String? get active =>
      widgetList<CommandRow>(find.byType(CommandRow)).where((row) => row.isActive).firstOrNull?.command.label;

  /// The fill and the line of the command [label].
  OptionRow option(String label) => widget(find.descendant(of: row(label), matching: find.byType(OptionRow)));
}
