import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../base/list_navigator.dart';
import '../../l10n/text_match.dart';
import '../../tokens/tokens.g.dart';
import 'command.dart';

/// A command in the list, with the parts of its label that the user typed.
typedef FoundCommand = ({MonoCommand command, List<TextRange> marks});

/// The commands of a group that match.
typedef FoundCommands = ({String label, List<FoundCommand> commands});

/// The groups with the commands that match [query]. A group with no command goes away. The commands with a match in the label
/// come first, and their groups too: thus Enter does not do a command that matches only by a name that does not show.
List<FoundCommands> matchCommands(List<MonoCommandGroup> groups, String query) {
  final found = [
    for (final group in groups)
      (
        label: group.label,
        commands: [
          for (final command in group.commands)
            if (matchText(command.label, query, others: [?command.detail, ...command.keywords]) case final match?)
              (command: command, marks: match.ranges, inLabel: match.ranges.isNotEmpty),
        ],
      ),
  ];
  final sorted = [
    for (final (:label, :commands) in found)
      if (commands.isNotEmpty)
        (
          label: label,
          hasLabel: commands.any((one) => one.inLabel),
          commands: [
            for (final wanted in [true, false])
              for (final (:command, :marks, :inLabel) in commands)
                if (inLabel == wanted) (command: command, marks: marks),
          ],
        ),
  ];
  return [
    for (final wanted in [true, false])
      for (final (:label, :hasLabel, :commands) in sorted)
        if (hasLabel == wanted) (label: label, commands: commands),
  ];
}

enum _Phase { rest, waits, isSlow, failed }

/// The query of the menu, its commands, and its active command.
class CommandSearch extends ChangeNotifier {
  /// Starts with an empty query. [times] gives the wait before a question to the server.
  CommandSearch(this.times);

  /// The times of the design.
  final MonoDuration times;

  /// The active command. Its index is the place in [commands].
  final ListNavigator list = ListNavigator(loop: true);

  List<MonoCommandGroup> _groups = const [];
  MonoCommandSearch? _ask;
  String _query = '';

  /// The last answer of the server. With no query, it is the list on the screen from before the app gave a server.
  ({String? query, List<MonoCommandGroup> groups})? _answer;
  _Phase _phase = _Phase.rest;
  bool _wantsFirst = true;
  bool _isDisposed = false;
  Timer? _timer;
  Completer<void>? _cancel;

  /// The query, with no space at its two ends.
  String get query => _query;

  /// The groups in the list.
  List<FoundCommands> found = const [];

  /// The commands of all groups.
  List<FoundCommand> get commands => [for (final group in found) ...group.commands];

  /// The ids of the commands.
  List<String> get ids => [for (final one in commands) one.command.id];

  /// The active command, or null for an empty list.
  MonoCommand? get active => list.active == null ? null : commands.elementAtOrNull(list.active!)?.command;

  /// True: the answer needs more than 300 ms.
  bool get isSlow => _phase == _Phase.isSlow;

  /// True: the answer is not there.
  bool get isPending => _phase == _Phase.waits || isSlow;

  /// True: the server gave no answer.
  bool get hasFailed => _phase == _Phase.failed;

  /// True: no command matches the query.
  bool get isEmpty => _query.isNotEmpty && !isPending && !hasFailed && commands.isEmpty;

  /// True: the commands in the list are not the answer to the query, thus Enter must not do one of them.
  bool get isStale => _ask != null && _query.isNotEmpty && _answer?.query != _query;

  /// Takes the commands and the search of the app. The app can also add the server, or take it away, while the menu is open.
  void setSource(List<MonoCommandGroup> groups, MonoCommandSearch? ask) {
    final isDifferent = (ask == null) != (_ask == null);
    if (isDifferent) {
      _stop();
      _phase = _Phase.rest;
      _answer = ask == null || _query.isEmpty
          ? null
          // The commands on the screen stay until the server answers.
          : (
              query: null,
              groups: [
                for (final (:label, :commands) in found)
                  MonoCommandGroup(label: label, commands: [for (final one in commands) one.command]),
              ],
            );
    }
    _groups = groups;
    _ask = ask;
    _show();
    if (isDifferent) _search(Duration.zero);
  }

  /// Takes a new text of the user. The first command becomes active.
  void type(String text) {
    final next = text.trim();
    if (next == _query) return;
    _query = next;
    _wantsFirst = true;
    if (next.isEmpty) _answer = null;
    _stop();
    _show();
    _search(times.searchWait);
  }

  /// Asks the server again.
  void retry() {
    if (!hasFailed) return;
    _phase = _Phase.rest;
    _search(Duration.zero);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stop();
    list.dispose();
    super.dispose();
  }

  void _show() {
    final answer = _answer?.groups;
    found = _ask == null || _query.isEmpty
        ? matchCommands(_groups, _query)
        : hasFailed
        ? const []
        // The commands on the screen stay until the answer comes. The server decides what matches.
        : [
            for (final group in answer ?? _groups)
              if (group.commands.isNotEmpty)
                (
                  label: group.label,
                  commands: [
                    for (final command in group.commands)
                      (command: command, marks: matchRanges(command.label, queryWords(_query))),
                  ],
                ),
          ];
    final all = commands;
    assert(ids.toSet().length == all.length, 'Two commands of the menu have the same id.');
    list.setItems(all.length, idOf: (index) => all[index].command.id);
    if (all.isNotEmpty && (_wantsFirst || list.active == null)) {
      list.first();
      // The answer of the server gets its own first command.
      if (!isStale) _wantsFirst = false;
    }
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _cancel?.complete();
    _cancel = null;
    if (!isSlow || _query.isEmpty) _phase = _Phase.rest;
  }

  void _search(Duration wait) {
    if (_ask == null || _query.isEmpty) return;
    if (!isSlow) _phase = _Phase.waits;
    notifyListeners();
    _timer = Timer(wait, () => unawaited(_request()));
  }

  Future<void> _request() async {
    final cancel = _cancel = Completer<void>();
    final query = _query;
    _timer = Timer(times.searchLoading, () {
      _phase = _Phase.isSlow;
      notifyListeners();
    });
    ({String? query, List<MonoCommandGroup> groups})? answer;
    try {
      answer = (query: query, groups: await _ask!(query, cancel.future));
    } on Object {
      // The menu tells the problem, and the user can try again.
    }
    if (cancel.isCompleted || _isDisposed) return;
    _timer?.cancel();
    _cancel = null;
    _phase = answer == null ? _Phase.failed : _Phase.rest;
    if (answer != null) _answer = answer;
    _show();
  }
}
