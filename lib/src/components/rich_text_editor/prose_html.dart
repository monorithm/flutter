import '../prose/prose_inline.dart';
import '../prose/prose_model.dart';

// The text of the clipboard as blocks of the model. The reader looks only at the names of the elements, at some styles, and at
// the text. It runs nothing and loads nothing. It makes new blocks from the text, thus no element and no attribute of the
// clipboard goes into the editor.

class _Element {
  _Element(this.tag, [this.attributes = const {}]);

  final String tag;
  final Map<String, String> attributes;

  /// The texts and the elements in this element.
  final List<Object> children = [];

  late final Map<String, String> style = {
    for (final rule in (attributes['style'] ?? '').split(';'))
      if (rule.indexOf(':') case final at when at > 0)
        rule.substring(0, at).trim().toLowerCase(): rule.substring(at + 1).trim(),
  };

  bool get isList => tag == 'ul' || tag == 'ol';
  bool get isPre => RegExp('^(?:pre|break-spaces)').hasMatch(style['white-space'] ?? '');
  Iterable<_Element> get elements => children.whereType<_Element>();
  String get text => children.map((child) => child is _Element ? child.text : child).join();
}

Set<String> _set(String names) => names.split(' ').toSet();

final Set<String> _void = _set('area base br col embed hr img input link meta param source track wbr');
final Set<String> _raw = _set('script style textarea title noscript iframe template');

/// The elements with no text for the reader.
final Set<String> _noText = _set(
  'audio button canvas embed head iframe img input link math meta noscript object option picture script select style svg '
  'template textarea title video',
);
final Set<String> _blocks = _set(
  'address article aside caption center dd details dialog div dl dt fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 '
  'header hr legend li main nav p section summary table tr',
);

/// An element that starts here ends an open element with one of these names, up to the nearest element around it.
final Map<String, (Set<String>, Set<String>)> _ends = {
  'li': (_set('li p'), _set('ul ol')),
  'dt': (_set('dt dd p'), _set('dl')),
  'dd': (_set('dt dd p'), _set('dl')),
  'tr': (_set('tr td th p'), _set('table')),
  'td': (_set('td th p'), _set('tr table')),
  'th': (_set('td th p'), _set('tr table')),
};

final RegExp _tag = RegExp(
  r'<(/?)([a-zA-Z][^\s/>]*)((?:[^>"'
  "'"
  r']|"[^"]*"|'
  "'[^']*'"
  r')*)>',
);
final RegExp _attribute = RegExp(
  r'([^\s=/>"'
  "'"
  r']+)(?:\s*=\s*(?:"([^"]*)"|'
  "'([^']*)'"
  r'|([^\s>]+)))?',
);
final RegExp _entity = RegExp(r'&(?:#(\d{1,7})|#[xX]([\da-fA-F]{1,6})|([a-zA-Z]+));?');
const Map<String, int> _names = {
  ...{'amp': 0x26, 'lt': 0x3c, 'gt': 0x3e, 'quot': 0x22, 'apos': 0x27, 'nbsp': 0xa0, 'shy': 0xad},
  ...{'ndash': 0x2013, 'mdash': 0x2014, 'lsquo': 0x2018, 'rsquo': 0x2019, 'sbquo': 0x201a, 'ldquo': 0x201c},
  ...{'rdquo': 0x201d, 'bdquo': 0x201e, 'bull': 0x2022, 'hellip': 0x2026, 'laquo': 0xab, 'raquo': 0xbb},
  ...{'euro': 0x20ac, 'pound': 0xa3, 'yen': 0xa5, 'cent': 0xa2, 'copy': 0xa9, 'reg': 0xae, 'trade': 0x2122},
  ...{'deg': 0xb0, 'times': 0xd7, 'divide': 0xf7, 'plusmn': 0xb1, 'middot': 0xb7, 'sect': 0xa7, 'para': 0xb6},
  ...{'eacute': 0xe9, 'egrave': 0xe8, 'agrave': 0xe0, 'ccedil': 0xe7, 'auml': 0xe4, 'ouml': 0xf6, 'uuml': 0xfc},
  ...{'szlig': 0xdf, 'ntilde': 0xf1, 'larr': 0x2190, 'rarr': 0x2192, 'minus': 0x2212, 'thinsp': 0x2009},
  ...{'ensp': 0x2002, 'emsp': 0x2003, 'zwnj': 0x200c, 'zwj': 0x200d, 'lrm': 0x200e, 'rlm': 0x200f},
};

