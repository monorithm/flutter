import 'package:flutter/widgets.dart';

/// One option of a `MonoCombobox`.
@immutable
final class MonoComboboxOption<T extends Object> {
  /// Makes an option.
  const MonoComboboxOption({
    required this.value,
    required this.label,
    this.locale,
    this.path,
    this.detail,
    this.keywords = const [],
    this.enabled = true,
    this.disabledReason,
  });

  /// The value of the field when the user selects the option.
  final T value;

  /// The name. The part that the user typed is bold.
  final String label;

  /// The language of [label], if it is not the language of the app.
  final Locale? locale;

  /// The place in a hierarchy, for example "Home > Garden". It shows below the name, and the search also finds it. Thus two
  /// options with the same name are clear.
  final String? path;

  /// A short text at the end side, for example a calling code. The search also finds it.
  final String? detail;

  /// Other names, for example "UK" for "United Kingdom". They do not show.
  final List<String> keywords;

  /// False: the option has a lock, and the user cannot select it. Give the cause in [disabledReason].
  final bool enabled;

  /// The cause next to the lock, for example "Approval needed".
  final String? disabledReason;
}

/// Options with a name above them, for example "Recent".
@immutable
final class MonoComboboxGroup<T extends Object> {
  /// Makes a group.
  const MonoComboboxGroup({this.label, required this.options});

  /// The name. Null shows no name.
  final String? label;

  /// The options.
  final List<MonoComboboxOption<T>> options;
}

/// A search on a server. The answer has the options for [query], in the sequence of the list. An error shows a button that
/// tries again.
///
/// [cancelled] completes when the answer is no longer necessary, for example after the next key. Give it to the request, for
/// example as the `abortTrigger` of the package `http`.
typedef MonoComboboxSearch<T extends Object> = Future<List<MonoComboboxOption<T>>> Function(
  String query,
  Future<void> cancelled,
);
