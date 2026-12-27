import 'package:flutter/widgets.dart';

import '../../l10n/digits.dart';

/// The digits of a code entry and the box that gets the next digit.
///
/// The system edits one text. This class is the rule between that text and the boxes. The text starts with one hidden
/// character: without it, the keyboard of a phone gives no Backspace in an empty text. A space is an empty box.
@immutable
final class CodeBoxes {
  /// The boxes with [digits], an empty text for an empty box. The next digit goes into the box at [position].
  const CodeBoxes(this.digits, this.position, {this.isCode = false});

  /// The boxes of [value], with the first empty box, or the last box, as the position.
  factory CodeBoxes.of(String value, int length) {
    final digits = digitsOf(value, length);
    return CodeBoxes(digits, firstEmpty(digits));
  }

  /// One digit for each box, or an empty text.
  final List<String> digits;

  /// The box that gets the next digit.
  final int position;

  /// True: the digits came together, from a paste or from the system.
  final bool isCode;

  static const String _hidden = '\u200b';

  /// One digit for each box of [value]. A character that is not a digit gives an empty box.
  static List<String> digitsOf(String value, int length) {
    final characters = [for (final character in value.characters) _digitsIn(character)];
    return [for (var i = 0; i < length; i++) i < characters.length && characters[i].length == 1 ? characters[i] : ''];
  }

  /// The box for a focus from out of the group.
  static int firstEmpty(List<String> digits) {
    final empty = digits.indexOf('');
    return empty == -1 ? digits.length - 1 : empty;
  }

  /// The digits of a text in Latin digits. The other characters go away.
  static String _digitsIn(String text) => toLatinDigits(text).replaceAll(RegExp('[^0-9]'), '');

  /// The value: a space for an empty box before a digit, and nothing for the empty boxes at the end.
  String get value => [for (final digit in digits) digit.isEmpty ? ' ' : digit].join().trimRight();

  /// The full code, or an empty text.
  String get code => digits.contains('') ? '' : digits.join();

  int get _start => _hidden.length + position;
  int get _end => _start + digits[position].length;

  /// The text for the system. The digit of the box is selected, thus a new digit replaces it.
  TextEditingValue get text => TextEditingValue(
    text: _hidden + value.padRight(position),
    selection: TextSelection(baseOffset: _start, extentOffset: _end),
  );

  /// The same digits with a different position.
  CodeBoxes at(int next) => CodeBoxes(digits, next.clamp(0, digits.length - 1), isCode: isCode);

  /// Puts the digits of [typed] in the boxes. One digit goes into the box of the position. More digits are a code from a
  /// paste or from the system: they fill the boxes from the first box. Null: [typed] has no digit.
  CodeBoxes? put(String typed) {
    final found = _digitsIn(typed);
    if (found.isEmpty) return null;
    if (found.length == 1) {
      return CodeBoxes([...digits]..[position] = found, position).at(position + 1);
    }
    return CodeBoxes(digitsOf(found, digits.length), 0, isCode: true).at(found.length);
  }

  CodeBoxes _clear(int from, int to, int next) =>
      CodeBoxes([for (final (i, digit) in digits.indexed) i >= from && i <= to ? '' : digit], position).at(next);

  /// The boxes after the system changed [text] to [next]. Null: nothing changes.
  ///
  /// [last] is the text that the system gave before. The user can type a digit before the system has [text]. Then [next] is a
  /// change of [last].
  CodeBoxes? edit(TextEditingValue next, {TextEditingValue? last}) {
    final TextEditingValue(text: before) = text;
    final TextEditingValue(text: after, :selection) = next;
    if (after == before) {
      // The same digit over the digit of the box: only the caret tells it.
      final isTyped = _end > _start && selection.isCollapsed && selection.start == _end;
      return isTyped ? at(position + 1) : null;
    }
    final head = before.substring(0, _start), tail = before.substring(_end);
    final isAtBox = after.length >= head.length + tail.length && after.startsWith(head) && after.endsWith(tail);
    final typed = isAtBox ? after.substring(head.length, after.length - tail.length) : null;
    if (typed != null && typed.isEmpty) return _clear(position, position, position);
    if (typed == null || typed.length > 1) {
      if (_quickKey(last, next) case final value?) return edit(value);
    }
    if (typed != null) return put(typed);
    final removed = before.length - after.length;
    final caret = selection.isValid ? selection.start : after.length;
    if (removed > 0 && after == before.replaceRange(_start - removed.clamp(0, _start), _start, '')) {
      // Backspace in an empty box, or the removal of a word: the boxes before the position. The hidden character stays.
      return position == 0 ? null : _clear(position - removed, position - 1, position - removed);
    }
    if (after.startsWith(_hidden)) {
      if (removed > 0 && caret == _start) return null; // Delete in an empty box.
      // The system wrote a full text, for example an undo.
      final digits = digitsOf(after.substring(_hidden.length), this.digits.length);
      return CodeBoxes(digits, 0).at(caret - _hidden.length);
    }
    if (after.isEmpty) return _clear(0, digits.length - 1, 0);
    // The system replaced the full text, for example an autofill.
    return put(after);
  }

  /// The same key on [text], when [next] is [last] with one more character at the caret, or with one less.
  TextEditingValue? _quickKey(TextEditingValue? last, TextEditingValue next) {
    if (last == null || !last.selection.isValid || !last.selection.isCollapsed) return null;
    final caret = last.selection.start;
    TextEditingValue value(int from, String typed) => TextEditingValue(
      text: text.text.replaceRange(from, _end, typed),
      selection: TextSelection.collapsed(offset: from + typed.length),
    );
    switch (next.text.length - last.text.length) {
      case 1:
        final typed = next.text[caret];
        return next.text == last.text.replaceRange(caret, caret, typed) ? value(_start, typed) : null;
      case -1 when caret > _hidden.length && next.text == last.text.replaceRange(caret - 1, caret, ''):
        return _end == _start && position == 0 ? null : value(_end > _start ? _start : _start - 1, '');
    }
    return null;
  }
}