String _decode(String text) => text.replaceAllMapped(_entity, (match) {
  final number = match[1] ?? match[2];
  if (number != null) return characterOf(int.parse(number, radix: match[1] != null ? 10 : 16));
  final code = _names[match[3]];
  return code == null ? match[0]! : String.fromCharCode(code);
});

/// A text with more levels is not a text of a person. The elements that are deeper go into the last level.
const int _deepest = 100;

_Element _parse(String html) {
  final root = _Element('body');
  final open = [root];
  void add(String text) {
    if (text.isNotEmpty) open.last.children.add(_decode(text));
  }

  var i = 0;
  while (i < html.length) {
    final next = html.indexOf('<', i);
    if (next < 0) {
      add(html.substring(i));
      break;
    }
    add(html.substring(i, next));
    if (html.startsWith('<!--', next)) {
      final end = html.indexOf('-->', next + 4);
      i = end < 0 ? html.length : end + 3;
      continue;
    }
    if (html.startsWith('<!', next) || html.startsWith('<?', next)) {
      final end = html.indexOf('>', next);
      i = end < 0 ? html.length : end + 1;
      continue;
    }
    final match = _tag.matchAsPrefix(html, next);
    if (match == null) {
      open.last.children.add('<');
      i = next + 1;
      continue;
    }
    i = match.end;
    final tag = match[2]!.toLowerCase();
    if (match[1] == '/') {
      final at = open.lastIndexWhere((element) => element.tag == tag);
      if (at > 0) open.removeRange(at, open.length);
      continue;
    }
    if (_raw.contains(tag)) {
      final end = html.toLowerCase().indexOf('</$tag', i);
      final close = end < 0 ? -1 : html.indexOf('>', end);
      i = close < 0 ? html.length : close + 1;
      continue;
    }
    final element = _Element(tag, {
      for (final attribute in _attribute.allMatches(match[3]!))
        attribute[1]!.toLowerCase(): _decode(attribute[2] ?? attribute[3] ?? attribute[4] ?? ''),
    });
    if (_ends[tag] case (final ends, final around)?) {
      final from = open.lastIndexWhere((element) => around.contains(element.tag)) + 1;
      final at = open.indexWhere((element) => ends.contains(element.tag), from);
      if (at > 0) open.removeRange(at, open.length);
    } else if (_blocks.contains(tag) || element.isList || tag == 'pre' || tag == 'blockquote') {
      if (open.last.tag == 'p') open.removeLast();
    }
    open.last.children.add(element);
    if (!_void.contains(tag) && !match[3]!.endsWith('/') && open.length < _deepest) open.add(element);
  }
  return root;
}

const Map<String, int> _tagMarks = {
  ...{'b': ProseMarks.bold, 'strong': ProseMarks.bold, 'i': ProseMarks.italic, 'em': ProseMarks.italic},
  ...{'cite': ProseMarks.italic, 's': ProseMarks.strike, 'strike': ProseMarks.strike, 'del': ProseMarks.strike},
  ...{'code': ProseMarks.code, 'kbd': ProseMarks.code, 'samp': ProseMarks.code, 'tt': ProseMarks.code},
};

/// The formats of an element: from its name, and from its style. A style can also remove a format. Two styles tell nothing
/// about a format. Safari copies a style with the name of a variable, which has no value here. And in a script with no italic
/// form, an emphasis is upright: a page with the styles of the language then sets --mono-lang-upright. An upright emphasis of a
/// page with other styles is not an emphasis for its reader.
int _marksOf(_Element element, int around) {
  var marks = around | (_tagMarks[element.tag] ?? 0);
  final weight = element.style['font-weight'] ?? '';
  if (weight.isNotEmpty && !weight.startsWith('var(')) {
    final isBold = weight.startsWith('bold') || (int.tryParse(weight) ?? 0) >= 600;
    marks = isBold ? marks | ProseMarks.bold : marks & ~ProseMarks.bold;
  }
  final slant = element.style['font-style'] ?? '';
  if (slant.startsWith('italic') || slant.startsWith('oblique')) {
    marks |= ProseMarks.italic;
  } else if (slant.isNotEmpty && !slant.startsWith('var(') && !element.style.containsKey('--mono-lang-upright')) {
    marks &= ~ProseMarks.italic;
  }
  final line = '${element.style['text-decoration']} ${element.style['text-decoration-line']}';
  if (line.contains('line-through')) marks |= ProseMarks.strike;
  return ProseMarks.clean(marks);
}

