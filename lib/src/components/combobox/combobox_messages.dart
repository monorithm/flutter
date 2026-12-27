import 'package:flutter/foundation.dart';

/// The texts of one field with a search list: a `MonoCombobox`, a multi-combobox, or a locale picker. A null text is the one
/// of `MonoLocalizations`.
///
/// ```dart
/// MonoCombobox<int>(
///   label: 'Person',
///   onSearch: findPersons,
///   messages: MonoComboboxMessages(start: 'Type a name.', empty: (query) => 'No person has the name $query.'),
/// )
/// ```
@immutable
final class MonoComboboxMessages {
  /// Makes the texts.
  const MonoComboboxMessages({
    this.count,
    this.empty,
    this.start,
    this.loading,
    this.error,
    this.retry,
    this.clear,
    this.open,
    this.close,
  });

  /// The number of the results, above the options. The text has the digits of the language, and the second value is for the
  /// plural.
  final String Function(String count, int amount)? count;

  /// The text when no option matches. Repeat the query, and tell the next step.
  final String Function(String query)? empty;

  /// The text before the user types, when the options are on a server.
  final String? start;

  /// The activity while the search is in operation.
  final String? loading;

  /// The problem when the options do not load.
  final String? error;

  /// The action that searches again.
  final String? retry;

  /// The name of the button that removes the text and the value.
  final String? clear;

  /// The name of the button that opens the list.
  final String? open;

  /// The name of the button that closes the full-screen search.
  final String? close;
}
