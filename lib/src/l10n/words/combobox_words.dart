import 'common_words.dart';

/// The words of the combobox. The other fields with a search list use them too.
mixin ComboboxWords on CommonWords {
  /// The number of the results, above the options.
  String comboboxCount(String count, int amount) => switch (amount) {
    0 => 'No results',
    1 => '$count result',
    _ => '$count results',
  };

  /// The text when no option matches: it repeats the query and tells the next step.
  String comboboxEmpty(String query) =>
      'No option matches \u201c$query\u201d. Use a shorter word, or a different word.';

  /// The text before the user types, when the options are on a server.
  String get comboboxStart => 'Type to search.';

  /// The activity while the search is in operation.
  String get comboboxLoading => 'Searching';

  /// The problem when the options do not load.
  String get comboboxError => 'Cannot load the options.';

  /// The action that searches again.
  String get comboboxRetry => commonRetry;

  /// The name of the button that removes the text and the value.
  String get comboboxClear => commonClear;

  /// The name of the button that opens the list.
  String get comboboxOpen => 'Show the options';

  /// The name of the button that closes the full-screen search.
  String get comboboxClose => commonClose;
}