/// The text of a code block: each line break and each block in it is a new line.
String _codeOf(_Element element) {
  final text = StringBuffer();
  var last = '';
  // Between two blocks: the next text starts a new line.
  var isBetween = false;
  void add(String value) {
    if (value.isEmpty) return;
    if (isBetween) text.write('\n');
    text.write(value);
    last = value;
    isBetween = false;
  }

  void walk(Object node) {
    if (node is! _Element) return add(node as String);
    if (node.tag == 'br') return add('\n');
    if (_noText.contains(node.tag)) return;
    void edge() {
      if (_blocks.contains(node.tag) && last.isNotEmpty && !last.endsWith('\n')) isBetween = true;
    }

    edge();
    node.children.forEach(walk);
    edge();
  }

  element.children.forEach(walk);
  final code = text.toString();
  return code.endsWith('\n') ? code.substring(0, code.length - 1) : code;
}

/// One text from blocks: each block starts a new line.
List<ProseRun> _linesOf(Iterable<ProseBlock> blocks) {
  final out = <ProseRun>[];
  for (final block in blocks) {
    if (block.runs.isEmpty) continue;
    if (out.isNotEmpty) out.add(const ProseRun('\n'));
    out.addAll(block.runs);
  }
  return out;
}

/// The spaces and the line breaks of the text stay in [pre]. In a cell of a table, a block does not make a new paragraph.
typedef _Around = ({int marks, bool pre, bool cell});

List<ProseBlock> _listOf(_Element element, _Around around) {
  final kind = element.tag == 'ol' ? ProseKind.numbers : ProseKind.bullets;
  final items = <ProseBlock>[];
  // An empty list has no start.
  var start = kind == ProseKind.numbers ? int.tryParse(element.attributes['start'] ?? '') ?? 1 : 1;
  if (start < 0) start = 1;
  void add(List<ProseRun> runs) => items.add(ProseBlock(kind, runs, start: items.isEmpty ? start : null));
  for (final child in element.elements) {
    // Some apps put the second level directly in the list, and not in an item.
    final blocks = child.isList
        ? _listOf(child, around)
        : _blocksOf(child.children, (marks: _marksOf(child, around.marks), pre: around.pre, cell: around.cell));
    final text = _linesOf(blocks.where((block) => !block.kind.isItem));
    if (text.isNotEmpty) add(text);
    _addLevel(items, [
      for (final block in blocks)
        if (block.kind.isItem) block,
    ]);
  }
  return items;
}

/// Gives a list to the last item as its second level. The deeper levels go into the second level.
void _addLevel(List<ProseBlock> items, List<ProseBlock> list) {
  if (items.isEmpty) return items.addAll(list);
  for (final item in list) {
    final joins = items.last.level > 0;
    items.add(
      ProseBlock(joins ? items.last.kind : item.kind, item.runs, level: 1, start: joins ? null : item.start ?? 1),
    );
  }
}

/// An item of a list from Word: a paragraph with the level of the list in its style.
final RegExp _wordItem = RegExp(r'mso-list:\s*l\d+\s+level(\d)', caseSensitive: false);
final RegExp _wordSign = RegExp(r'mso-list:\s*ignore', caseSensitive: false);
final RegExp _wordNumber = RegExp(r'^\s*[\da-z]+[.)]', caseSensitive: false);

String? _signOf(_Element element) {
  for (final child in element.elements) {
    if (_wordSign.hasMatch(child.attributes['style'] ?? '')) return child.text;
    if (_signOf(child) case final sign?) return sign;
  }
  return null;
}

final RegExp _gaps = RegExp(r'[ \t\r\n\f]+');
final RegExp _codeFont = RegExp('mono|courier|menlo|consolas', caseSensitive: false);

