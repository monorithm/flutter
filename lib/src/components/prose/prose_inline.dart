import 'prose_model.dart';

// The reader of the marks in a line of Markdown: bold, italic, strikethrough, inline code, and line breaks. It obeys the
// rules of CommonMark for the marks, and of GitHub for the strikethrough. All other marks stay as text.

/// A sequence of *, _, or ~ that can start or end a format.
class _Sign {
  _Sign(this.token, this.char, this.size, {required this.opens, required this.closes, this.before}) : count = size;

  /// The place in the list of the tokens.
  final int token;
  final String char;

  /// The number of the characters at the start, and the number that are not used.
  final int size;
  int count;
  final bool opens;
  final bool closes;
  _Sign? before;
  _Sign? after;

  void remove() {
    before?.after = after;
    after?.before = before;
  }
}

class _Token {
  _Token(this.text, {this.isCode = false, this.sign});

  final String text;
  final bool isCode;
  final _Sign? sign;
}

final RegExp _space = RegExp(r'\s');
final RegExp _punctuation = RegExp(r'[!-/:-@\[-`{-~\p{P}]', unicode: true);
final RegExp _symbol = RegExp(r'\p{S}', unicode: true);
final RegExp _escaped = RegExp(r'[!-/:-@\[-`{-~]');
final RegExp _entity = RegExp(r'&(?:#(\d{1,7})|#[xX]([\da-fA-F]{1,6})|(amp|lt|gt|quot|apos|nbsp));');
final RegExp _plain = RegExp(r'[^\\`&\n*_~]+');
const Map<String, String> _names = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': '\u00a0'};

bool _isSpace(String c) => c.isEmpty || _space.hasMatch(c);

/// A punctuation mark for all the renderers.
bool isPunctuation(String c) => _punctuation.hasMatch(c);

/// A symbol outside ASCII, for example an emoji. Only the later versions of CommonMark read it as a punctuation mark.
bool isSymbol(String c) => !isPunctuation(c) && _symbol.hasMatch(c);

/// The character of a number. A number that is not a character gives the replacement character. A carriage return gives a space:
/// a different renderer would read it as the end of a line, and then find a heading or a list.
String characterOf(int code) => switch (code) {
  0x0d => ' ',
  0 || > 0x10ffff || (>= 0xd800 && <= 0xdfff) => '\ufffd',
  _ => String.fromCharCode(code),
};

bool _isLow(int unit) => unit & 0xfc00 == 0xdc00;
bool _isHigh(int unit) => unit & 0xfc00 == 0xd800;

/// The character before a place, and the character at a place. Some characters have two units.
String _charBefore(String text, int at) {
  if (at == 0) return '';
  final isPair = at > 1 && _isLow(text.codeUnitAt(at - 1)) && _isHigh(text.codeUnitAt(at - 2));
  return text.substring(isPair ? at - 2 : at - 1, at);
}

String _charAt(String text, int at) {
  if (at >= text.length) return '';
  final isPair = at + 1 < text.length && _isHigh(text.codeUnitAt(at)) && _isLow(text.codeUnitAt(at + 1));
  return text.substring(at, isPair ? at + 2 : at + 1);
}

/// Finds the end of a code run: the next sequence of ` with the same length. The places are known, thus the search is fast.
class _CodeEnds {
  _CodeEnds(String source) {
    for (final match in RegExp('`+').allMatches(source)) {
      _places.putIfAbsent(match[0]!.length, () => []).add(match.start);
    }
  }

  final Map<int, List<int>> _places = {};
  final Map<int, int> _next = {};

  int find(int size, int from) {
    final places = _places[size];
    if (places == null) return -1;
    // The reader goes from the start to the end. Thus a place before it has no use again.
    var next = _next[size] ?? 0;
    while (next < places.length && places[next] < from) {
      next++;
    }
    _next[size] = next;
    return next < places.length ? places[next] : -1;
  }
}

/// The text between two marks. It joins its parts one time: with a copy at each step, a long text would stop the app.
class _Text {
  final StringBuffer _all = StringBuffer();
  // The spaces and the tabs at the end. They go away before a line break.
  final StringBuffer _gap = StringBuffer();

  void add(String part) {
    final solid = trimEndGaps(part);
    if (solid.isNotEmpty) {
      _all
        ..write(_gap)
        ..write(solid);
      _gap.clear();
    }
    _gap.write(part.substring(solid.length));
  }

  /// Ends a line. Two spaces at its end are a line break. If not, the line continues.
  void endLine({required bool isHard}) {
    final breaks = isHard || _gap.toString().endsWith('  ');
    _gap.clear();
    add(breaks ? '\n' : ' ');
  }

  String take() {
    final text = '$_all$_gap';
    _all.clear();
    _gap.clear();
    return text;
  }
}

