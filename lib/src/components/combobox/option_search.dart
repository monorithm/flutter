import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../base/list_navigator.dart';
import '../../l10n/text_match.dart';
import '../../tokens/tokens.g.dart';
import 'combobox_option.dart';

/// An option in the list, with the parts of its name that the user typed.
typedef FoundOption<T extends Object> = ({MonoComboboxOption<T> option, List<TextRange> marks});

/// The options in the list below one name.
typedef FoundGroup<T extends Object> = ({String? label, List<FoundOption<T>> options});

enum _Phase { rest, waits, isSlow, failed }

/// The options that match [query], in the sequence of their rank.
List<FoundOption<T>> findOptions<T extends Object>(List<MonoComboboxOption<T>> options, String query) => [
  for (final (option, match) in rankedMatches(
    options,
    (option) => matchText(option.label, query, others: [?option.path, ?option.detail], names: option.keywords),
  ))
    (option: option, marks: match.ranges),
];

/// The query of a search list, its options, and its active option. The combobox and each other field with a search list use
/// it. A `SearchPanel` shows it.
class OptionSearch<T extends Object> extends ChangeNotifier {
  /// The active option. Its index is the place in [found].
  final ListNavigator list = ListNavigator();

  List<MonoComboboxOption<T>> _options = const [];
  List<MonoComboboxGroup<T>> _suggestions = const [];
  MonoComboboxSearch<T>? _ask;
  List<FoundOption<T>> Function(List<MonoComboboxOption<T>> options, String query) _findOptions = findOptions;
  MonoDuration? _times;

  String _query = '';
  bool _isOpen = false;
  bool _wantsFirst = false;
  bool _isDisposed = false;

  /// The last answer of the server, with its question.
  ({String query, List<MonoComboboxOption<T>> options})? _answer;
  _Phase _phase = _Phase.rest;
  Timer? _timer;
  Completer<void>? _cancel;
  List<FoundGroup<T>>? _groups;

  /// The options of the last answer of the server.
  List<MonoComboboxOption<T>> get answers => _answer?.options ?? const [];

  /// The query, with no space at its two ends.
  String get query => _query;

  bool get _isRemote => _ask != null;

  /// True: the list shows the suggestions of the app, and their names replace the number of results.
  bool get isSuggested => _suggestions.isNotEmpty && (_query.isEmpty || (_isRemote && _answer == null));

  /// True: the row that tells the activity shows.
  bool get isSlow => _phase == _Phase.isSlow;

  /// True: the answer is not there, thus the number of results is not known.
  bool get isPending => _phase == _Phase.waits || isSlow;

  /// True: the server gave no answer.
  bool get hasFailed => _phase == _Phase.failed;

  /// True: the options in the list are not the answer to the query. Enter must not select one of them.
  bool get isStale => _isRemote && _query.isNotEmpty && _answer?.query != _query;

  /// True: the user must type, because the server has the options. It stays true for the first query until the activity
  /// shows, thus the list always has a content.
  bool get needsQuery => _isRemote && _hasNothing && (isPending ? _answer == null : _query.isEmpty);

  /// The query that no option matches, or null. While the server has the next query, it is the one before.
  String? get emptyQuery {
    final query = isPending ? _answer?.query : _query;
    return _hasNothing && query != null && query.isNotEmpty ? query : null;
  }

  bool get _hasNothing => found.isEmpty && !hasFailed && !isSlow;

  /// The groups of the list. With no suggestions, there is one group with no name.
  List<FoundGroup<T>> get groups => _groups ??= _find();

  /// The options of all groups.
  List<FoundOption<T>> get found => [for (final group in groups) ...group.options];

  /// The active option, or null.
  MonoComboboxOption<T>? get active => list.active == null ? null : found.elementAtOrNull(list.active!)?.option;

  List<FoundGroup<T>> _find() {
    if (hasFailed) return [];
    if (isSuggested) {
      return [
        for (final MonoComboboxGroup(:label, :options) in _suggestions)
          (label: label, options: [for (final option in options) (option: option, marks: const [])]),
      ];
    }
    final List<FoundOption<T>> options;
    if (_isRemote) {
      final words = queryWords(_query);
      options = [
        for (final option in _answer?.options ?? _options) (option: option, marks: matchRanges(option.label, words)),
      ];
    } else if (_query.isEmpty) {
      options = [for (final option in _options) (option: option, marks: const [])];
    } else {
      options = _findOptions(_options, _query);
    }
    return [(label: null, options: options)];
  }