List<ProseBlock> _blocksOf(List<Object> nodes, _Around context) {
  final blocks = <ProseBlock>[];
  var runs = <ProseRun>[];
  var isAfterWordItem = false;
  // The end of a paragraph.
  void close() {
    if (runs.any((run) => run.text.trim().isNotEmpty)) {
      blocks.add(ProseBlock(ProseKind.paragraph, runs));
      isAfterWordItem = false;
    }
    runs = [];
  }

  void add(String text, _Around around) {
    if (around.pre) return runs.add(ProseRun(text, around.marks));
    final value = text.replaceAll(_gaps, ' ');
    // Two texts with a space between them have one space, also when the two have it.
    final hasSpace = runs.isEmpty || runs.last.text.endsWith(' ') || runs.last.text.endsWith('\n');
    final own = hasSpace && value.startsWith(' ') ? value.substring(1) : value;
    if (own.isNotEmpty) runs.add(ProseRun(own, around.marks));
  }

  void walk(Object node, _Around around) {
    if (node is! _Element) return add(node as String, around);
    final style = node.attributes['style'] ?? '';
    if (_noText.contains(node.tag) || node.style['display'] == 'none' || _wordSign.hasMatch(style)) return;
    if (node.tag == 'br') return runs.add(ProseRun(around.cell ? ' ' : '\n'));
    final own = (
      marks: _marksOf(node, around.marks),
      pre: node.style.containsKey('white-space') ? node.isPre : around.pre,
      cell: around.cell || node.tag == 'td' || node.tag == 'th',
    );
    final isBlock = _blocks.contains(node.tag);
    if (!around.cell) {
      final isPre = node.tag == 'pre';
      if (isPre || (isBlock && node.isPre && _codeFont.hasMatch(node.style['font-family'] ?? ''))) {
        close();
        final text = _codeOf(node);
        // One line from a code editor is a text.
        return blocks.add(ProseBlock.plain(isPre || text.contains('\n') ? ProseKind.code : ProseKind.paragraph, text));
      }
      if (node.isList) {
        close();
        return blocks.addAll(_listOf(node, own));
      }
      if (node.tag == 'blockquote') {
        close();
        return blocks.addAll([
          for (final block in _blocksOf(node.children, own))
            block.kind == ProseKind.paragraph ? ProseBlock(ProseKind.quote, block.runs) : block,
        ]);
      }
      if (_wordItem.firstMatch(style) case final item?) {
        close();
        final text = _linesOf(_blocksOf(node.children, own));
        final kind = _wordNumber.hasMatch(_signOf(node) ?? '') ? ProseKind.numbers : ProseKind.bullets;
        if (isAfterWordItem && int.parse(item[1]!) > 1) {
          _addLevel(blocks, [ProseBlock(kind, text, start: 1)]);
        } else {
          final list = blocks.lastWhere((block) => block.level == 0, orElse: () => ProseBlock(kind, const []));
          blocks.add(ProseBlock(kind, text, start: isAfterWordItem && list.kind == kind ? null : 1));
        }
        isAfterWordItem = true;
        return;
      }
      if (isBlock) close();
    }
    for (final child in node.children) {
      walk(child, own);
    }
    if (own.cell && (isBlock || !around.cell)) {
      add(' ', (marks: 0, pre: false, cell: true));
    } else if (isBlock) {
      close();
    }
  }

  for (final node in nodes) {
    walk(node, context);
  }
  close();
  return blocks;
}

/// The blocks of a text in HTML. All the formats that the editor does not know become plain text.
List<ProseBlock> readHtml(String html) {
  const start = '<!--StartFragment-->', end = '<!--EndFragment-->';
  final from = html.indexOf(start), to = html.lastIndexOf(end);
  final own = from >= 0 && to > from ? html.substring(from + start.length, to) : html;
  return cleanBlocks(_blocksOf(_parse(own).children, (marks: 0, pre: false, cell: false)));
}

String _escape(String text) =>
    text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

String _htmlOf(List<ProseRun> runs) => [
  for (final ProseRun(:text, :marks) in runs)
    [
      if (marks & ProseMarks.bold != 0) 'strong',
      if (marks & ProseMarks.italic != 0) 'em',
      if (marks & ProseMarks.strike != 0) 's',
      if (marks & ProseMarks.code != 0) 'code',
    ].fold(_escape(text).replaceAll('\n', '<br>'), (inner, tag) => '<$tag>$inner</$tag>'),
].join();

String _htmlList(ProseKind kind, int start, Iterable<String> items) {
  final tag = kind == ProseKind.numbers ? 'ol' : 'ul';
  return '<$tag${start == 1 ? '' : ' start="$start"'}>${items.map((item) => '<li>$item</li>').join()}</$tag>';
}

/// The blocks as HTML, for the clipboard.
String writeHtml(List<ProseBlock> blocks) => [
  for (final ProseGroup(:kind, :start, :items) in ProseGroup.of(blocks))
    switch (kind) {
      ProseKind.paragraph => '<p>${_htmlOf(items.first.block.runs)}</p>',
      ProseKind.quote => '<blockquote>${_htmlOf(items.first.block.runs)}</blockquote>',
      ProseKind.code => '<pre><code>${_escape(items.first.block.text)}</code></pre>',
      _ => _htmlList(kind, start, [
        for (final ProseItem(:block, items: inner) in items)
          _htmlOf(block.runs) +
              (inner.isEmpty
                  ? ''
                  : _htmlList(inner.first.kind, inner.first.start ?? 1, inner.map((item) => _htmlOf(item.runs)))),
      ]),
    },
].join();
