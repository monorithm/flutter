import 'common_words.dart';

/// The words of the command menu.
mixin CommandMenuWords on CommonWords {
  /// The name of the menu and of its list.
  String get commandMenuLabel => 'Command menu';

  /// The name of the input, and the text in the empty input.
  String get commandMenuSearch => 'Type a command or search';

  /// The number of the results.
  String commandMenuCount(String count, int amount) => amount == 1 ? '$count result' : '$count results';

  /// The text when no command matches: it repeats the query and tells the next step.
  String commandMenuEmpty(String query) =>
      'No command matches \u201c$query\u201d. Use a shorter word, or a different word.';

  /// The activity while the app gets the commands.
  String get commandMenuLoading => 'Searching';

  /// The name of the close button.
  String get commandMenuClose => commonClose;

  /// The text on the key cap of Escape.
  String get commandMenuEscapeKey => 'Esc';

  /// The text on the key cap of Enter.
  String get commandMenuEnterKey => 'Enter';

  /// What the arrow keys do.
  String get commandMenuMove => 'Move';

  /// What Enter does.
  String get commandMenuOpen => 'Open';

  /// The problem when the app cannot get the commands.
  String get commandMenuError => 'Cannot load the commands.';

  /// The button that gets the commands again.
  String get commandMenuRetry => commonRetry;

  /// The keys that open the menu, for a screen reader. [isApple] is true for a keyboard with the command key.
  String commandMenuKeys({required bool isApple}) => isApple ? 'Command K' : 'Control K';
}
