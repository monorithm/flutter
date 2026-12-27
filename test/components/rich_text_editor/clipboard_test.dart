import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/clipboard.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/document.dart';
import 'package:monorithm_ui/src/components/rich_text_editor/prose_html.dart';
import 'package:monorithm_ui/src/components/prose/prose_read.dart';
import 'package:monorithm_ui/src/components/prose/prose_write.dart';

void main() {
  String read(String html) => writeProse(readHtml(html));

  test('rich-text-editor/paste: the known formats of a page stay, and all others become text', () {
    const cases = {
      '<h1>Title</h1><p>a <strong>b</strong> <a href="https://example.com">c</a></p>': 'Title\n\na **b** c',
      '<div>a</div><div>b<br>c</div>': 'a\n\nb\\\nc',
      '<p>a\n   b</p>\n\n<p> c </p>': 'a b\n\nc',
      '<table><tr><th>Size</th><th>Price</th></tr><tr><td><p>S</p></td><td>4</td></tr></table>': 'Size Price\n\nS 4',
      '<table><tr><td>a<td>b<tr><td>c</table>': 'a b\n\nc',
      '<ol start="3"><li><p>a</p><p>b</p></li><li>c<ol><li>d<ol><li>e</li></ol></li></ol></li></ol>':
          '3. a\\\n   b\n4. c\n   1. d\n   2. e',
      '<ul><li>a</li><ul><li>b</li></ul></ul>': '- a\n  - b',
      '<ul><li>a<li>b</ul>': '- a\n- b',
      '<blockquote><p>a</p><p>b</p></blockquote>': '> a\n\n> b',
      '<pre><code>a\n  <span>b</span></code></pre>': '```\na\n  b\n```',
      '<span style="font-weight:700">a</span> <span style="font-style:italic">b</span> '
              '<span style="text-decoration:line-through">c</span>':
          '**a** *b* ~~c~~',
      '<b style="font-weight:normal"><p><span style="font-weight:400">a</span></p></b>': 'a',
      '<dl><dt>a</dt><dd>b</dd></dl>': 'a\n\nb',
      '<p style="display:none">no</p><p>yes</p>': 'yes',
      'a &lt;b&gt; &amp; &#99; &unknown; 1 < 2': r'a \<b> & c \&unknown; 1 < 2',
      '<meta charset="utf-8"><html><body><!--StartFragment--><b>a</b><!--EndFragment--></body></html>': '**a**',
      '': '',
    };
    for (final MapEntry(key: html, value: markdown) in cases.entries) {
      expect(read(html), markdown, reason: html);
    }
  });

  test('rich-text-editor/paste: a word keeps its format when its style does not tell the format', () {
    expect(
      read('<em style="font-style: var(--a, italic)">a</em> <strong style="font-weight: var(--b)">b</strong>'),
      '*a* **b**',
    );
    expect(
      read(
        'a <em style="--mono-lang-upright: 1; font-style: normal; font-weight: 500">b</em> '
        '<strong><i style="--mono-lang-upright: 1; font-style: normal">c</i></strong>',
      ),
      'a *b* ***c***',
    );
  });

  test('rich-text-editor/paste: a word that a different page shows upright does not become italic', () {
    expect(read('A <em style="font-style: normal; font-weight: 700">leather</em> bag'), 'A **leather** bag');
    expect(read('A <em style="font-style: normal; color: red">red</em> bag'), 'A red bag');
    expect(
      read('Read <cite style="font-style: inherit">A. Smith, <i>The bag</i>, 2020</cite> first'),
      'Read A. Smith, *The bag*, 2020 first',
    );
    expect(read('<em>a <span style="font-style: normal">b</span></em>'), '*a* b');
  });

  test('rich-text-editor/paste: a list from a text processor becomes a list', () {
    String item(int level, String sign, String value) =>
        "<p class=MsoListParagraph style='margin-left:.5in;mso-list:l0 level$level lfo1'><![if !supportLists]>"
        "<span style='font-family:Symbol'><span style='mso-list:Ignore'>$sign<span style='font:7.0pt \"Times New Roman\"'>"
        '&nbsp;&nbsp; </span></span></span><![endif]><b>$value</b><o:p></o:p></p>';
    expect(
      read('<p>Before</p>${item(1, '\u00b7', 'a')}${item(2, 'o', 'b')}${item(1, '\u00b7', 'c')}<p>After</p>'),
      'Before\n\n- **a**\n  - **b**\n- **c**\n\nAfter',
    );
    expect(read(item(1, '1.', 'a') + item(1, '2.', 'b')), '1. **a**\n2. **b**');
  });

  test('rich-text-editor/paste: the lines of a code editor become a code block', () {
    String line(String value) => '<div><span style="color:#000">$value</span></div>';
    String code(String inner) => '<div style="font-family: Menlo, monospace; white-space: pre;">$inner</div>';
    expect(read(code('${line('if (a) {')}${line('  b')}<br>${line('}')}')), '```\nif (a) {\n  b\n\n}\n```');
    expect(read(code(line('one_line'))), 'one_line');
  });

  test('rich-text-editor/no-image: an image, a file, and active content never go into the text', () {
    expect(
      read(
        '<p onclick="x()">a<img src="https://example.com/a.png" onerror="x()"></p><script>x("</p>")</script>'
        '<style>p{}</style><iframe src="https://example.com"></iframe><svg><text>s</text></svg><input value="i">'
        '<button>go</button><video>v</video>',
      ),
      'a',
    );
  });

  test('rich-text-editor/paste: a text that is not correct HTML gives no error, also when it is very deep', () {
    expect(read('</p><b>a</i></b> <p <b>c'), '**a**\n\nc');
    expect(read('<div>' * 100000 + 'a'), 'a');
    expect(read('<b '), r'\<b');
  });

  test('rich-text-editor/paste: marks in a plain text stay as text, and an empty line starts a paragraph', () {
    expect(writeProse(readPlain('**a**\r\n- b\n\n \nc')), '\\*\\*a\\*\\*\\\n\\- b\n\nc');
  });

  test('rich-text-editor/paste: a word takes the format at the caret, and in a list each line becomes an item', () {
    EditorValue at(String markdown, int place) => EditorValue.caret(ProseDocument(parseProse(markdown)), place);
    expect(writeProse(insertPlain(at('**ab**', 1), 'x').document.blocks), '**axb**');
    expect(writeProse(insertPlain(at('- a', 1), 'b\nc').document.blocks), '- ab\n- c');
    expect(writeProse(insertPlain(at('```\na\n```', 1), '\n\nb').document.blocks), '```\na\n\nb\n```');
  });

  test('rich-text-editor/paste: a copy in the editor and a paste give the same text', () {
    const markdown = '**a** *b* ~~c~~ `d`\n\n- e\n  1. f\n  2. g\n- h\n\n> i\\\n> j\n\n```\nk <\n  l\n```';
    expect(read(writeHtml(parseProse(markdown))), markdown);
  });

  testWidgets('rich-text-editor/paste: a copy gives the characters to other apps, and keeps the formats in this app', (
    tester,
  ) async {
    String? text;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') text = (call.arguments as Map)['text'] as String;
      return call.method == 'Clipboard.getData' ? {'text': text} : null;
    });
    final document = ProseDocument(parseProse('**a** b\n\n- c\n- d'));
    await copySelection(
      EditorValue(document, selection: TextSelection(baseOffset: 0, extentOffset: document.length)),
      null,
    );
    expect(text, 'a b\n\nc\nd');
    expect(await readFormats(null), isNull);
    final empty = EditorValue.caret(ProseDocument(const []), 0);
    expect(insertPlain(empty, (await readText())!, isPaste: true).document, document);
    expect(writeProse(insertPlain(empty, (await readText())!).document.blocks), 'a b\n\nc\\\nd');
    text = 'other';
    expect(writeProse(insertPlain(empty, (await readText())!, isPaste: true).document.blocks), 'other');
  });
}
