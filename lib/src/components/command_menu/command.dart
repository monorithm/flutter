import 'package:flutter/widgets.dart';

/// A command of a `MonoCommandMenu`: a page that it opens, or an action that it does.
@immutable
final class MonoCommand {
  /// Makes a command.
  const MonoCommand({
    required this.id,
    required this.label,
    this.icon,
    this.detail,
    this.shortcut,
    this.keywords = const [],
    required this.onSelected,
  });

  /// No other command of the menu has this value.
  final String id;

  /// The name of the page, or the action with a verb, for example "Create a product".
  final String label;

  /// An icon at the start side. A screen reader does not read it.
  final Widget? icon;

  /// A short text at the end side, for example the place of a page or a number. The search also finds it.
  final String? detail;

  /// The key of the same action outside the menu, for example "E". The app connects the key.
  final String? shortcut;

  /// Other names. The search finds them, and they do not show.
  final List<String> keywords;

  /// Does the command. At this time, the menu is closed, and the focus is back at its place. If the user cannot undo the
  /// action, open a dialog that confirms it.
  final VoidCallback onSelected;
}

/// Commands that go together, with a name, for example "Pages".
@immutable
final class MonoCommandGroup {
  /// Makes a group.
  const MonoCommandGroup({required this.label, required this.commands});

  /// The name.
  final String label;

  /// The commands. Give only the commands that the user can do.
  final List<MonoCommand> commands;
}

/// Gets the commands for [query] from a server, in the sequence of the list. An error shows a button that tries again.
///
/// [cancelled] completes when the answer is no longer necessary, for example after the next key.
typedef MonoCommandSearch = Future<List<MonoCommandGroup>> Function(String query, Future<void> cancelled);

/// The keys that open the menu from each place of the page.
enum MonoCommandKeys {
  /// Control K, or Command K on an Apple keyboard, and the key "/" outside a text.
  all,

  /// Only Control K or Command K.
  controlK,

  /// No key. Then a user of speech input does not open the menu by accident.
  none,
}