(List<_Token>, List<_Sign>) _tokensOf(String source, {required bool symbols}) {
  bool isMark(String c) => isPunctuation(c) || (symbols && isSymbol(c));
  final tokens = <_Token>[];
  final signs = <_Sign>[];
  final codeEnds = _CodeEnds(source);
  final text = _Text();
  void flush() {
    final all = text.take();
    if (all.isNotEmpty) tokens.add(_Token(all));
  }

  String at(int i) => i < source.length ? source[i] : '';
  var i = 0;
  while (i < source.length) {
    final plain = _plain.matchAsPrefix(source, i);
    if (plain != null) {
      text.add(plain[0]!);
      i = plain.end;
      continue;
    }
    final c = source[i];
    if (c == r'\' && _escaped.hasMatch(at(i + 1))) {
      text.add(source[i + 1]);
      i += 2;
    } else if (c == '\n' || (c == r'\' && at(i + 1) == '\n')) {
      // A backslash at the end of a line is a line break.
      text.endLine(isHard: c == r'\');
      i += c == r'\' ? 2 : 1;
      while (at(i) == ' ' || at(i) == '\t') {
        i++;
      }
    } else if (c == '&') {
      final entity = _entity.matchAsPrefix(source, i);
      if (entity == null) {
        text.add(c);
        i++;
        continue;
      }
      final code = entity[1] ?? entity[2];
      text.add(code == null ? _names[entity[3]]! : characterOf(int.parse(code, radix: entity[1] != null ? 10 : 16)));
      i = entity.end;
    } else if (c == r'\') {
      text.add(c);
      i++;
    } else {
      var end = i;
      while (at(end) == c) {
        end++;
      }
      final size = end - i;
      final close = c == '`' ? codeEnds.find(size, end) : -1;
      if (close >= 0) {
        final code = source.substring(end, close).replaceAll('\n', ' ');
        flush();
        // One space at the two ends is a part of the marks. It separates a ` at the end of the code from the marks.
        final isPadded =
            code.length > 1 && code.startsWith(' ') && code.endsWith(' ') && code.replaceAll(' ', '').isNotEmpty;
        tokens.add(_Token(isPadded ? code.substring(1, code.length - 1) : code, isCode: true));
        i = close + size;
        continue;
      }
      final before = _charBefore(source, i);
      final after = _charAt(source, end);
      final left = !_isSpace(after) && (!isMark(after) || _isSpace(before) || isMark(before));
      final right = !_isSpace(before) && (!isMark(before) || _isSpace(after) || isMark(after));
      if (c == '`' || (c == '~' && size != 2) || (!left && !right)) {
        text.add(source.substring(i, end));
      } else {
        flush();
        final sign = _Sign(
          tokens.length,
          c,
          size,
          // The character _ is also a part of a word: snake_case has no format.
          opens: left && (c != '_' || !right || isMark(before)),
          closes: right && (c != '_' || !left || isMark(after)),
          before: signs.isEmpty ? null : signs.last,
        );
        sign.before?.after = sign;
        signs.add(sign);
        tokens.add(_Token(source.substring(i, end), sign: sign));
      }
      i = end;
    }
  }
  flush();
  return (tokens, signs);
}

typedef _Format = ({int mark, int from, int to});

/// Finds the two ends of each format: the procedure "process emphasis" of CommonMark.
List<_Format> _formatsOf(List<_Sign> signs) {
  final formats = <_Format>[];
  // The place where the search for a start stops. Thus the time of the search does not increase with the square of the text.
  final bottoms = <(String, bool, int), _Sign?>{};
  _Sign? close = signs.isEmpty ? null : signs.first;
  while (close != null) {
    final current = close;
    if (!current.closes) {
      close = current.after;
      continue;
    }
    final key = (current.char, current.opens, current.size % 3);
    final bottom = bottoms[key];
    var open = current.before;
    while (open != null && open != bottom) {
      final isThree = (current.opens || open.closes) && current.size % 3 != 0 && (open.size + current.size) % 3 == 0;
      if (open.char == current.char && open.opens && !isThree) break;
      open = open.before;
    }
    if (open == null || open == bottom) {
      bottoms[key] = current.before;
      close = current.after;
      if (!current.opens) current.remove();
      continue;
    }
    final used = open.count >= 2 && current.count >= 2 ? 2 : 1;
    formats.add((
      mark: current.char == '~'
          ? ProseMarks.strike
          : used == 2
          ? ProseMarks.bold
          : ProseMarks.italic,
      from: open.token,
      to: current.token,
    ));
    // GitHub reads two signs as one format.
    final taken = current.char == '~' ? 2 : used;
    open.count -= taken;
    current.count -= taken;
    open.after = current;
    current.before = open;
    if (open.count == 0) open.remove();
    if (current.count == 0) {
      close = current.after;
      current.remove();
    }
  }
  return formats;
}

/// The runs of a text of Markdown, in the normal form. With [symbols] false, it reads a symbol as a letter.
List<ProseRun> readRuns(String source, {bool symbols = true}) {
  final (tokens, signs) = _tokensOf(source, symbols: symbols);
  final starts = <int, List<int>>{};
  final ends = <int, List<int>>{};
  for (final (:mark, :from, :to) in _formatsOf(signs)) {
    starts.putIfAbsent(from, () => []).add(mark);
    ends.putIfAbsent(to, () => []).add(mark);
  }
  final depth = {for (final mark in ProseMarks.letters) mark: 0};
  final runs = <ProseRun>[];
  for (var at = 0; at < tokens.length; at++) {
    final token = tokens[at];
    // A mark ends before the token of its end, and it starts after the token of its start.
    for (final mark in ends[at] ?? const <int>[]) {
      depth[mark] = depth[mark]! - 1;
    }
    final text = token.sign == null ? token.text : token.sign!.char * token.sign!.count;
    if (text.isNotEmpty) {
      final marks = ProseMarks.letters.fold(0, (sum, mark) => depth[mark]! > 0 ? sum | mark : sum);
      runs.add(ProseRun(text, token.isCode ? ProseMarks.code : marks));
    }
    for (final mark in starts[at] ?? const <int>[]) {
      depth[mark] = depth[mark]! + 1;
    }
  }
  return runsOf(linesOf(runs));
}
