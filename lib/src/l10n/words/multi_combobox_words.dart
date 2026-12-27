import 'common_words.dart';

/// The words of the multi-combobox. Its list has the words of the combobox.
mixin MultiComboboxWords on CommonWords {
  /// The number of the selected values.
  /// English: `$count selected`.
  String multiComboboxSelected(String count, int amount) => '$count selected';

  /// The number of the selected values and of all the options.
  /// English: `$count of $total selected`.
  String multiComboboxSelectedOf(String count, String total) => '$count of $total selected';

  /// The number of the values with no chip. The default gives "+ 2 more".
  String multiComboboxMore(String count, int amount) => '+ $count more';

  /// The value of the field for a screen reader when nothing is selected.
  /// English: `Nothing selected`.
  String get multiComboboxNone => 'Nothing selected';

  /// The value of the field for a screen reader: the number and all the names.
  /// English: `$count selected: $names`.
  String multiComboboxSummary(String count, int amount, String names) => '$count selected: $names';

  /// The name of the button that removes a chip.
  /// The same as [commonRemoveName].
  String multiComboboxRemove(String name) => commonRemoveName(name);

  /// What a screen reader tells after the user added a value.
  /// English: `$name added`.
  String multiComboboxAdded(String name) => '$name added';

  /// What a screen reader tells after the user removed a value.
  /// English: `$name removed`.
  String multiComboboxRemoved(String name) => '$name removed';

  /// The action that closes the full-screen search.
  /// The same as [commonDone].
  String get multiComboboxDone => commonDone;
}