  /// Takes the options of the app. Call it in `initState` and in `didUpdateWidget`. An open list changes after the frame.
  void setSource({
    required List<MonoComboboxOption<T>> options,
    List<MonoComboboxGroup<T>>? suggestions,
    MonoComboboxSearch<T>? onSearch,
    List<FoundOption<T>> Function(List<MonoComboboxOption<T>> options, String query)? find,
    required MonoDuration times,
  }) {
    final isNewPlace = _isOpen && (onSearch == null) == _isRemote;
    _options = options;
    _suggestions = suggestions ?? const [];
    _ask = onSearch;
    _findOptions = find ?? findOptions;
    _times = times;
    if (!_isOpen) {
      _groups = null;
      return;
    }
    if (isNewPlace) {
      // The options come from a server now, or they do not come from it any more. The query starts again.
      _stop();
      _phase = _Phase.rest;
      _answer = null;
      _wantsFirst = _query.isNotEmpty;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      _show();
      if (isNewPlace && _isOpen) _search();
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stop();
    list.dispose();
    super.dispose();
  }

  /// Starts a new search. [selected] is the active option, else the first one when [firstIsActive] is true.
  void open({String query = '', T? selected, bool firstIsActive = false}) {
    _stop();
    _isOpen = true;
    _answer = null;
    _phase = _Phase.rest;
    _query = query.trim();
    _wantsFirst = _query.isNotEmpty;
    list.active = null;
    _show();
    if (_query.isEmpty) {
      final index = selected == null ? -1 : found.indexWhere((one) => one.option.value == selected);
      list.active = index >= 0 ? index : (firstIsActive ? 0 : null);
    }
    _search();
  }

  /// Ends the search. The content stays, because the list fades out.
  void close() {
    _isOpen = false;
    _stop();
  }

  /// Takes a new text of the user. The first result becomes active.
  void type(String text) {
    final next = text.trim();
    if (!_isOpen || next == _query) return;
    _query = next;
    _wantsFirst = next.isNotEmpty;
    if (next.isEmpty) {
      _answer = null;
      list.active = null;
    }
    // The problem of the last query is not the state of this one. The activity stays while the user types.
    final wasSlow = isSlow && next.isNotEmpty;
    _stop();
    _phase = wasSlow ? _Phase.isSlow : _Phase.rest;
    _show();
    _search();
  }

  /// Asks the server again.
  void retry() {
    if (!hasFailed) return;
    _phase = _Phase.rest;
    _show();
    _search(wait: Duration.zero);
  }

  void _show() {
    _groups = null;
    final all = found;
    // An option can be in two groups, for example in the recent ones.
    final ids = [
      for (final (index, group) in groups.indexed)
        for (final one in group.options) (index, one.option.value),
    ];
    list.setItems(all.length, idOf: (index) => ids[index]);
    // A query with no word, for example an apostrophe, finds all options. None of them is an answer.
    if (_wantsFirst && all.isNotEmpty && (_isRemote || queryWords(_query).isNotEmpty)) {
      list.first();
      // The answer of the server gets its own first option.
      if (!isStale) _wantsFirst = false;
    }
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _cancel?.complete();
    _cancel = null;
    if (isPending) _phase = _Phase.rest;
  }

  void _search({Duration? wait}) {
    if (!_isRemote || _query.isEmpty) return;
    if (!isSlow) _phase = _Phase.waits;
    notifyListeners();
    _timer = Timer(wait ?? _times!.searchWait, () => unawaited(_request()));
  }

  Future<void> _request() async {
    final cancel = _cancel = Completer<void>();
    final query = _query;
    _timer = Timer(_times!.searchLoading, () {
      _phase = _Phase.isSlow;
      notifyListeners();
    });
    ({String query, List<MonoComboboxOption<T>> options})? answer;
    try {
      answer = (query: query, options: await _ask!(query, cancel.future));
    } on Object {
      // The list tells the problem, and the user can try again.
    }
    if (cancel.isCompleted || _isDisposed) return;
    _timer?.cancel();
    _cancel = null;
    if (answer == null) {
      _phase = _Phase.failed;
    } else {
      _phase = _Phase.rest;
      _answer = answer;
      _wantsFirst = true;
    }
    _show();
  }

  /// True while a key moves the active option. The list then tells the option to a screen reader.
  bool get isMovedByKey => _isMovedByKey;
  bool _isMovedByKey = false;

  /// Moves the active option with the arrow keys and the page keys. The other keys are for the text. With no active option,
  /// the first key goes to the option [start].
  KeyEventResult onKey(KeyEvent event, {int? start}) {
    _isMovedByKey = true;
    final from = list.active;
    final result = list.onKey(event, homeAndEnd: false);
    if (from == null && start != null && start >= 0 && result == KeyEventResult.handled) list.active = start;
    _isMovedByKey = false;
    return result;
  }
}
