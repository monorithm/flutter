import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/text_match.dart';

/// The active item of a list whose focus is at a different place, for example in a search field. The arrow keys change the
/// active item, and typed characters find an item.
///
/// It takes the arrow keys and the page keys, because the app maps them to a scroll.
class ListNavigator extends ChangeNotifier {
  /// Makes a list with no active item.
  ListNavigator({this.loop = false, this.pageSize = 8});

  /// True: after the last item comes the first item.
  final bool loop;

  /// The number of items for Page Up and Page Down.
  final int pageSize;

  int _count = 0;
  bool Function(int index) _canVisit = _all;
  String Function(int index)? _labelOf;
  int? _active;
  Object Function(int index)? _idOf;
  Object? _activeId;
  String _typed = '';
  Timer? _pause;

  static bool _all(int index) => true;

  /// The index of the active item, or null.
  int? get active => _active;

  set active(int? index) {
    final next = index == null || index < 0 || index >= _count || !_canVisit(index) ? null : index;
    _activeId = next == null ? null : _idOf?.call(next);
    if (_active == next) return;
    _active = next;
    notifyListeners();
  }

  /// Gives the items of the list. Call it in `build` or before it: it does not call the listeners.
  ///
  /// The active item stays if it is still there. With [idOf], for example the value of an option, it also stays when it has a
  /// new place in the list. With no [idOf], the place stays.
  void setItems(
    int count, {
    bool Function(int index)? canVisit,
    String Function(int index)? labelOf,
    Object Function(int index)? idOf,
  }) {
    _count = count;
    _canVisit = canVisit ?? _all;
    _labelOf = labelOf;
    _idOf = idOf;
    final id = _activeId;
    if (_active != null && id != null && idOf != null) {
      _active = [for (var i = 0; i < count; i++) i].where((index) => idOf(index) == id).firstOrNull;
    }
    if (_active case final active? when active >= count || !_canVisit(active)) _active = null;
    _activeId = _active == null ? null : idOf?.call(_active!);
  }

  @override
  void dispose() {
    _pause?.cancel();
    super.dispose();
  }

  /// Moves to the first item that can be active.
  void first() => active = _find(0, 1);

  /// Moves to the last item that can be active.
  void last() => active = _find(_count - 1, -1);

  /// Moves [step] items forward or back.
  void move(int step) {
    final way = step.sign;
    final from = _active;
    if (from == null) return way > 0 ? first() : last();
    var index = from + step;
    if (loop && step.abs() == 1 && _count > 0) {
      index = (index + _count) % _count;
      active = _find(index, way) ?? _find(way > 0 ? 0 : _count - 1, way);
      return;
    }
    index = index.clamp(0, _count - 1);
    active = _find(index, way) ?? _find(index, -way) ?? from;
  }

  int? _find(int from, int way) {
    for (var index = from; index >= 0 && index < _count; index += way) {
      if (_canVisit(index)) return index;
    }
    return null;
  }

  /// Handles a key. [typeahead] is true for a list with no search field: a character finds the next item that starts with
  /// the typed text. Home and End go to the first and to the last item only when [homeAndEnd] is true.
  KeyEventResult onKey(KeyEvent event, {bool typeahead = false, bool homeAndEnd = true}) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) return KeyEventResult.ignored;
    final typed = _typed;
    _typed = '';
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        move(1);
      case LogicalKeyboardKey.arrowUp:
        move(-1);
      case LogicalKeyboardKey.pageDown:
        move(pageSize);
      case LogicalKeyboardKey.pageUp:
        move(-pageSize);
      case LogicalKeyboardKey.home when homeAndEnd:
        first();
      case LogicalKeyboardKey.end when homeAndEnd:
        last();
      case _:
        final character = event.character;
        // Only a key that moves ends the typed text.
        _typed = typed;
        // Enter, Escape, and Tab also have a character. Space selects the item, but not in the middle of a text.
        if (!typeahead || character == null || _isControl(character) || character.trim().isEmpty && _typed.isEmpty) {
          return KeyEventResult.ignored;
        }
        return type(character) ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  static bool _isControl(String character) =>
      character.runes.every((rune) => rune < 0x20 || rune >= 0x7f && rune < 0xa0 || rune >= 0xf700 && rune < 0xf900);

  /// Adds a typed character, and moves to the next item that starts with the typed text. A pause of one second starts a new
  /// text. The same character again goes to the next item with this start.
  bool type(String character) {
    final labelOf = _labelOf;
    if (labelOf == null || _count == 0) return false;
    _pause?.cancel();
    _pause = Timer(const Duration(seconds: 1), () => _typed = ''); // ignore-rule: a time of the input, not a motion
    _typed += character;
    final folded = foldText(_typed);
    if (folded.isEmpty) return false;
    final repeats = folded.characters.toSet().length == 1;
    final query = repeats ? folded.characters.first : folded;
    final from = math.max(0, (_active ?? -1) + (repeats ? 1 : 0));
    for (var i = 0; i < _count; i++) {
      final index = (from + i) % _count;
      if (_canVisit(index) && foldText(labelOf(index)).startsWith(query)) {
        active = index;
        return true;
      }
    }
    return true;
  }
}
